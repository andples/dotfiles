# Git commit conventions

- Never include a `Claude-Session:` link (or any session URL) in commit messages.
- Only include `Co-Authored-By: Claude ...` attribution for large-scale changes (e.g. substantial features, multi-file refactors) — not for small or routine commits (typo fixes, small tweaks, one-liners).

# tmux safety

- Never run bare `tmux kill-server`, `pkill tmux`, or `killall tmux` — the user's default tmux server hosts their long-running `claude remote-control` sessions, and killing it takes down every session at once (this happened on 2026-10-12).
- When you need tmux for testing (e.g. driving a TUI), always use a private socket: `tmux -L <name> new -d ...`, `tmux -L <name> send-keys ...`, `tmux -L <name> kill-server`. Never touch sessions on the default socket you didn't create.

# Starting agent sessions

- The user starts agent sessions through **Paseo** on every machine, never a bare `claude` in a terminal. When suggesting a new session, give a ready command, not "run `claude`, then say …": `paseo run --no-wait --provider claude --title "<short title>" --cwd <repo> "<first prompt>"`.
- If the repo isn't on that machine yet, put `paseo clone <owner/repo> --dir <parent folder>` first.
- When asked to start the session yourself, run that command. From inside a Paseo agent it becomes your subagent. It only reaches the current machine unless `paseo host ls` shows another. Flags: `paseo run --help`.

# This machine

Notes that only apply to this computer (folder layout, local quirks) live outside this repo. Read them if the file exists: @~/.config/agents/local.md
