# cx

Zero-dependency multi-account manager and cross-account shared memory bridge for OpenAI Codex (CLI and ACP editors such as Zed, VS Code, Cursor, or Neovim).

## Overview

OpenAI Codex binds rate limits and server-side threads to a single account stored in `~/.codex/auth.json`. Switching accounts manually overwrites session credentials, and a new account starts without awareness of previous decisions or project state.

`cx` solves both problems in a single Bash script:

- **Account isolation:** Each profile lives in its own `CODEX_HOME` directory under `~/.codex-vault/<profile>`, switched via the `~/.codex` symlink.
- **Shared memory injection:** A single `~/.codex-shared/MEMORY.md` file is atomically compiled with `PROTOCOL.md` into `~/.codex-shared/AGENTS.md` and symlinked across all profiles. Every account starts with up-to-date context embedded in its system instructions.
- **Parallel execution:** Run one account inside an ACP editor while launching another account in a terminal (`cx run <profile>`) without token collisions.
- **Safe migration:** `cx init` preserves any existing `AGENTS.md` (backing it up to `AGENTS.orig.md` and importing it into `MEMORY.md` if `MEMORY.md` does not yet exist), refuses to overwrite an external `~/.codex` symlink, and shares `config.toml`, `skills`, `prompts`, and `rules`.
- **Interactive TUI:** Keyboard-driven menu (`up`/`down`, `j`/`k`, `1-9`, `0`, `q`) with live `AGENTS.md` byte-limit tracking, automatic ASCII fallback for non-UTF-8 locales, and `NO_COLOR` support.

## Requirements

- Bash 3.2+ (Linux, macOS, or Windows via WSL/WSL2)
- OpenAI Codex CLI (`codex`) installed in `PATH`

No external TUI dependencies (`fzf`, `gum`, `dialog`) are required.

## Installation

```bash
mkdir -p ~/.local/bin
curl -fsSL https://raw.githubusercontent.com/novaca1n/cx/v1.2.1/cx -o ~/.local/bin/cx
chmod +x ~/.local/bin/cx
```

Make sure `~/.local/bin` is in your `PATH`.

## Quick Start

1. **Initialize the vault** (migrates an existing `~/.codex` directory into the `default` profile if present):
   ```bash
   cx init
   ```

2. **Authenticate profiles:**
   ```bash
   cx login work
   cx login personal
   ```
   *(If using `--device-auth`, enable "Enable device code sign-in for Codex" in your ChatGPT Security Settings. Pass `--browser` for local browser auth.)*

3. **Launch the interactive menu:**
   ```bash
   cx
   ```
   Or switch directly from the CLI:
   ```bash
   cx use work
   ```

## CLI Reference

| Command | Description |
| :--- | :--- |
| `cx` | Open the interactive TUI menu (prints status if non-TTY) |
| `cx init [profile]` | Initialize vault and safely migrate existing `~/.codex` |
| `cx login <profile> [opts]` | Authenticate a profile (`--device-auth` [default] or `--browser`) |
| `cx use <profile>` | Switch `~/.codex` symlink, sync memory, and restart `codex-acp` |
| `cx run <profile> [args]` | Run an isolated `codex` CLI session without changing `~/.codex` |
| `cx sync` | Rebuild `AGENTS.md` from `PROTOCOL.md` and `MEMORY.md` |
| `cx mem` | Edit `MEMORY.md` in `VISUAL` or `EDITOR` and auto-sync on exit |
| `cx proto` | Edit `PROTOCOL.md` in `VISUAL` or `EDITOR` and auto-sync on exit |
| `cx limit [bytes]` | Show or set `project_doc_max_bytes` in shared `config.toml` |
| `cx last [profile]` | Print the path to the newest session log for a profile |
| `cx status` | Display active profile, memory usage, auth state, and sessions |
| `cx rm <profile>` | Permanently delete a non-active profile from the vault |

## Directory Layout

```text
~/.codex -> ~/.codex-vault/<active-profile>

~/.codex-vault/                 # chmod 700
├── work/
│   ├── auth.json
│   ├── sessions/
│   ├── AGENTS.md   -> ~/.codex-shared/AGENTS.md
│   └── config.toml -> ~/.codex-shared/config.toml
└── personal/
    ├── auth.json
    ├── sessions/
    ├── AGENTS.md   -> ~/.codex-shared/AGENTS.md
    └── config.toml -> ~/.codex-shared/config.toml

~/.codex-shared/                # chmod 700
├── MEMORY.md       # Cross-account live context updated by agents
├── PROTOCOL.md     # Handoff instructions
├── AGENTS.md       # Auto-generated combination of PROTOCOL.md + MEMORY.md
├── config.toml     # Shared Codex configuration (optional)
├── skills/         # Shared skills (optional)
├── prompts/        # Shared prompts (optional)
└── rules/          # Shared rules (optional)
```

## Environment Variables

| Variable | Default | Description |
| :--- | :--- | :--- |
| `CX_VAULT` | `~/.codex-vault` | Directory storing isolated profiles |
| `CX_SHARED` | `~/.codex-shared` | Directory storing shared memory and configs |
| `CX_LINK` | `~/.codex` | Active Codex home symlink |
| `VISUAL` / `EDITOR` | `vi` | Editor used by `cx mem` and `cx proto` |
| `NO_COLOR` | unset | Set to any non-empty value to disable ANSI colors |

## Security Notes

- Both `~/.codex-vault` and `~/.codex-shared` are restricted to `chmod 700`.
- `MEMORY.md` is shared globally across all profiles and embedded into system instructions. Keep project secrets out of `MEMORY.md` and use repository-local `PROJECT_STATE.md` files for isolated project state.

## License

MIT
