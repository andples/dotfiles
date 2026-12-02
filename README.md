# dotfiles

My shell, git, prompt and editor config, shared between macOS (zsh) and Linux (bash,
including [Omarchy](https://omarchy.org) and machines where I don't have admin rights).
Every helper works the same in bash and zsh. Fork it and make it yours.

## What's in it

**Aliases**
- `..` / `...` / `....`: go up one, two or three folders
- `ls`, `lsa`, `lt`: eza listing, listing with hidden files, two-level tree with git status
- `g`: git · `gcm "msg"`: commit · `gcam "msg"`: commit all changes
- `gsend`: add everything, commit "wip" and push
- `ff` / `eff`: fuzzy-find a file with a preview / open it in nvim
- `decompress`: `tar -xzf`

**Shell functions**
- `proj`: fuzzy-pick a folder or repo and cd there (Ctrl-O also opens it in Zed)
- `cresume`: resume any Claude Code session from any folder (`-c`: only this folder's)
- `zedo`: open a folder in Zed · `nf`: fuzzy-search recently opened nvim files
- `gco`: git checkout, or pick a branch with fzf
- `mkcd`: make a folder and cd into it · `path`: `$PATH` one entry per line
- `port N` / `killport N`: show or kill what's listening on a port
- `sshmux HOST`: ssh into a tmux session there, so it survives the connection dropping
- `serve [port]`: HTTP server in the current folder
- `extract`: unpack any archive · `compress`: make a `.tar.gz`
- `venv`: activate the folder's venv · `uve`: set up a uv project with a direnv `.envrc`
- `pb`: copy stdin to the clipboard · `cheat X`: look X up on cheat.sh

**Scripts** (`~/.local/bin`)
- `send`: copy files to another machine over SSH, fuzzy-picking both ends
- `recentdl [n]`: move your newest download(s) into the current folder
- `claude-rc`: keep Claude Remote Control sessions running in tmux
- `claude-sessions`: list every Claude Code session (behind `cresume`)
- `projects` / `pick-dir`: list git repos / fuzzy-pick a folder (behind `proj`)
- `peek file.md`: show Markdown formatted in the Peek app
- `pdfview`: PDF viewer that reloads on change and jumps to the LaTeX line
- `typview`: live Typst preview beside Zed
- `zed-keys`: cheat sheet of this config's Zed keys and tasks

**Notes**
- `notes [NAME]`: open the notes folder, or open/start a Typst note
- `notes -p NAME`: its PDF · `notes template NAME`: switch between `classic` and `math`
- `notes pdfs`: GitHub Action that builds every note to PDF daily
- `notes-sync`: commit, rebase and push `~/notes`, every 2 minutes

**Zed** (vim mode, space leader)
- `space p`: preview (Markdown, LaTeX PDF, Typst) · `space r` / `R`: re-run / pick a task
- `space t`: run the test or `main` at the cursor
- `space o` / `O` / `z`: recent projects / open folder / `proj` picker
- `space g g`: git panel, plus stage, undo, blame and history under `space g`
- `space f` `/` `e` `j`: files, search, file tree, terminal
- `space d` `a` `c` `F`: diagnostics, code actions, rename, format
- Python, OCaml, Rust, C/C++, LaTeX, Typst and Markdown set up

**Git defaults**
- `main` as the default branch, rebase on pull with autostash, push sets up the remote
- zdiff3 conflicts, histogram diffs, rerere, branches sorted by most recent

**Everything else**
- Starship prompt with machine name, folder and git status
- zoxide as `cd`, plus fzf, mise, direnv and opam when they're installed
- Minimal nvim config, `.zshrc` (macOS), `.inputrc`
- One `AGENTS.md` for Claude Code, Codex, opencode and pi
- Machine-only settings and secrets in `local.sh` / `secrets.sh`, outside the repo
- `zed-playground` submodule for trying the Zed setup

## Install

```sh
git clone https://github.com/andples/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh
```

`install.sh` needs nothing but `sh`. It lists the packages with this machine's defaults
ticked (type numbers to toggle, enter to install), symlinks each file into `$HOME` (like
`stow --no-folding`), moves anything in the way to `~/.dotfiles-backup/`, and is safe to re-run.

- `./install.sh -y` installs the defaults without asking (so does running it without a terminal)
- `./install.sh -n` shows what it would do without changing anything
- `./install.sh git zsh` installs just those packages
- `./install.sh --check` only checks for missing tools
- `./install.sh peek` (macOS) downloads, builds and installs Peek, the Markdown viewer below

Packages marked personal below are mine (private repos, my agent instructions) and are only
ticked on my machines: gh logged in as me, `DOTFILES_OWNER=1`, or a `~/.config/dotfiles/owner`
file. `DOTFILES_OWNER=0 ./install.sh -n` shows what anyone else gets. A package that can't
work on this OS is left out of the list, and skipped if you name it.

At the end it lists missing tools (fzf, zoxide, eza, starship, ...) with the install command
for your OS (brew, pacman, apt, dnf, zypper). Without admin rights it suggests
[mise](https://mise.jdx.dev), which installs into your home folder. It never installs anything
itself, and a missing tool never makes it fail.

## Packages

| Package | Goes to | Installed on |
|---|---|---|
| `shell` | `~/.config/shell/shared.sh`: aliases and functions for bash and zsh | everywhere |
| `bin` | `~/.local/bin/`: helper scripts like `recentdl` and `send` | everywhere |
| `git` | `~/.config/git/dotfiles.gitconfig`, included from your own `~/.config/git/config` | everywhere |
| `starship` | `~/.config/starship.toml`: prompt with machine name, folder, git branch and status | everywhere |
| `agents` | `~/.config/agents/AGENTS.md`, linked from Claude Code, Codex, opencode and pi | personal |
| `zsh` | `~/.zshrc` | macOS |
| `nvim` | `~/.config/nvim/init.lua`: minimal, no plugins, for quick edits | not Omarchy (it has LazyVim) |
| `zed` | snippets merged into `~/.config/zed/settings.json` (see below) | wherever Zed has been opened |
| `readline` | `~/.inputrc` | bash without Omarchy |
| `direnv` | `~/.config/direnv/direnvrc`: `layout uv` for the `.envrc` that `uve` writes | where direnv is installed |
| `ghostty` | `~/.config/ghostty/dotfiles.conf`, included from your own `~/.config/ghostty/config` | macOS, where Ghostty is installed |
| `karabiner` | Karabiner-Elements key remaps: hold Right Shift for brackets, Escape key off, Command/Option swapped on one external keyboard (see [Karabiner](#karabiner)) | macOS, where Karabiner is installed |
| `aerospace` | `~/.config/aerospace/aerospace.toml`: AeroSpace window manager, one workspace per app, left Option + home-row keys (Colemak-DH letters) | macOS, where AeroSpace is installed |
| `claude-rc` | `claude-rc` in `~/.local/bin`, plus a background check every minute and at boot (systemd timer, or a launchd agent on macOS) that keeps Remote Control servers running (see below) | when picked |
| `notes` | `notes` and `notes-sync` in `~/.local/bin`, Typst templates, a 2-minute sync timer (see [Notes](#notes)) | when picked |
| `peek` | builds the Peek app (see [Peek](#peek)) | personal, macOS, when picked |

On Linux, `install.sh` adds one line to `~/.bashrc` that loads `shared.sh`, rather than
replacing `~/.bashrc`.

## Zed

Zed can't include other files and rewrites its own `settings.json`, so that file isn't
linked. Instead each `zed/<topic>.json` snippet (e.g. `ocaml.json`) is merged into it:
keys from the snippets win and everything else you've set is kept. The old file is backed
up first, since comments in it don't survive the merge. Re-run `./install.sh zed` after
editing a snippet. Removing a key from a snippet doesn't remove it from `settings.json`.
Merging needs `python3`; without it the step is skipped. `keymap.json` and `tasks.json`
(under `zed/.config/zed/`) are linked as usual.

Set up for Python (ty + ruff), OCaml, Rust (clippy), C/C++ (clangd), LaTeX, Typst and
Markdown. Language servers are downloaded by Zed itself; the toolchains are yours to install.

| Key (vim normal mode) | Does |
|---|---|
| `space p` | Markdown: pop it up formatted in [Peek](#peek) (`space P`: Zed's preview beside the file). LaTeX: open the PDF at the cursor. Typst: live preview beside Zed, click to jump, or the PDF where the preview isn't set up (`space P`: always the PDF) |
| `space r` / `space R` | re-run last task / pick a task (run file, tests, builds…) |
| `space t` | run the test or `main` at the cursor |
| `space o` / `space O` / `space z` | recent projects / open any folder (Zed's fuzzy picker, not the macOS dialog) / folder picker (same as `proj`: frequent folders, repos, or type a path) |
| `space g g` | git panel (stage, commit, push); `space g` + `s` stage hunk, `r` undo hunk, `b` branch, `l` blame, `h` file history |
| `space f` `space /` `space e` `space j` | files, project search, file tree, terminal |
| `space d` `space a` `space c` `space F` | diagnostics, code actions, rename, format |

In Typst, LaTeX and Markdown, long lines wrap to the window (whatever its width or zoom),
`j`/`k` move by the lines you see (`gj`/`gk`: real lines) and relative line numbers count
those lines too, so `5j` lands where the gutter says; `gq` rewraps a paragraph for real.

LaTeX builds with latexmk on every save and the PDF follows the cursor. PDFs open through
`pdfview` (in `bin`): Skim on macOS, Zathura on Linux; both reload on change. For the jump
back from the PDF (Cmd-Shift-click in Skim), set Skim → Settings → Sync → Preset: Custom,
Command: `/Applications/Zed.app/Contents/MacOS/cli`, Arguments: `"%file":%line`.
Typst writes its PDF on save. `space p` opens tinymist's live preview (what VS Code shows in
its side pane) through `typview`: it updates as you type, and clicking in it moves the
cursor. On macOS it's LocalView, a tiny borderless viewer (built from
`bin/.local/share/localview/LocalView.swift` on first use, no Dock icon), on the right half of
Zed's window. As you type, it scrolls to what you're editing: Zed runs tinymist through `tinymist-follow`
(in `bin`), which asks it to scroll the preview after each edit. It takes Zed's theme colours (pages included) and doesn't bounce past the edges. A small
menu bar icon shows it's running (its menu closes or reloads it). It hides while Zed shows a non-Typst
file and quits a minute later, or when Zed quits; `space p` again closes it, and Zed gets
its full width back. Placing Zed needs Zed, and following it needs LocalView, in System Settings → Privacy →
Accessibility. On Linux it's a Chromium app window, or the default browser.

### Peek

`peek file.md` (in `bin`) pops Markdown up formatted in Peek, a small macOS viewer app built
separately (private repo; `./install.sh peek` clones it to `~/.local/src/peek` and installs it).
It opens `.md` files by default and has vim keys: `esc` closes, `space p` full window,
`i` edits in Zed, `space ?` lists the rest. Without Peek, `peek` opens the file in the
system's default app, so nothing here needs it.
`space ?` in Zed shows the cheat sheet of this config's keys in it.

In the shell, `proj` fuzzy-picks a folder: the ones you visit most (zoxide) first, then every
git repo under `$PROJECT_DIRS` (default `~/Documents ~/dotfiles ~/code ~/src ~/projects`).
Type a path (`~/`, `/`) to browse instead, Tab to go into a folder. Enter cd's there,
Ctrl-O also opens it in Zed. `space z` in Zed is the same picker.

`zed-playground/` (a submodule: `git submodule update --init`) has a small project in each
language and a checklist for trying all of the above. Open it in Zed with `space O`.

## Notes

Notes in a git repo at `~/notes`, written in [Typst](https://typst.app) (good for maths) and
read as PDFs. `notes` opens the folder in Zed, `notes NAME` opens (or starts)
`~/notes/NAME.typ`, `notes -p NAME` opens its PDF. Zed rebuilds the PDF on every save, and
PDFs aren't committed. Markdown still works: `notes NAME.md`, read in Peek. The first run
clones your notes repo: `<your GitHub user>/notes` (from `gh`), which it offers to make,
private, if you don't have one. Set `NOTES_REPO` (owner/repo or a git URL) in `local.sh` to
use another. The sync timer starts once `~/notes` exists.

Every note imports `~/notes/template.typ`, a copy of one of the templates in
`notes/.local/share/notes/templates/`: `classic` (the default, LaTeX look) or `math` (accent
colour, tinted boxes for definitions and theorems). `notes template --preview` renders a
sample note in both, `notes template NAME` switches. They share the same functions (`#definition`,
`#theorem`, `#lemma`, `#proof`, `#example`, `#remark`), so switching never means editing notes.

`notes pdfs` (once per notes repo) adds a GitHub Action that builds every note to PDF daily
and publishes them on the repo's `latest` release, to read from anywhere
(`github.com/<you>/notes/releases/latest`, or the GitHub app). It skips days with no new
commits, so it uses well under the free Actions minutes. Pushing it over https needs
`gh auth refresh -h github.com -s workflow` first; `notes pdfs` says so if it's missing.

`notes-sync` commits whatever changed, rebases onto the remote and pushes; installing the
package runs it every 2 minutes (a systemd user timer on Linux, a launchd agent on macOS) and
`notes` runs it when it opens. Offline it waits for next time. On a conflict it stops with
the repo as it is and sends one notification: fix the file, `git add` it,
`git rebase --continue`. It never forces anything. Logs: `journalctl --user -u notes-sync`,
or `~/Library/Logs/notes-sync.log`.

## A new Mac

`Brewfile` lists the command-line tools and apps this Mac has, so a new one gets them in one
go (it skips anything already installed; delete lines you don't want first):

```sh
brew bundle --file ~/dotfiles/Brewfile
```

`./macos-defaults.sh` sets the macOS settings that would otherwise be clicked through again:
fast key repeat with no accent popup, no autocorrect, Finder showing hidden files, extensions
and the path bar in list view, no `.DS_Store` files on network and USB drives, an auto-hiding
Dock without recent apps, no Stage Manager, and screenshots in `~/Documents/Screenshots`.
`./macos-defaults.sh -n` shows what it would change. Some settings need a log out.

### Karabiner

Karabiner-Elements rewrites `karabiner.json` itself and doesn't notice changes made through a
link, so `install.sh` copies the repo's copy only when there's none yet, and links the rule
files in `assets/` as usual. After changing a remap in Karabiner's window, save it to the repo
with `cp ~/.config/karabiner/karabiner.json ~/dotfiles/karabiner/`.

## Servers on another machine

`devtunnel` (macOS) keeps one SSH connection open to a dev server and forwards every port
that starts listening there, so `http://localhost:PORT` on the Mac reaches the same port on
the server: start `npm run dev` over there and open it here, nothing to set up per project.
It checks for new ports every few seconds, and if a port is already taken on the Mac it uses
PORT+10000 instead. Set it up once:

```sh
devtunnel install   # starts now and at every login, restarts if it dies
devtunnel status    # what's forwarded; `devtunnel logs`, `restart`, `uninstall`
```

The server is `"host"` in `~/.config/devtunnel/config.json` (created on first run): a host
from `~/.ssh/config` or a Tailscale name you can ssh into without a password. The same file
sets the port range, ports to skip, and how often it checks.

`ports` lists every server listening on this machine and what it is: the page's title if it
serves a web page, otherwise the Docker container, the app (Zed, Claude Code, AirPlay...) or
the command, with the folder it was started in. Ports forwarded by `devtunnel` show the
command and folder on the server (`server:~/project`). `ports 5173` shows just one, `ports -n`
skips asking each server for its title. To free a port: `port 5173` shows what's listening,
`killport 5173` stops it (local servers only).

## Junk at the prompt after SSH drops

If an SSH session running a full-screen program (Claude Code, nvim, htop...) dies without
it exiting, for example because the Mac locked and went to sleep, the terminal is left with
that program's modes switched on: mouse tracking, focus events, the kitty keyboard protocol.
Ghostty then reports every mouse move and key to your local shell, which prints them as
text like `35;142;38M` or `997;2n`.

- Both shells switch those modes off before every prompt (`_dotfiles_reset_modes` in
  `shared.sh`), so the junk stops as soon as you're back at a local prompt. `reset` does the
  same by hand anywhere else.
- `sshmux HOST` connects to a tmux session called `main` on HOST, starting it if needed
  (`sshmux HOST work` for another name). The program keeps running when the connection
  drops; run `sshmux HOST` again to get back to it. If HOST has no tmux, it's a plain
  login shell. For a short name, add an alias to `local.sh`, e.g. `alias box='sshmux box'`.

## Menu bar stuck in full-screen apps (macOS)

Sometimes, after a display is plugged in or out, full-screen apps keep the menu bar and the
window's title bar showing at the top until a reboot. macOS's MenuBarAgent ends up with the
menu bar marked as visible. It fails in two ways:

- **Logged:** it misses the display change, and WindowServer logs
  `com.apple.menubaragent) did not respond`.
- **Silent:** it answers in time but still gets it wrong, with nothing logged. Seen when a
  monitor was connected as the Mac woke from sleep.

Restarting MenuBarAgent fixes both; macOS relaunches it at once.

- `fixmenubar` restarts it now; then take the app out of full screen and back in.
- `fixmenubar install` does it automatically: a login agent waits on the system log (doing
  nothing otherwise) and restarts MenuBarAgent about 3 seconds after every display is plugged
  in or out, once per change. The menu bar flickers for about a second when it does.
- `fixmenubar status` shows whether the agent is running and what it last did; everything it
  sees and does goes to `~/Library/Logs/fixmenubar.log`. `fixmenubar uninstall` removes it.

If the bar gets stuck and the log shows no restart just before it, something other than a
display change caused it: run `fixmenubar` by hand, and look in
`log show --last 1h --predicate 'process == "MenuBarAgent"'` for what happened. Others have
reported the same thing on macOS 27:
[dimble #166](https://github.com/fif7y/dimble/issues/166) (fixed by restarting MenuBarAgent).

## Your own settings and secrets

Keep anything personal or machine-specific outside the repo. `shared.sh` loads these last,
if they exist, so they can override anything:

| What | Where |
|---|---|
| Machine-only aliases, functions, exports | `~/.config/shell/local.sh` |
| Machine-only notes for AI agents (folder layout etc.) | `~/.config/agents/local.md` |
| API keys and other secrets (`chmod 600`) | `~/.config/shell/secrets.sh` |
| SSH hosts and usernames | `~/.ssh/config` |
| Git name, email, credential helpers | `~/.config/git/config` |
| Secrets for one project | that project's `.envrc` (loaded by direnv) |

The prompt starts with a short machine name: `mac` on macOS, `oma` on Omarchy, otherwise
the hostname. Set `export MACHINE_NAME=...` in `local.sh` to change it.

To leave macOS's standard folders (Desktop, Documents, Downloads, ...) out of `ls` in your
home folder, set `export LS_HIDE_HOME_DIRS=1` in `local.sh`. Set it to an eza glob such as
`'Desktop|Music'` to choose the folders yourself. Other folders list as normal.

`send` copies files to another machine and lets you fuzzy-pick both the local files and the
remote folder. Give the machine a nickname in `~/.ssh/config` and set
`export SEND_HOST=<nickname>` in `local.sh`. See `send --help`.

`claude-rc` keeps Claude Remote Control running in a tmux session called `rc`: servers
(`claude-rc add NAME DIR --server`, which you start sessions on from the app) and single
conversations (`claude-rc add NAME DIR`, or `--resume ID` to continue one).

To have that happen on its own, so a crash or reboot needs nobody to SSH in:

```sh
git clone https://github.com/andples/dotfiles && cd dotfiles && ./install.sh claude-rc
```

That links `claude-rc`, runs `claude-rc install` (a check every minute and at boot; on
Linux it also turns on lingering, so it starts before anyone logs in), and asks for a folder
to serve. Each check starts what's missing and restarts what exited. A restarted server
rejoins the same Remote Control environment, so the sessions you started from the app come
back too, each the next time it gets a message. Right after a crash the folder can count as
"already served" for a minute; the next check tries again. If Claude gets logged out, the
checks wait for `claude-rc restart --login`. `claude-rc log` shows what they did,
`claude-rc uninstall` stops them, `claude-rc ls --json` lists everything for scripts and
dashboards. The list lives in `~/.config/claude-rc/`, outside the repo. See
`claude-rc --help`.

`cresume` resumes any Claude Code session, whatever folder you're in: it lists every
project's sessions newest first (with the start of each conversation alongside), and after
you pick one it changes to that session's folder and runs `claude --resume`. `cresume poker`
starts with "poker" typed; `cresume -c` lists only the current folder's sessions.

## Agent instructions

Edit `agents/.config/agents/AGENTS.md`. Every agent's global instructions file links to it,
so one change applies to all of them.

## Using stow instead

`stow --no-folding shell bin git starship agents zsh` works too. Stow refuses to overwrite
real files, so move them out of the way first. `--no-folding` stops it from replacing a whole
directory like `~/.claude` with a single link. With stow, add the git include yourself:
`git config --file ~/.config/git/config include.path dotfiles.gitconfig`.

## Tests

`tests/install/run-all.sh` runs `install.sh` and the shell config in Docker, once per kind
of machine, and exits non-zero if anything fails (about 2 minutes the first time, while it
builds the images; under a minute after that):

```sh
tests/install/run-all.sh               # every machine
tests/install/run-all.sh arch locked   # just these
VERBOSE=1 tests/install/run-all.sh     # print every check, not just failures
```

| Machine | Stands in for |
|---|---|
| `arch`, `omarchy` | the Omarchy machine (Arch, bash), plain and with `/usr/share/omarchy` |
| `ubuntu`, `debian`, `fedora` | apt and dnf machines, admin user |
| `locked` | a machine without admin rights or tools: no sudo group, no git, zsh, python3 |
| `alpine` | busybox `sh` and tools, to catch non-POSIX shell and GNU-only flags |
| `bash32` | the bash macOS ships (3.2), for `bin/` and `shared.sh` |

Each one installs into scratch homes (empty, lived-in, an older install with stale links,
owner and not), never into a real one, and checks that:

- nothing is lost: every file that was there is still there, unchanged, or in
  `~/.dotfiles-backup/`; the files it adds to (`.bashrc`, git config, Ghostty config) only
  gain lines; nothing outside a package's paths or outside `HOME` changes; only broken links
  into the repo are cleaned up
- a second run and a dry run (`-n`) change nothing
- every package file is linked to the right repo file, and `-y` picks the right packages
- `--check` gives the right install command, with sudo only for admins
- bash and zsh start with nothing on stderr, show the machine name in the prompt, define
  every helper, and the safe helpers run; startup times are printed
- every `bin/` script passes a syntax check and runs `--help` (or similar) without crashing

The macOS paths run on Linux with a `uname` that says Darwin and a fake `launchctl` (picked
packages, the launchd agent, Ghostty, Karabiner). That can't catch BSD-vs-GNU differences
in the tools themselves: for that, run it on a Mac, or see the macOS job in
`.github/workflows/test.yml`. `tests/claude-rc/run.sh` tests `claude-rc install` on a systemd
machine separately. shellcheck findings are listed, and new ones (not in
`tests/install/shellcheck-known.txt`) are pointed out, but they don't fail the run.

## License

[MIT](LICENSE)
