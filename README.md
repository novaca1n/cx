# cx

Give each Codex client its own permanent `CODEX_HOME`. Run two clients side by side, each using its existing profile and local history. No global switch is required.

**This guide covers cx 2.0.0.** Check `cx --version` before following it. If you have 1.x, [try the new script](#installation) before changing any settings. The 1.x release lacks `home`, `register` and `migrate`.

[Quick start](#quick-start) · [Zed example](#chatgpt-desktop-and-an-existing-codex-agent-in-zed) · [Migration and rollback](#upgrading-from-1x) · [Verification](#verification)

## Quick start

If you already have profiles in `~/.codex-vault`, use their existing names. For a home elsewhere, [register its directory in place](#any-compatible-client).

```bash
cx status         # find your existing profile
cx migrate work   # preview old shared links without changing anything
cx home work      # print the absolute path for this client
```

Replace `work` with the profile that holds your sessions. If `home` reports linked context, [review those links](#upgrading-from-1x) first. Set the printed path as `CODEX_HOME` in just that client. Repeat with a different directory for each additional client that supports it.

**Check the account in each client.** A profile name identifies a directory. Only the client can confirm who is signed in. Two clients using the same directory still share local state.

## ChatGPT Desktop and an existing Codex agent in Zed

1. **Leave Desktop as it is.** It keeps its own sign-in and settings. `cx` does not inspect or configure it.
2. **Locate the original Zed home.** Follow the quick start above. Compare the path with Zed’s current settings. If Zed used the default, check where `~/.codex` pointed when the threads were created. `cx last work` can help identify the latest local session file.
3. **Keep the same agent.** In Zed user settings, find the existing entry under `agent_servers` (for example `codex-acp`). Save its previous setting. Add just this key to its `env` object, creating the object if needed. Use the absolute path from `cx home work`, escaped for JSON.

   ```json
   {
     "CODEX_HOME": "<absolute path printed by cx home work>"
   }
   ```

4. **Restart the agent or reopen Zed.** Verify the account with `/status` if supported. Open a familiar thread in the same project before sending a message. If anything looks wrong, stop and restore the previous setting. If you detached links, see [rollback](#rollback).

Keep the agent ID, type, command, arguments and other environment variables. No new agent, thread import, logout or global export is required. An empty home cannot recover threads. If the original home is a real `~/.codex` directory, registering it still leaves it shared with clients using that default.

See [Zed external agents](https://zed.dev/docs/ai/external-agents) and the [Zed settings schema](https://github.com/zed-industries/zed/blob/main/crates/settings_content/src/agent.rs). This example assumes Zed passes the agent’s environment to the local ACP process.

## Installation

Use Bash 3.2+ and standard Unix utilities on Linux, macOS or Windows via WSL/WSL2. The filesystem must support Unix symlinks. In WSL use paths and clients in the same environment. Only `cx run` and `cx login` need a `codex` executable in `PATH`.

To try this version alongside an older installation, open the branch containing this guide on GitHub and choose **Code → Download ZIP**. Extract it and run these commands from the extracted directory or a checkout of the same version.

```bash
bash ./cx --version   # expect cx 2.0.0
bash ./cx status
```

You can use `bash ./cx` in place of `cx` throughout this guide. To install the script permanently, choose a directory on your `PATH`. The following command replaces any existing `cx` at that destination.

```bash
mkdir -p "$HOME/.local/bin"
install -m 755 cx "$HOME/.local/bin/cx"
cx --version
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
```

- Replace `work` with `--all` for an explicit bulk operation. Apply and rollback require a selection. The preview lists paths without reading file contents.
- Only direct symlinks to the matching item in `$CX_SHARED` are parked. For example, `work/config.toml` becomes `work/.cx-v1-config.toml`. Relative targets keep their original spelling. The same rule covers `AGENTS.md`, `AGENTS.override.md`, `MEMORY.md`, `PROTOCOL.md`, `skills`, `prompts`, `rules` and `memories`. Local files, unrelated links, shared sources, `~/.codex` itself, credentials, databases and thread files stay in place.
- **Detaching a shared config means its settings stop applying.** No content is copied into the private home. Review provider, login storage, sandbox, approval and other settings before starting the client. If the old settings are necessary, keep the links explicitly or prepare a private config first. A default client following a legacy link to this profile also sees the change.
- Foreign links are reported and skipped. By default `home`, `run`, `exec` and `login` reject linked context. Review those links manually. Linked credentials and session stores are rejected even with `--shared`.

### Apply

After reviewing the preview, close clients using the selected home. Run this only if you want to detach the listed shared links.

```bash
cx migrate work --apply
cx home work
```

### Rollback

Close those clients again. To restore the original links, run the following command using the same profile and shared directory.

```bash
cx migrate work --rollback
```

Restore the previous client environment setting separately. If a client has created a file such as `config.toml` in the meantime, rollback stops before replacing it. Preserve any conflicting items separately before retrying.

Apply and rollback check the entire selection for collisions before changing it. Each rename is independent. After an interruption inspect the preview, then retry or roll back. Repeating either action is safe.

### Optional shared context

To deliberately retain existing links, use `cx home --shared work` or `cx run --shared work`. This accepts **all** listed context links for that invocation. Links already present on disk remain effective for clients launched directly. To opt in on a fresh profile, run `cx sync` and explicitly link only the desired shared item into the chosen home at an unused path. A shared `AGENTS.md` includes shared memory. Keep secrets out of it.

`cx sync` rebuilds shared `AGENTS.md` from `PROTOCOL.md` and `MEMORY.md`. `cx mem` and `cx proto` edit those shared sources using `VISUAL` or `EDITOR` and rebuild. `cx limit [bytes]` reads or changes the shared document limit. These commands never distribute links or take a config from another profile.

## Commands and compatibility

| Command | Behavior |
| --- | --- |
| `cx`, `cx menu` | Interactive chooser on a terminal, otherwise status. No initialization on entry. |
| `cx status` / `cx ls` | List homes, local metadata, linked context and any legacy link. |
| `cx register NAME DIRECTORY` | Give an existing directory a name without moving its contents. |
| `cx home NAME` | Print the absolute path for one client. |
| `cx run NAME [ARGS...]` | Run the Codex CLI in the selected home. |
| `cx exec NAME -- COMMAND [ARGS...]` | Run any compatible client in the selected home. |
| `cx migrate [NAME]` | Preview shared links. See [apply](#apply) and [rollback](#rollback) for explicit changes. |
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
