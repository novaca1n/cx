#!/usr/bin/env bash
set -euo pipefail

# Never inherit the caller's profile locations, credentials, or editor.
if [[ "${1:-}" != --isolated ]]; then
  exec env -i PATH="$PATH" TMPDIR="${TMPDIR:-/tmp}" "$BASH" "$0" --isolated
fi
unset CX_VAULT CX_SHARED CX_LINK CODEX_HOME
cx="$(cd -P "$(dirname "$0")/.." && pwd)/cx"
root="$(mktemp -d "$TMPDIR/cx-test.XXXXXX")"
root="$(cd -P "$root" && pwd)"
trap 'rm -rf -- "$root"' EXIT
trap 'printf "FAILED at line %s\n" "$LINENO" >&2' ERR
export HOME="$root/home with spaces"
export PATH="$root/bin:$PATH"
mkdir -p "$HOME" "$root/bin"
cd "$HOME"
ln -s "$BASH" "$root/bin/bash"
vault="$HOME/.codex-vault"
shared="$HOME/.codex-shared"
link="$HOME/.codex"

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
absent() { [[ ! -e "$1" && ! -L "$1" ]] || fail "unexpected path $1"; }
reject() {
  if "$@" > "$root/out" 2>&1; then fail "unexpected success: $*"; fi
}
# All fixtures are synthetic. Fingerprint paths, symlink text and contents.
snapshot() {
  find "$@" -print | LC_ALL=C sort | while IFS= read -r entry; do
    printf '%s\n' "$entry"
    if [[ -L "$entry" ]]; then readlink "$entry"
    elif [[ -f "$entry" ]]; then cksum < "$entry"
    fi
  done
}
pass() { printf 'ok - %s\n' "$1"; }

cat > "$root/bin/codex" <<'STUB'
#!/usr/bin/env bash
set -eu
case "$1" in
  login)
    printf '%s\n' "${2:-browser}" > "$CODEX_HOME/login-called"
    exit "${LOGIN_RC:-0}" ;;
  write)
    printf '%s\n' "$2" > "$CODEX_HOME/state"
    printf '%s\n' "$2" >> "$CODEX_HOME/sessions/thread"
    if [[ $# -eq 4 ]]; then
      touch "$HOME/$3"
      for ((i=0; i<100; i++)); do
        [[ ! -e "$HOME/$4" ]] || exit 0
        sleep 0.05
      done
      exit 42
    fi ;;
  args) printf '<%s>\n' "$@" ;;
  *) exit 37 ;;
esac
STUB
cat > "$root/bin/pkill" <<'STUB'
#!/usr/bin/env bash
touch "$HOME/pkill-called"
exit 1
STUB
chmod +x "$root/bin/codex" "$root/bin/pkill"
ln -s codex "$root/bin/fake acp"

mkdir "$link"
printf 'unmanaged\n' > "$link/config.toml"
original="$(snapshot "$link")"
"$cx" > "$root/out"
"$cx" menu </dev/null > "$root/out"
"$cx" migrate > "$root/out"
absent "$vault"
absent "$shared"
pass 'read-only defaults on a fresh HOME'

a="$HOME/arbitrary place/blue [01]"
b="$vault/Quartz_9.4"
mkdir -p "$a/sessions" "$b/sessions"
for dir in "$a" "$b"; do
  printf 'fixture-marker\n' > "$dir/auth.json"
  printf '%s\n' "$dir" > "$dir/sessions/thread"
  printf '%s\n' "$dir" > "$dir/config.toml"
done
before="$(snapshot "$a" "$b")"
"$cx" register mist-17 "$a" > "$root/out"
"$cx" register mist-17 "arbitrary place/blue [01]" >> "$root/out"
[[ "$("$cx" home mist-17)" == "$a" ]]
[[ "$("$cx" home Quartz_9.4)" == "$b" ]]
reject "$cx" register another "$a"
reject "$cx" register mist-17 "$b"
reject "$cx" register Quartz_9.4 "$a"
reject "$cx" register ../bad "$a"
reject "$cx" home missing
reject "$cx" home ../outside
reject "$cx" use mist-17
"$cx" status >> "$root/out"
grep -Fq "$a" "$root/out"
if grep -q fixture-marker "$root/out"; then fail 'auth content printed'; fi
[[ "$(snapshot "$a" "$b")" == "$before" ]]
pass 'arbitrary names, existing paths, idempotent registration and conflicts'

export CODEX_HOME="$HOME/ambient"
"$cx" run mist-17 write "first value" ready1 ready2 &
p1=$!
"$cx" exec Quartz_9.4 -- "fake acp" write "second value" ready2 ready1 &
p2=$!
wait "$p1"
wait "$p2"
[[ "$(<"$a/state")" == "first value" && "$(<"$b/state")" == "second value" ]]
[[ "$(<"$a/sessions/thread")" == "$a"$'\nfirst value' ]]
[[ "$(<"$b/sessions/thread")" == "$b"$'\nsecond value' ]]
before="$(snapshot "$b")"
"$cx" run mist-17 write 'more'
[[ "$("$cx" last mist-17)" == "$a/sessions/thread" ]]
[[ "$(snapshot "$b")" == "$before" && "$(snapshot "$link")" == "$original" ]]
[[ "$("$cx" run mist-17 args 'two words' '' '*')" == $'<args>\n<two words>\n<>\n<*>' ]]
rc=0
"$cx" exec mist-17 -- codex fail || rc=$?
[[ "$rc" == 37 ]]
absent "$CODEX_HOME"
absent "$shared"
pass 'concurrent CLI and ACP stubs, separate histories, exact argv and exit status'

"$cx" init sandbox > "$root/out" 2>&1
"$cx" login sandbox --browser >> "$root/out" 2>&1
[[ "$(<"$vault/sandbox/login-called")" == browser ]]
LOGIN_RC=7 reject "$cx" add cancelled --device-auth
[[ "$(<"$vault/cancelled/login-called")" == --device-auth ]]
[[ "$(snapshot "$link")" == "$original" ]]
absent "$shared"
pass 'explicit init/login, cancelled login preserves state and leaves defaults alone'

mv "$link" "$HOME/unmanaged"
ln -s "$HOME/unmanaged" "$link"
reject "$cx" switch Quartz_9.4
[[ "$(readlink "$link")" == "$HOME/unmanaged" ]]
mv "$link" "$HOME/external-link"
ln -s ".codex-vault/Quartz_9.4" "$link"
mkdir -p "$shared/skills" "$shared/rules"
printf 'memory\n' > "$shared/MEMORY.md"
printf 'instructions\n' > "$shared/AGENTS.md"
printf 'settings\n' > "$shared/config.toml"
mv "$b/config.toml" "$b/local.toml"
ln -s "../../.codex-shared/config.toml" "$b/config.toml"
ln -s "$shared/AGENTS.md" "$b/AGENTS.md"
ln -s "$shared/skills" "$b/skills"
ln -s "$shared/prompts" "$b/prompts"  # broken but recognizable
ln -s "$shared/AGENTS.md" "$a/AGENTS.md"
ln -s "$HOME/unmanaged" "$a/rules"
printf 'private\n' > "$a/MEMORY.md"
before="$(snapshot "$vault" "$a" "$link" "$shared")"
"$cx" migrate --dry-run > "$root/plan" 2>&1
grep -Fq '5 link(s) planned' "$root/plan"
grep -Fq 'skipped foreign link' "$root/plan"
reject "$cx" migrate --apply
reject "$cx" migrate --apply --rollback --all
reject "$cx" run Quartz_9.4 write unsafe
reject "$cx" home mist-17
"$cx" run --shared Quartz_9.4 args > "$root/out" 2>&1
[[ "$(snapshot "$vault" "$a" "$link" "$shared")" == "$before" ]]
pass 'preview, explicit opt-in and fail-closed handling of shared context'

unrelated="$(snapshot "$a" "$link" "$shared" "$b/auth.json" "$b/sessions")"
"$cx" migrate Quartz_9.4 --apply > "$root/out" 2>&1
for item in AGENTS.md config.toml skills prompts; do
  absent "$b/$item"
  [[ -L "$b/.cx-v1-$item" ]]
done
[[ "$(readlink "$b/.cx-v1-config.toml")" == '../../.codex-shared/config.toml' ]]
[[ "$(snapshot "$a" "$link" "$shared" "$b/auth.json" "$b/sessions")" == "$unrelated" ]]
[[ "$("$cx" home Quartz_9.4 2>/dev/null)" == "$b" ]]
applied="$(snapshot "$vault" "$a" "$link" "$shared")"
"$cx" migrate --apply Quartz_9.4 >> "$root/out" 2>&1
[[ "$(snapshot "$vault" "$a" "$link" "$shared")" == "$applied" ]]
printf 'new config\n' > "$b/config.toml"
reject "$cx" migrate --rollback Quartz_9.4
[[ "$(<"$b/config.toml")" == 'new config' ]]
absent "$b/AGENTS.md"
mv "$b/config.toml" "$root/new config"
"$cx" migrate --rollback Quartz_9.4 >> "$root/out" 2>&1
"$cx" migrate --rollback Quartz_9.4 >> "$root/out" 2>&1
[[ "$(snapshot "$vault" "$a" "$link" "$shared")" == "$before" ]]
pass 'single-profile apply, repeat, rollback conflict, exact restoration and repeat'

touch "$a/.cx-v1-AGENTS.md"
reject "$cx" migrate --all --apply
[[ -L "$b/AGENTS.md" && -f "$a/.cx-v1-AGENTS.md" ]]
mv "$a/.cx-v1-AGENTS.md" "$root/collision"
"$cx" migrate --all --apply >> "$root/out" 2>&1
absent "$a/AGENTS.md"
[[ -L "$a/rules" && "$(<"$a/MEMORY.md")" == private && "$(<"$a/config.toml")" == "$a" ]]
"$cx" migrate --all --rollback >> "$root/out" 2>&1
[[ "$(snapshot "$vault" "$a" "$link" "$shared")" == "$before" ]]
pass 'whole-selection preflight, local files, foreign links and full rollback'

"$cx" switch mist-17 > "$root/out" 2>&1
[[ "$("$cx" last)" == "$a/sessions/thread" ]]
"$cx" use Quartz_9.4 >> "$root/out" 2>&1
[[ "$(readlink "$link")" == "$b" ]]
absent "$HOME/pkill-called"
profiles="$(snapshot "$a" "$vault")"
{
  "$cx" sync
  "$cx" limit 65536
  EDITOR=true "$cx" memory
  EDITOR=true "$cx" protocol
} > "$root/out"
[[ "$(snapshot "$a" "$vault")" == "$profiles" ]]
[[ "$("$cx" limit)" == *65536* ]]
pass 'legacy commands never restart ACP, relink profiles or take local config'

export CX_VAULT="$HOME/other vault" CX_LINK="$HOME/another default" CX_SHARED="$HOME/shared space"
"$cx" init Amber > "$root/out"
[[ "$("$cx" home Amber)" == "$CX_VAULT/Amber" ]]
ln -s "$a" "$CX_VAULT/alias"
reject "$cx" run alias write invalid
ln -s "$b/auth.json" "$CX_VAULT/Amber/auth.json"
reject "$cx" exec --shared Amber -- codex write invalid
absent "$CX_SHARED"
absent "$CX_LINK"
absent "$HOME/pkill-called"
pass 'custom roots and refusal of linked credentials or redirected vault profiles'

left="$HOME/external folders/one"
right="$HOME/external folders/two"
mkdir -p "$left/sessions" "$right/sessions"
"$cx" register alpha_3 "$left" > "$root/out"
"$cx" register delta.02 "$right" > "$root/out"
"$cx" exec delta.02 -- "fake acp" write 'external two'
before="$(snapshot "$right")"
"$cx" run alpha_3 write 'external one'
[[ "$(snapshot "$right")" == "$before" ]]
[[ "$(<"$left/sessions/thread")" == 'external one' ]]
mv "$left" "$HOME/moved"
ln -s "$right" "$left"
reject "$cx" home alpha_3
reject "$cx" register alpha_3 "$right"
reject "$cx" exec alpha_3 -- codex write 'redirected'
[[ "$(snapshot "$right")" == "$before" ]]
pass 'two custom directories, spaces and protection against a redirected registration'

ln -s "$right" "$CX_LINK"
reject "$cx" use delta.02
reject "$cx" rm delta.02
mv "$CX_LINK" "$HOME/external default"
printf 'n\n' | "$cx" rm delta.02 > "$root/out"
[[ "$("$cx" home delta.02)" == "$right" ]]
printf 'y\n' | "$cx" remove delta.02 > "$root/out"
reject "$cx" home delta.02
[[ "$(snapshot "$right")" == "$before" ]]
pass 'legacy switch preserves external links, archiving a registration preserves its files'

mkdir -p "$CX_SHARED"
cp "$right/state" "$HOME/foreign-config"
ln -s "$HOME/foreign-config" "$CX_SHARED/config.toml"
reject "$cx" limit 16384
reject "$cx" sync
[[ -L "$CX_SHARED/config.toml" && "$(<"$HOME/foreign-config")" == 'external two' ]]
absent "$HOME/pkill-called"
pass 'explicit shared commands refuse to overwrite foreign config links'

mv "$CX_SHARED/config.toml" "$root/foreign link"
printf 'project_doc_max_bytes = 9000\n[custom]\nproject_doc_max_bytes = 7\n' > "$CX_SHARED/config.toml"
"$cx" limit 16384 > "$root/out"
[[ "$(<"$CX_SHARED/config.toml")" == $'project_doc_max_bytes = 16384\n[custom]\nproject_doc_max_bytes = 7' ]]
pass 'updating a shared limit preserves unrelated TOML tables'

# Isolate diagnostics from the preceding migration and legacy fixtures.
unset CODEX_HOME
export CX_VAULT="$HOME/diagnostic vault" CX_LINK="$HOME/diagnostic default" CX_SHARED="$HOME/old context"
"$cx" doctor > "$root/report"
grep -q 'no profiles found' "$root/report"
absent "$CX_VAULT"
absent "$CX_LINK"
absent "$CX_SHARED"
"$cx" init single > "$root/out"
private="$CX_VAULT/single"
external="$HOME/second private home"
mkdir -m 700 "$external"
"$cx" register two "$external" > "$root/out"
mkdir -m 700 "$private/sessions"
printf 'private thread marker\n' > "$private/sessions/one"
printf 'private auth marker\n' > "$private/auth.json"
chmod 600 "$private/auth.json"
before="$(snapshot "$private" "$external" "$CX_VAULT")"
"$cx" doctor > "$root/report"
grep -q '2 profiles checked, 0 errors, 0 warnings' "$root/report"
"$cx" info single >> "$root/report"
grep -Fq "CODEX_HOME=$private" "$root/report"
grep -q '1 session files' "$root/report"
if grep -q 'private .* marker' "$root/report"; then fail 'diagnostics exposed contents'; fi
reject "$cx" info unknown
reject "$cx" info ../bad
[[ "$(snapshot "$private" "$external" "$CX_VAULT")" == "$before" ]]
pass 'read-only diagnostics, dedicated homes, optional keychain and private profile info'

chmod 644 "$private/auth.json"
chmod 755 "$external"
ln -s "$private" "$CX_LINK"
mkdir "$CX_SHARED"
touch "$CX_SHARED/AGENTS.md"
ln -s "$CX_SHARED/AGENTS.md" "$private/AGENTS.md"
ln -s "$HOME/unmanaged/config.toml" "$external/config.toml"
before="$(snapshot "$private" "$external" "$CX_LINK" "$CX_SHARED")"
CODEX_HOME="$HOME/hidden-marker" CODEX_SQLITE_HOME="$HOME/another-marker" "$cx" doctor > "$root/report"
for message in 'home mode 755' 'auth.json mode 644' 'CODEX_HOME is set' 'CODEX_SQLITE_HOME is set' \
               'share this home' 'cx migrate single' 'external link: config.toml'; do
  grep -Fq "$message" "$root/report" || fail "missing diagnostic $message"
done
if grep -q marker "$root/report"; then fail 'diagnostics exposed environment or credential data'; fi
[[ "$(snapshot "$private" "$external" "$CX_LINK" "$CX_SHARED")" == "$before" ]]
pass 'diagnostics warn about inherited variables, permissions, legacy and external links'

ln -s "$private/sessions" "$external/sessions"
ln -s "$private/auth.json" "$external/auth.json"
ln -s "$root/nonexistent" "$external/state_5.sqlite"
ln -s "$root/nonexistent" "$external/rules"
ln -s "$root/missing" "$CX_VAULT/.cx-paths/missing"
ln -s "$external" "$CX_VAULT/.cx-paths/alias"
before="$(snapshot "$private" "$external" "$CX_VAULT")"
reject "$cx" doctor
for message in 'linked state: sessions' 'linked state: auth.json' 'linked state: state_5.sqlite' \
               'broken context link: rules' 'missing or symlinked profile' 'same home as alias'; do
  grep -Fq "$message" "$root/out" || fail "missing diagnostic $message"
done
[[ "$(snapshot "$private" "$external" "$CX_VAULT")" == "$before" ]]
pass 'diagnostics collect linked state, duplicate homes and broken references in one run'

export CX_VAULT="$HOME/hardlinks"
"$cx" init linked > "$root/out"
ln "$private/auth.json" "$CX_VAULT/linked/auth.json"
reject "$cx" doctor
grep -Fq 'auth.json has multiple hard links' "$root/out"
[[ "$private/auth.json" -ef "$CX_VAULT/linked/auth.json" ]]
pass 'diagnostics identify hard-linked credentials without changing them'

export CX_VAULT="$HOME/portable vault" CX_LINK="$HOME/portable default"
"$cx" init portable > "$root/out"
# Exercise the BSD stat fallback even on Linux.
cat > "$root/bin/stat" <<'STUB'
#!/usr/bin/env bash
[[ "$1" == -f && "$2" == '%Lp %l' ]] || exit 1
printf '700 2\n'
STUB
chmod +x "$root/bin/stat"
"$cx" doctor > "$root/report"
grep -q '0 errors, 0 warnings' "$root/report"
mv "$root/bin/stat" "$root/bsd-stat"
pass 'BSD stat fallback accepts octal permissions and link counts'
