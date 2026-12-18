# cx

Give each Codex client a permanent `CODEX_HOME`. A profile name resolves to one directory. Clients that honor this setting can run side by side without switching a global account.

**Already using cx?** Start with `cx status`. Keep the home that contains your sessions. You do not need to initialize, log in, or move anything.

## ChatGPT Desktop and an existing Codex agent in Zed

1. Leave Desktop signed in with its own settings. Check the account in Desktop. `cx` does not configure or inspect Desktop.
2. Run `cx status`. Find the profile previously used by the installed Codex agent. Check its path and, if useful, `cx last work` for the newest local session filename. Substitute your profile name for `work`. If Zed already specifies a home, compare it with that path. If it used the default, check where `~/.codex` pointed **when the threads were created**. A current legacy link alone cannot identify the account.
3. Run `cx migrate work` for a read-only preview. If it reports old shared links, review [the migration notes](#upgrading-from-1x), stop clients using that directory, then run `cx migrate work --apply` if you want to detach those links. Skip this step for a private home.
4. Run `cx home work`. In Zed user settings, find **the existing entry** under `agent_servers` (for example `codex-acp`). Merge just the following key into that entry's `env` object, creating the object if missing. Replace the placeholder with the printed absolute path, JSON-escaped as needed. Keep the existing ID, type, command, arguments, other variables and settings.

   ```json
   {
     "CODEX_HOME": "<absolute path printed by cx home work>"
   }
   ```

5. Restart the affected agent or quit and reopen Zed. Check the account in Codex (for example with `/status` if supported) and open a known thread from the same project before sending a message. If the account or history looks wrong, stop and restore the previous `CODEX_HOME` setting. Check the old home, account, agent ID and project before continuing.

No new agent, thread import, logout or global shell export is required. Keep a copy of the previous setting for rollback. If two clients actually use the **same directory**, they still share state. Pointing a client at an empty home will not recover threads. If the original home is a real `~/.codex` directory, registering it in place does not isolate it from other default clients.

See [Zed external agents](https://zed.dev/docs/ai/external-agents) and the [Zed settings schema](https://github.com/zed-industries/zed/blob/main/crates/settings_content/src/agent.rs). The example assumes a version that passes per-agent environment variables to the local ACP process.

## Installation

Bash 3.2+ and standard Unix utilities on Linux, macOS or Windows via WSL/WSL2. Use a filesystem that supports Unix symlinks. In WSL use paths and clients in the same environment. Only `cx run` and `cx login` need a `codex` executable in `PATH`.

From a checkout of this version, run `./cx help`, or install the single script into a directory on your `PATH`:

```bash
mkdir -p "$HOME/.local/bin"
install -m 755 cx "$HOME/.local/bin/cx"
```

## Any compatible client

Existing directories under `$CX_VAULT` are already profiles. To give a name to another existing Codex home, pass its actual directory. Absolute and relative paths, including spaces, work.

```bash
cx register writing "$HOME/Client data/Editorial"
cx register build "$HOME/Client data/Engineering"
cx status
cx home writing
cx exec writing -- my-client --some-option
cx run build resume
```

`register` records a symlink under `$CX_VAULT/.cx-paths/` to the physical directory. Repeating the same registration is safe. Names use ASCII letters, numbers, dots, underscores and hyphens, with no leading dot or hyphen for new names. Use dedicated, distinct directories. A missing or redirected registration fails closed.

For a GUI, set `CODEX_HOME` to the absolute path from `cx home NAME` in that client's environment only. The client stores the binding. For a command, `cx exec NAME -- COMMAND [ARGS...]` passes arguments unchanged and replaces itself with the command. `cx run NAME [ARGS...]` does the same for Codex CLI. Neither launch changes the parent shell. A path copied into client settings bypasses future checks by cx.

A profile is a local label. `status` checks for the presence of `auth.json` and counts local session files. It cannot verify identity, token validity, keychain entries or server history. Check each client's own account display. Review inherited API key variables, alternate database paths, keychain settings, project configuration and remote execution separately. `cx` passes the existing environment through except for `CODEX_HOME`. Separate homes are not an OS security boundary.

## Upgrading from 1.x

The old version could link every profile to the same instructions, memory, configuration, skills, prompts and rules. **Preview first.** Leave `CX_VAULT`, `CX_SHARED` and `CX_LINK` set to the locations used previously. Keep a private backup as usual. Do not run migration concurrently with clients, another migration or an older cx.

```bash
cx migrate                       # preview all profiles, including registrations
cx migrate work --dry-run        # preview one profile
cx migrate work --apply          # only after checking the preview
cx migrate work --rollback       # if you want the old links back
```

- Replace `work` with `--all` for an explicit bulk operation. Apply and rollback require a selection. The preview lists paths without reading file contents.
- Only direct symlinks to the matching item in `$CX_SHARED` are parked. For example, `work/config.toml` becomes `work/.cx-v1-config.toml`. Relative targets keep their original spelling. The same rule covers `AGENTS.md`, `AGENTS.override.md`, `MEMORY.md`, `PROTOCOL.md`, `skills`, `prompts`, `rules` and `memories`. Local files, unrelated links, shared sources, `~/.codex` itself, credentials, databases and thread files stay in place.
- **Detaching a shared config means its settings stop applying.** No content is copied into the private home. Review provider, login storage, sandbox, approval and other settings before starting the client. If the old settings are necessary, keep the links explicitly or prepare a private config first. A default client following a legacy link to this profile also sees the change.
- Repeating either action is safe. The entire selection is checked for collisions first. Each rename is independent. After an interruption inspect the preview, then retry or roll back. Rollback refuses to replace new files or links, including a config created by the client. Preserve any conflicting items separately before retrying. Restore client environment settings separately.
- Foreign links are reported and skipped. By default `home`, `run`, `exec` and `login` reject linked context. Review those links manually. Linked credentials and session stores are rejected even with `--shared`.

### Optional shared context

To deliberately retain existing links, use `cx home --shared work` or `cx run --shared work`. This accepts **all** listed context links for that invocation. Links already present on disk remain effective for clients launched directly. To opt in on a fresh profile, run `cx sync` and explicitly link only the desired shared item into the chosen home at an unused path. A shared `AGENTS.md` includes shared memory. Keep secrets out of it.

`cx sync` rebuilds shared `AGENTS.md` from `PROTOCOL.md` and `MEMORY.md`. `cx mem` and `cx proto` edit those shared sources using `VISUAL` or `EDITOR` and rebuild. `cx limit [bytes]` reads or changes the shared document limit. These commands never distribute links or take a config from another profile.

## Commands and compatibility

| Command | Behavior |
| --- | --- |
| `cx`, `cx menu` | Interactive chooser on a terminal, otherwise status. No initialization on entry. |
| `cx status` / `cx ls` | List homes, local metadata, linked context and any legacy link. |
| `cx init [name]` | Prepare a private vault directory (default `default`). In 2.x this leaves the existing default home in place. |
| `cx login NAME [--browser\|--device-auth]` | Explicitly authenticate a profile. Device login is the default. Failed login leaves files intact. |
| `cx last NAME` | Print the newest local session path. Omitting the name uses the legacy link. |
| `cx rm NAME` | With confirmation, archive a vault directory or just the registration of an external home under `$CX_VAULT/.cx-archive.*`. Stop clients first. |
| `cx use NAME` / `cx switch NAME` | **Legacy only.** Create or switch the default symlink for every client following it. Refuse unmanaged paths. No memory sync, process termination or automatic restart. |
| `cx help`, `cx --version` | Show syntax or version. Aliases `add`, `remove`, `memory` and `protocol` remain available. |

The legacy switch cannot change an already running process reliably. Stop affected clients before using it. It does not update a fixed `CODEX_HOME`.

Defaults are `CX_VAULT=$HOME/.codex-vault`, `CX_SHARED=$HOME/.codex-shared`, and `CX_LINK=$HOME/.codex`. Set `NO_COLOR` to disable color. New private directories use a restrictive umask. Keep existing directories private yourself.

## Verification

```bash
bash -n cx
bash -n tests/test.sh
bash tests/test.sh
```

**Tested on Linux** with Bash 3.2.57 and 5.2 using a temporary HOME, synthetic profiles and stub clients. Coverage includes simultaneous writers, independent thread files, paths with spaces, argument forwarding, migration preflight, repeated apply and rollback, conflicts, custom roots and legacy switching.

**Unverified in live clients** — Zed and adapter version behavior, Desktop storage and account selection, actual login, keychains, server-side thread availability and resuming real sessions. The Zed example follows the published settings schema. Native macOS and WSL were not exercised in this test run.

## License

MIT
