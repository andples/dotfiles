#!/usr/bin/env bash
# Checks install.sh and the shell config inside one test container (run-all.sh starts it).
# bash 3.2 compatible: no associative arrays, mapfile or ${var,,}.
#
#   check.sh MACHINE    arch, omarchy, ubuntu, debian, fedora, alpine, locked or bash32
#
# The repo is mounted read-only at /src. Every scenario gets a scratch HOME under ~/t/
# with its own copy of the repo at $HOME/dotfiles, like a real clone. The container's own
# HOME is never installed into. Output: section headers, FAIL lines, notes; VERBOSE=1 also
# prints every passing check.
set -u
machine=${1:?usage: check.sh MACHINE}
SRC=${SRC:-/src}
WORK=$HOME/t
BASE_PATH=$PATH
TAB=$(printf '\t')
fails=0
passes=0
rm -rf "$WORK" && mkdir -p "$WORK" || exit 1

ok() { passes=$((passes + 1)); [ -z "${VERBOSE:-}" ] || echo "  ok: $*"; }
bad() { fails=$((fails + 1)); echo "  FAIL: $*"; }
note() { echo "  note: $*"; }
section() { echo "-- $*"; }
have() { command -v "$1" >/dev/null 2>&1; }
check() { # check DESCRIPTION COMMAND...
  local d=$1; shift
  if "$@"; then ok "$d"; else bad "$d"; fi
}
indent() { sed 's/^/      /'; }

omarchy=
[ "$machine" = omarchy ] && omarchy=1
admin=
id -nG | tr ' ' '\n' | grep -qxE 'wheel|sudo|admin' && admin=1

# ---------------------------------------------------------------------------------------
# What install.sh is expected to do, worked out independently of it

ALL_LINUX="shell bin git starship agents zsh nvim readline zed direnv tmux ssh ghostty karabiner aerospace claude-rc notes peek"
MAC_ONLY="ghostty karabiner aerospace peek"
# what -y installs (the spec in the handoff): OWNER OMARCHY OS ZEDDIR DIRENV (1 or empty)
expected_defaults() {
  local d="shell bin git starship"
  [ -n "$1" ] && d="$d agents"
  [ "$3" = macos ] && d="$d zsh"
  [ -z "$2" ] && d="$d nvim readline"
  [ -n "$4" ] && d="$d zed"
  [ -n "$5" ] && d="$d direnv"
  have tmux && [ -z "$2" ] && d="$d tmux"
  have ssh && d="$d ssh"
  echo "$d"
}

# Files install.sh should link for PKG into home H: rel paths, one per line
linked_files() { # PKG OS H
  local pkg=$1 os=$2 h=$3 rel
  [ -d "$SRC/$pkg" ] || return 0
  [ "$pkg" = ssh ] && return 0   # written into ~/.ssh/config, not linked
  (cd "$SRC/$pkg" && find . -mindepth 1 \( -type f -o -type l \) | sed 's#^\./##' | LC_ALL=C sort) |
  while IFS= read -r rel; do
    case "$pkg/$rel" in zed/.config/*) ;; zed/*) continue ;; esac
    [ "$pkg/$rel" = karabiner/karabiner.json ] && continue
    case "$pkg/$rel" in notes/.config/systemd/*) [ "$os" = macos ] && continue ;; esac
    case "$pkg/$rel" in
      agents/.config/agents/*) ;;
      agents/*) [ -d "$(dirname "$h/$rel")" ] || continue ;;
    esac
    echo "$rel"
  done
}

# Every folder any package could create, and the files install.sh writes rather than links
allowed_paths() {
  local pkg rel
  for pkg in shell bin git starship agents zsh nvim readline zed direnv tmux ghostty karabiner aerospace notes; do
    (cd "$SRC/$pkg" && find . -mindepth 1 | sed 's#^\./##')
  done | while IFS= read -r rel; do
    echo "$rel"
    while case $rel in */*) true ;; *) false ;; esac; do rel=${rel%/*}; echo "$rel"; done
  done
  printf '%s\n' .bashrc .config/git/config .config/zed/settings.json .config/ghostty/config \
    .config/karabiner/karabiner.json Library Library/LaunchAgents .tmux.conf .config/tmux/tmux.conf \
    .ssh .ssh/config \
    Library/LaunchAgents/dotfiles.notes-sync.plist
}
allowed_paths | LC_ALL=C sort -u > "$WORK/allowed"

# ---------------------------------------------------------------------------------------
# Snapshots: one line per path under a folder: rel TAB type TAB content
#   f/x: file (x = executable) and its checksum; l: link and its target; d: folder

snap() {
  local root=$1 rel p
  (cd "$root" && find . -mindepth 1 2>/dev/null | sed 's#^\./##' | LC_ALL=C sort) |
  while IFS= read -r rel; do
    p=$root/$rel
    if [ -L "$p" ]; then printf '%s\tl\t%s\n' "$rel" "$(readlink "$p")"
    elif [ -d "$p" ]; then printf '%s\td\t\n' "$rel"
    elif [ -f "$p" ]; then
      if [ -x "$p" ]; then t=x; else t=f; fi
      printf '%s\t%s\t%s\n' "$rel" "$t" "$(cksum < "$p" | awk '{ print $1 "-" $2 }')"
    else printf '%s\to\t\n' "$rel"
    fi
  done
}
snap_tmp() { { snap /tmp; snap /var/tmp; } 2>/dev/null; }

# ---------------------------------------------------------------------------------------
# Scenario homes

H=
new_home() { # new_home NAME: fresh HOME with the repo copied to $HOME/dotfiles
  H=$WORK/$1
  rm -rf "$H" "$H.pre"
  mkdir -p "$H/dotfiles"
  (cd "$SRC" && tar --exclude=./.git -cf - .) | (cd "$H/dotfiles" && tar -xf -)
}

# A home that has been used for a while, with nothing from these dotfiles yet
fill_typical() {
  printf '# my bashrc\nalias ll="ls -l"\nexport EDITOR=vi' > "$H/.bashrc" # no final newline
  printf '# my zshrc\nsetopt autocd\n' > "$H/.zshrc"
  printf '[user]\n\tname = Someone\n' > "$H/.gitconfig"
  mkdir -p "$H/.config/git" "$H/.config/zed" "$H/.config/nvim/lua" "$H/.config/unrelated" \
    "$H/.local/bin" "$H/.claude" "$H/.config/weird & name" "$H/My Documents" "$H/.ssh"
  printf '[user]\n\tname = Someone\n\temail = someone@example.com\n[credential]\n\thelper = store\n' \
    > "$H/.config/git/config"
  cat > "$H/.config/zed/settings.json" <<'EOF'
// my Zed settings
{
  "theme": "One Dark",
  "ui_font_size": 17, // bigger
  "my_own_key": { "kept": true },
}
EOF
  printf 'set bell-style none\n' > "$H/.inputrc"
  printf 'vim.o.number = true\n' > "$H/.config/nvim/init.lua"
  printf 'return {}\n' > "$H/.config/nvim/lua/user.lua"
  printf 'x=1\n' > "$H/.config/unrelated/app.conf"
  printf '#!/bin/sh\necho mine\n' > "$H/.local/bin/mytool" && chmod +x "$H/.local/bin/mytool"
  printf '{}\n' > "$H/.claude/settings.json"
  printf 'odd\n' > "$H/.config/weird & name/it's [1] \$x.conf"
  printf 'cv\n' > "$H/My Documents/résumé (final) [v2].txt"
  printf 'Host box\n  ServerAliveInterval 60\n' > "$H/.ssh/config" && chmod 600 "$H/.ssh/config"
  mkdir -p "$H/.config/tmux" && printf 'set -g status-position top\n' > "$H/.config/tmux/tmux.conf"
  if [ -n "$omarchy" ]; then
    # Omarchy's ~/.bashrc loads its own rc, which sets up the prompt
    mkdir -p "$H/.local/share/omarchy/default/bash"
    printf 'command -v starship >/dev/null && eval "$(starship init bash)"\n' \
      > "$H/.local/share/omarchy/default/bash/rc"
    printf '\nsource ~/.local/share/omarchy/default/bash/rc\n' >> "$H/.bashrc"
  fi
}

# An earlier install of these dotfiles, from before some packages and files changed
fill_older() {
  local r=$H/dotfiles
  fill_typical
  rm -f "$H/.config/zed/settings.json" "$H/.config/git/config" "$H/.inputrc"
  mkdir -p "$H/.config/shell" "$H/.config/oldpkg/my dir" "$H/.dotfiles-backup/20250101-000000/.config/zed"
  printf '\n[ -f ~/.config/shell/shared.sh ] && . ~/.config/shell/shared.sh\n' >> "$H/.bashrc"
  ln -s "$r/shell/.config/shell/shared.sh" "$H/.config/shell/shared.sh"    # right already
  ln -s "$r/git/.config/git/dotfiles.gitconfig" "$H/.config/git/dotfiles.gitconfig"
  ln -s "$r/readline/.inputrc" "$H/.inputrc"
  ln -s /old/clone/dotfiles/starship/.config/starship.toml "$H/.config/starship.toml" # moved clone
  ln -s "$r/git/.config/git/config" "$H/.config/git/config"                  # the old git layout
  ln -s "$r/zed/.config/zed/settings.json" "$H/.config/zed/settings.json"    # the old zed layout
  cat > "$H/.dotfiles-backup/20250101-000000/.config/zed/settings.json" <<'EOF'
{ "theme": "Ayu Dark", "my_own_key": 1, }
EOF
  ln -s "$r/oldpkg/.config/oldpkg/old.conf" "$H/.config/oldpkg/old.conf"     # stale: remove
  ln -s "$r/bin/.local/bin/oldtool" "$H/.local/bin/oldtool"                   # stale: remove
  ln -s /nonexistent/thing "$H/.config/oldpkg/elsewhere"                     # broken, not ours
  ln -s "$r-old/x" "$H/.config/oldpkg/lookalike"                             # not ours either
  ln -s "$r/old/.oldrc" "$H/.oldrc"                                          # outside the scan
  printf 'mine\n' > "$H/.config/oldpkg/real.conf"
  ln -s .config/tmux/tmux.conf "$H/.tmux.conf"   # the old name, for old tmux, linked to the new one
  printf 'mine\n' > "$H/.config/oldpkg/my dir/a 'b' & c.txt"
}

# ---------------------------------------------------------------------------------------
# Running install.sh in a scratch home: inst [VAR=value ...] -- [ARGS...]
# Output in $H.out, errors in $H.err, exit status in $rc. Never on a terminal.

rc=0
inst() {
  local envs=
  while [ $# -gt 0 ] && [ "$1" != -- ]; do envs="$envs $1"; shift; done
  [ $# -gt 0 ] && shift
  # shellcheck disable=SC2086
  (cd "$H" && env -i HOME="$H" USER=u LOGNAME=u LANG=C.UTF-8 PATH="${SHIM_PATH:+$SHIM_PATH:}$BASE_PATH" \
    $envs "$H/dotfiles/install.sh" "$@") > "$H.out" 2> "$H.err" < /dev/null
  rc=$?
}
inst_ok() { # the run exited 0 with nothing on stderr (ALLOW_ERR: a grep -E of lines allowed there)
  if [ "$rc" != 0 ]; then
    bad "$1: install.sh exited $rc"; indent < "$H.out" | tail -n 15; indent < "$H.err"
    return 1
  fi
  local err
  err=$(grep -vE "${ALLOW_ERR:-^\$^}" "$H.err")
  if [ -n "$err" ]; then bad "$1: install.sh printed errors"; echo "$err" | indent; return 1; fi
  ok "$1: install.sh ran cleanly"
}

# The packages install.sh worked on, from its output: header lines that are a package name
installed_pkgs() {
  grep -xE 'shell|bin|git|starship|agents|zsh|nvim|readline|zed|direnv|tmux|ssh|ghostty|karabiner|aerospace|claude-rc|notes|peek' \
    "$H.out" | tr '\n' ' ' | sed 's/ $//'
}
same_set() { [ "$(printf '%s\n' $1 | LC_ALL=C sort | tr '\n' ' ')" = "$(printf '%s\n' $2 | LC_ALL=C sort | tr '\n' ' ')" ]; }

# ---------------------------------------------------------------------------------------
# Safety: nothing that was in HOME is lost. Compares snapshots $H.before / $H.after,
# with $H.pre a copy of HOME from before the run (for the files install.sh appends to).

new_backups() { # backup folders in $H.after that weren't in $H.before
  grep -E "^\.dotfiles-backup/[^/$TAB]*${TAB}d" "$H.before" | cut -f1 | sed 's#.*/##' > "$H.b0"
  grep -E "^\.dotfiles-backup/[^/$TAB]*${TAB}d" "$H.after" | cut -f1 | sed 's#.*/##' > "$H.b1"
  LC_ALL=C comm -13 "$H.b0" "$H.b1" | tr '\n' ' '
}

check_safety() { # check_safety LABEL
  local label=$1 nb kind rel orig new n target t pkg lost=0
  nb=$(new_backups)
  # every path that was there: still the same, moved to a new backup folder, a link into
  # the repo (install.sh owns those), or a file install.sh appends to
  awk -F'\t' -v repo="$H/dotfiles" -v nb="$nb" '
    BEGIN { n = split(nb, B, " ") }
    FNR == NR { a[$1] = $2 "\t" $3; next }
    {
      k = $2 "\t" $3
      if (a[$1] == k) next
      if (index($1, ".dotfiles-backup/") == 1) { print "CHANGED\t" $1; next }
      if ($2 == "l" && index($3, repo "/") == 1) next
      found = 0
      for (i = 1; i <= n; i++) if (a[".dotfiles-backup/" B[i] "/" $1] == k) found = 1
      if (found) next
      if ($2 == "d" && substr(a[$1], 1, 1) == "d") next
      if (($1 == ".bashrc" || $1 == ".config/git/config" || $1 == ".config/ghostty/config" || $1 == ".ssh/config" ||
           $1 == ".tmux.conf" || $1 == ".config/tmux/tmux.conf") && $1 in a) {
        print "EDITED\t" $1; next
      }
      print "LOST\t" $1
    }' "$H.after" "$H.before" > "$H.lost"
  while IFS="$TAB" read -r kind rel; do
    case $kind in
      EDITED)
        orig=$H.pre/$rel new=$H/$rel
        n=$(wc -c < "$orig" | tr -d ' ')
        # these get a line at the top; the others at the end
        if [ "$rel" = .config/ghostty/config ] || [ "$rel" = .tmux.conf ] || [ "$rel" = .config/tmux/tmux.conf ]; then
          tail -c "$n" "$new" | cmp -s - "$orig" || { bad "$label: ~/$rel changed, not only added to"; lost=1; }
        else
          head -c "$n" "$new" | cmp -s - "$orig" || { bad "$label: ~/$rel changed, not only added to"; lost=1; }
        fi ;;
      CHANGED) bad "$label: an old backup changed: ~/$rel"; lost=1 ;;
      LOST) bad "$label: ~/$rel is gone (not in place, not in a new backup)"; lost=1 ;;
    esac
  done < "$H.lost"
  [ $lost = 0 ] && ok "$label: nothing lost"

  # every path that's new or different: a link to the right repo file, a folder a package
  # could need, a new backup, or a file install.sh writes
  awk -F'\t' 'FNR == NR { b[$1] = $2 "\t" $3; next } b[$1] != $2 "\t" $3' "$H.before" "$H.after" |
  while IFS="$TAB" read -r rel kind target; do
    case $rel in
      .dotfiles-backup) continue ;;
      .dotfiles-backup/*)
        t=${rel#.dotfiles-backup/}; t=${t%%/*}
        case " $nb " in *" $t "*) continue ;; esac ;;
      notes|notes/*) [ -n "${NOTES_ALLOWED:-}" ] && continue ;;
      dotfiles/*) echo "  FAIL: $label: the repo changed: $rel"; continue ;;
    esac
    if [ "$kind" = l ]; then
      t=${target#"$H/dotfiles/"}; pkg=${t%%/*}
      if [ "$t" != "$target" ] && [ "$t" = "$pkg/$rel" ] && [ -e "$target" ]; then continue; fi
      echo "  FAIL: $label: unexpected link ~/$rel -> $target"; continue
    fi
    grep -qxF -- "$rel" "$WORK/allowed" && continue
    echo "  FAIL: $label: touched a path no package owns: ~/$rel"
  done > "$H.extra"
  if [ -s "$H.extra" ]; then
    cat "$H.extra"; fails=$((fails + $(wc -l < "$H.extra")))
  else
    ok "$label: only package paths touched"
  fi
}

# Run install.sh with the safety snapshots around it: run_safe LABEL [VAR=value ...] -- ARGS
run_safe() {
  local label=$1; shift
  snap "$H" > "$H.before"
  rm -rf "$H.pre" && cp -a "$H" "$H.pre"
  snap_tmp > "$H.tmp0"
  inst "$@"
  snap "$H" > "$H.after"
  snap_tmp > "$H.tmp1"
  inst_ok "$label"
  check_safety "$label"
  if cmp -s "$H.tmp0" "$H.tmp1"; then ok "$label: /tmp untouched"
  else bad "$label: changed /tmp or /var/tmp"; diff "$H.tmp0" "$H.tmp1" | indent; fi
}

# The same run again changes nothing and makes no backup folder
run_again() { # run_again LABEL [VAR=value ...] -- ARGS
  local label=$1; shift
  snap "$H" > "$H.before"
  inst "$@"
  snap "$H" > "$H.after"
  inst_ok "$label, run again"
  if cmp -s "$H.before" "$H.after"; then ok "$label: second run changed nothing"
  else bad "$label: second run changed HOME"; diff "$H.before" "$H.after" | indent; fi
  local changing='^  backing up|^removing stale|^bash: adding|^git: |^  including|^  replacing|^  merging|^  copying'
  if grep -qE "$changing" "$H.out"; then
    bad "$label: second run still says it's changing things"; grep -E "$changing" "$H.out" | indent
  fi
}

# A dry run changes nothing at all
run_dry() { # run_dry LABEL [VAR=value ...] -- ARGS (include -n)
  local label=$1; shift
  snap "$H" > "$H.before"
  snap_tmp > "$H.tmp0"
  inst "$@"
  snap "$H" > "$H.after"
  snap_tmp > "$H.tmp1"
  inst_ok "$label"
  if cmp -s "$H.before" "$H.after" && cmp -s "$H.tmp0" "$H.tmp1"; then ok "$label: changed nothing"
  else bad "$label: the dry run changed files"; diff "$H.before" "$H.after" | indent; diff "$H.tmp0" "$H.tmp1" | indent; fi
}

# ---------------------------------------------------------------------------------------
# Correctness: links, git include, bashrc line

check_links() { # check_links LABEL OS PKG...
  local label=$1 os=$2 pkg rel dest want bad_n=0; shift 2
  for pkg in "$@"; do
    case $pkg in
      claude-rc)
        [ "$(readlink "$H/.local/bin/claude-rc")" = "$H/dotfiles/bin/.local/bin/claude-rc" ] ||
          { bad "$label: ~/.local/bin/claude-rc isn't linked"; bad_n=1; }
        continue ;;
      peek) continue ;;
    esac
    while IFS= read -r rel; do
      [ -n "$rel" ] || continue
      dest=$H/$rel want=$H/dotfiles/$pkg/$rel
      if [ ! -L "$dest" ] || [ "$(readlink "$dest")" != "$want" ]; then
        bad "$label: ~/$rel should link to $pkg/$rel"; bad_n=1
      fi
    done <<EOF
$(linked_files "$pkg" "$os" "$H")
EOF
  done
  [ $bad_n = 0 ] && ok "$label: every file of $* linked"
}

check_git_include() {
  local cfg=$H/.config/git/config
  if [ -f "$cfg" ] && [ ! -L "$cfg" ] && [ "$(grep -c 'path = dotfiles.gitconfig' "$cfg")" = 1 ]; then
    ok "$1: ~/.config/git/config is a real file including dotfiles.gitconfig once"
  else bad "$1: ~/.config/git/config should be a real file with one include of dotfiles.gitconfig"; fi
}
check_bashrc_line() {
  local n
  n=$(grep -c 'config/shell/shared.sh' "$H/.bashrc" 2>/dev/null)
  if [ "$2" = macos ]; then
    [ "${n:-0}" = 0 ] && ok "$1: ~/.bashrc left alone on macOS" || bad "$1: ~/.bashrc got the line on macOS"
  else
    [ "$n" = 1 ] && ok "$1: ~/.bashrc loads shared.sh once" || bad "$1: ~/.bashrc has the shared.sh line ${n:-0} times"
  fi
}

# ---------------------------------------------------------------------------------------
# Usability: shells start cleanly, helpers exist and run

# env for a shell in this home, as a user on this machine would have it
shell_env() {
  echo "HOME=$H USER=u LOGNAME=u LANG=C.UTF-8 TERM=xterm-256color PATH=$BASE_PATH${omarchy:+ OMARCHY_PATH=$H/.local/share/omarchy}"
}
# bash/zsh with no terminal say they can't do job control; that's the container, not us
NO_TTY='cannot set terminal process group|no job control in this shell|can.t set tty pgrp|can.t change option: zle|Inappropriate ioctl for device|tcsetattr: Not a tty'
in_shell() { # in_shell bash|zsh SCRIPT: interactive shell in $H; stdout to $H.sout, stderr filtered to $H.serr
  # shellcheck disable=SC2046
  (cd "$H" && env -i $(shell_env) "$1" -i -c "$2") > "$H.sout" 2> "$H.serr.raw" < /dev/null
  local s=$?
  grep -vE "$NO_TTY" "$H.serr.raw" > "$H.serr"
  return $s
}

startup_ms() { # median-ish: the best of 5 runs, in ms
  local best="" t i
  for i in 1 2 3 4 5; do : "$i"
    # shellcheck disable=SC2046
    t=$( { TIMEFORMAT=%3R; time (cd "$H" && env -i $(shell_env) "$1" -i -c true >/dev/null 2>&1 </dev/null); } 2>&1 )
    t=$(echo "$t" | awk '{ printf "%d", $1 * 1000 }')
    if [ -z "$best" ] || [ "$t" -lt "$best" ]; then best=$t; fi
  done
  echo "$best"
}

# Helper names from shared.sh: functions and aliases, minus internal _names
helper_names() {
  { grep -oE '^[[:space:]]*[A-Za-z][A-Za-z0-9_]*\(\)' "$SRC/shell/.config/shell/shared.sh" | tr -d ' ()'
    grep -oE "alias [^=' ]+=" "$SRC/shell/.config/shell/shared.sh" | sed 's/^alias //; s/=$//'
  } | LC_ALL=C sort -u
}
# defined only when a tool is installed (eza, bat, csvlens, nvm)
CONDITIONAL=" ls lsa lt bat ff eff csv nvm "
# defined only outside Omarchy, which sets up its own
NOT_ON_OMARCHY=" .. ... .... g gcm gcam compress decompress "

check_usability() { # check_usability LABEL SHELL (SHELL: bash, or zsh with ~/.zshrc linked)
  local label="$1 ($2)" sh=$2 names n want got missing="" ms out
  if ! in_shell "$sh" true; then bad "$label: $sh -i exited non-zero"; indent < "$H.serr"; fi
  if [ -s "$H.serr" ]; then bad "$label: $sh startup printed errors"; indent < "$H.serr"
  else ok "$label: $sh starts with nothing on stderr"; fi

  # every helper is defined (or, for tool-dependent ones, defined the same in both shells)
  names=$(helper_names | tr '\n' ' ')
  if [ "$sh" = bash ]; then
    in_shell bash "for n in $names; do type -t \"\$n\" >/dev/null 2>&1 && echo \"\$n\"; done"
  else
    in_shell zsh "for n in $names; do whence -w \"\$n\" >/dev/null 2>&1 && echo \"\$n\"; done"
  fi
  got=" $(tr '\n' ' ' < "$H.sout") "
  echo "$got" > "$H.helpers.$sh"
  for n in $names; do
    case $CONDITIONAL in *" $n "*) continue ;; esac
    [ -n "$omarchy" ] && case $NOT_ON_OMARCHY in *" $n "*) continue ;; esac
    case $got in *" $n "*) ;; *) missing="$missing $n" ;; esac
  done
  [ -z "$missing" ] && ok "$label: every helper defined" || bad "$label: helpers missing:$missing"

  # machine name
  in_shell "$sh" 'echo "$MACHINE_NAME"'
  want=$(uname -n); want=${want%%.*}
  [ -n "$omarchy" ] && want=oma
  [ "$(cat "$H.sout")" = "$want" ] && ok "$label: MACHINE_NAME=$want" ||
    bad "$label: MACHINE_NAME is '$(cat "$H.sout")', want $want"

  # real prompts: with commands coming through a pipe, an interactive shell still draws its
  # prompt (on stderr) and runs the before-prompt hooks
  # shellcheck disable=SC2046
  printf '%s\n' '_dotfiles_reset_modes() { echo RESET_RAN; }' true |
    (cd "$H" && env -i $(shell_env) "$sh" -i) > "$H.pout" 2> "$H.perr"
  [ "$(grep -c RESET_RAN "$H.pout")" -ge 1 ] && ok "$label: _dotfiles_reset_modes runs before the prompt" ||
    bad "$label: _dotfiles_reset_modes doesn't run before the prompt"
  if sed 's/\x1b\[[0-9;]*[A-Za-z]//g' "$H.perr" | grep -q "$want"; then
    ok "$label: prompt shows $want"
  elif [ -n "$omarchy" ] && ! grep -q omarchy "$H/.bashrc"; then
    note "$label: no prompt set up (on Omarchy its own rc does that; this home has none)"
  elif [ -n "$omarchy" ] && [ "$sh" = zsh ]; then
    note "$label: no prompt set up (shared.sh leaves it to Omarchy, which only sets up bash)"
  else
    bad "$label: prompt doesn't show the machine name"; tail -n 2 "$H.perr" | cat -v | indent
  fi

  # each before-prompt / cd hook once (a doubled hook runs twice at every prompt)
  if [ "$sh" = bash ]; then
    in_shell bash 'printf "%s\n" "${PROMPT_COMMAND[@]}" "${STARSHIP_PROMPT_COMMAND:-}"'
  else
    # direnv hooks both precmd and chpwd, so each list is checked on its own
    in_shell zsh 'print -l $precmd_functions -- $chpwd_functions | awk "/^--\$/ { n++; next } { print n \" \" \$0 }"'
  fi
  n=$(tr ';' '\n' < "$H.sout" | sed 's/^ *//; s/ *$//' | grep . | LC_ALL=C sort | uniq -d | tr '\n' ' ')
  [ -z "$n" ] && ok "$label: no hook added twice" || bad "$label: hooks added twice: $n"

  # the safe helpers, with harmless arguments
  mkdir -p "$WORK/play.$sh" && rm -rf "$WORK/play.$sh"/*
  in_shell "$sh" "
    cd '$WORK/play.$sh' || exit 1
    have sh && echo HAVE
    mkcd 'a b/c' && [ \"\${PWD##*/}\" = c ] && echo MKCD
    cd '$WORK/play.$sh'
    [ \"\$(path | head -n 1)\" = \"\${PATH%%:*}\" ] && echo PATH
    venv >/dev/null; [ \$? = 1 ] && echo VENV
    sshmux 2>/dev/null; [ \$? = 1 ] && echo SSHMUX
    extract nothing-here.zip 2>/dev/null; [ \$? = 1 ] && echo EXTRACT_MISSING
    mkdir d1 && echo hi > d1/f
    if type compress >/dev/null 2>&1; then compress d1/; else tar -czf d1.tar.gz d1; fi
    rm -r d1 && extract d1.tar.gz && [ \"\$(cat d1/f)\" = hi ] && echo EXTRACT
    if ! have zed && ! have zeditor; then zedo 2>/dev/null; [ \$? = 1 ] && echo ZEDO; else echo ZEDO; fi
    if ! have uv; then uve 2>/dev/null; [ \$? = 1 ] && echo UVE; else echo UVE; fi
    echo x | pb >/dev/null 2>&1; echo PB
    if have git; then
      git init -q r && cd r && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m x &&
        gco -q -b feature && [ \"\$(git rev-parse --abbrev-ref HEAD)\" = feature ] && echo GCO
    else echo GCO; fi
  "
  missing=
  for want in HAVE MKCD PATH VENV SSHMUX EXTRACT_MISSING EXTRACT ZEDO UVE PB GCO; do
    grep -qx "$want" "$H.sout" || missing="$missing $want"
  done
  [ -z "$missing" ] && ok "$label: helpers run" || bad "$label: helper runs failed:$missing"
  if [ -s "$H.serr" ]; then bad "$label: running helpers printed errors"; indent < "$H.serr"; fi

  # pb over SSH: OSC 52 to the terminal (needs a terminal: util-linux script makes one)
  if script -qec true /dev/null >/dev/null 2>&1; then
    # shellcheck disable=SC2046
    # a clipboard tool on the remote machine must not win: it would copy to the wrong computer
    mkdir -p "$WORK/fakeclip" && printf '#!/bin/sh\necho XCLIP_USED\n' > "$WORK/fakeclip/xclip" && chmod +x "$WORK/fakeclip/xclip"
    out=$(cd "$H" && script -qec "env -i $(shell_env) PATH=$WORK/fakeclip:$BASE_PATH SSH_TTY=/dev/pts/9 $sh -c '. ~/.config/shell/shared.sh; printf hi | pb'" /dev/null 2>&1 < /dev/null)
    case $out in
      *XCLIP_USED*) bad "$label: pb over SSH used the remote machine's clipboard tool" ;;
      *']52;c;aGk='*) ok "$label: pb over SSH copies with OSC 52" ;;
      *) bad "$label: pb over SSH sent no OSC 52"; echo "$out" | cat -v | indent ;;
    esac
  fi

  ms=$(startup_ms "$sh")
  echo "  time: $machine $label startup ${ms} ms"
}

# ---------------------------------------------------------------------------------------
# bin/ scripts: syntax, and a harmless run

check_scripts() {
  local f name interp args s bad_n=0
  for f in "$H"/dotfiles/bin/.local/bin/* "$H"/dotfiles/notes/.local/bin/*; do
    name=${f##*/}
    case $(head -n 1 "$f") in
      *python3*) interp=python3 ;;
      *bash*) interp=bash ;;
      */sh*) interp="sh" ;;
      *) bad "$name: unknown interpreter: $(head -n 1 "$f")"; continue ;;
    esac
    if ! have "$interp"; then note "$name: no $interp here, skipped"; continue; fi
    case $interp in
      python3) python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' "$f" ;;
      *) "$interp" -n "$f" ;;
    esac 2> "$H.syn" || { bad "$name: syntax error ($interp)"; indent < "$H.syn"; bad_n=1; continue; }
    case $name in
      claude-rc|devtunnel|fixmenubar|ports|send|notes) args=--help ;;
      claude-sessions) args="--limit 3" ;;
      zed-keys) args=--print ;;
      pdfview|peek|recentdl|projects|notes-sync) args= ;;   # usage message / nothing to do
      pick-dir|typview|tinymist-follow) continue ;;         # interactive, GUI, or an LSP server
      *) bad "$name: new script, add it to check_scripts in tests/install/check.sh"; continue ;;
    esac
    # shellcheck disable=SC2046,SC2086
    (cd "$H" && env -i $(shell_env) PATH="$H/.local/bin:$BASE_PATH" timeout 10 "$interp" "$f" $args) \
      > "$H.sout" 2> "$H.serr" < /dev/null
    s=$?
    if [ "$args" = --help ] && [ $s != 0 ]; then
      bad "$name --help: exit $s"; indent < "$H.serr" | head -n 5; bad_n=1
    elif [ $s -ge 124 ] || grep -qE 'syntax error|unbound variable|command not found|: not found|Traceback|bad substitution|unexpected' "$H.serr"; then
      bad "$name $args: exit $s"; indent < "$H.serr" | head -n 10; bad_n=1
    fi
  done
  [ $bad_n = 0 ] && ok "bin scripts: syntax and harmless runs"
}

# ---------------------------------------------------------------------------------------
# The macOS paths, faked with a uname that says Darwin and a launchctl that only logs

# a notes repo to clone, with one note in it (no network: a local bare repo)
notes_remote() {
  rm -rf "$1" "$1.w"
  git init -q --bare "$1" && git init -q "$1.w" && echo '= Hi' > "$1.w/hi.typ" &&
    git -C "$1.w" add . && git -C "$1.w" -c user.name=t -c user.email=t@t commit -q -m first &&
    git -C "$1.w" push -q "$1" HEAD:main 2>/dev/null && git -C "$1" symbolic-ref HEAD refs/heads/main
  rm -rf "$1.w"
}

SHIM_PATH=
make_mac_shims() {
  local d=$WORK/macshim real
  real=$(command -v uname)
  mkdir -p "$d"
  cat > "$d/uname" <<EOF
#!/bin/sh
case \$# in 0) echo Darwin ;; *) case \$1 in -s) echo Darwin ;; *) exec $real "\$@" ;; esac ;; esac
EOF
  cat > "$d/launchctl" <<EOF
#!/bin/sh
echo "\$*" >> "$WORK/launchctl.log"
EOF
  chmod +x "$d/uname" "$d/launchctl"
  echo "$d"
}

check_mac() {
  local shims label exp got plist
  shims=$(make_mac_shims)

  section "macOS paths (uname shim)"
  new_home mac-dry && fill_typical
  label="mac -n -y, non-owner"
  SHIM_PATH=$shims run_dry "$label" DOTFILES_OWNER=0 -- -n -y
  exp=$(expected_defaults "" "$omarchy" macos 1 "$(have direnv && echo 1)")
  got=$(installed_pkgs)
  same_set "$got" "$exp" && ok "$label: defaults $got" || bad "$label: defaults '$got', want '$exp'"
  grep -q 'Homebrew isn.t installed' "$H.out" && ok "$label: points at brew.sh without Homebrew" ||
    { bad "$label: no Homebrew hint"; grep -A3 Dependencies "$H.out" | indent; }

  label="mac -n -y, owner"
  SHIM_PATH=$shims run_dry "$label" DOTFILES_OWNER=1 -- -n -y
  exp=$(expected_defaults 1 "$omarchy" macos 1 "$(have direnv && echo 1)")
  got=$(installed_pkgs)
  same_set "$got" "$exp" && ok "$label: defaults $got" || bad "$label: defaults '$got', want '$exp'"

  # a real install of every macOS package, into a scratch home, with launchctl faked
  new_home mac-all && fill_typical
  printf 'window-height = 40\n' > "$H/.config/ghostty-keep" # unrelated
  mkdir -p "$H/.config/ghostty" && printf 'font-size = 15\n' > "$H/.config/ghostty/config"
  label="mac, every package"
  rm -f "$WORK/launchctl.log"
  local pk="shell bin git starship agents zsh nvim readline zed direnv ghostty karabiner aerospace claude-rc notes peek"
  local envs="DOTFILES_OWNER=1"
  if have git; then
    notes_remote "$WORK/notes-remote.git"
    envs="$envs NOTES_REPO=$WORK/notes-remote.git"
  fi
  # shellcheck disable=SC2086
  SHIM_PATH=$shims NOTES_ALLOWED=1 ALLOW_ERR='^notes: ' run_safe "$label" $envs -- $pk
  # shellcheck disable=SC2086
  check_links "$label" macos shell bin git starship agents zsh nvim readline zed direnv ghostty karabiner aerospace claude-rc notes
  check_git_include "$label"
  check_bashrc_line "$label" macos
  [ "$(head -n 1 "$H/.config/ghostty/config")" = 'config-file = dotfiles.conf' ] &&
    ok "$label: ghostty config includes dotfiles.conf first" || bad "$label: no include at the top of the ghostty config"
  cmp -s "$H/.config/karabiner/karabiner.json" "$SRC/karabiner/karabiner.json" && [ ! -L "$H/.config/karabiner/karabiner.json" ] &&
    ok "$label: karabiner.json copied" || bad "$label: karabiner.json not copied"
  grep -q 'skipped: building Peek needs git and Swift' "$H.out" && ok "$label: peek skipped without Swift" ||
    bad "$label: peek wasn't skipped cleanly"
  plist=$H/Library/LaunchAgents/dotfiles.notes-sync.plist
  if have git; then
    if [ -f "$plist" ] && grep -q "<string>$H/.local/bin/notes-sync</string>" "$plist" &&
      grep -q '<key>StartInterval</key><integer>120</integer>' "$plist"; then
      ok "$label: launchd agent written"
    else bad "$label: launchd agent missing or wrong"; fi
    if have python3; then
      python3 -c 'import plistlib, sys; d = plistlib.load(open(sys.argv[1], "rb")); assert d["Label"] == "dotfiles.notes-sync"' "$plist" 2>/dev/null &&
        ok "$label: the agent is a valid plist" || bad "$label: the agent isn't a valid plist"
    fi
    grep -q "^bootstrap gui/$(id -u) $plist\$" "$WORK/launchctl.log" 2>/dev/null &&
      ok "$label: agent loaded with launchctl bootstrap" || bad "$label: launchctl bootstrap not called"
  else
    note "$label: no git, so no notes repo and no launchd agent to check"
  fi
  # shellcheck disable=SC2086
  SHIM_PATH=$shims NOTES_ALLOWED=1 ALLOW_ERR='^notes: ' run_again "$label" $envs -- $pk
  # Ghostty with no config of its own yet: one is made with the include
  local hh=$H
  new_home mac-ghostty
  SHIM_PATH=$shims run_safe "mac, ghostty without a config" -- ghostty
  [ "$(cat "$H/.config/ghostty/config" 2>/dev/null)" = 'config-file = dotfiles.conf' ] &&
    ok "mac: ghostty config made with the include" || bad "mac: no ghostty config made"
  SHIM_PATH=$shims run_again "mac, ghostty without a config" -- ghostty
  H=$hh
  # karabiner.json that the user changed is left alone
  printf '{"changed": true}\n' > "$H/.config/karabiner/karabiner.json"
  SHIM_PATH=$shims run_safe "mac, karabiner changed" -- karabiner
  grep -q 'differs from the repo' "$H.out" && grep -q changed "$H/.config/karabiner/karabiner.json" &&
    ok "mac: a changed karabiner.json is left alone" || bad "mac: karabiner.json overwritten or no message"
}

# ---------------------------------------------------------------------------------------
# Scenarios

direnv_here=
have direnv && direnv_here=1

scenario_empty() { # OWNER (0/1)
  local o=$1 label exp args=
  [ "$o" = 1 ] && args=-y   # the other one checks that no terminal means the defaults too
  section "empty HOME, DOTFILES_OWNER=$o, ${args:-no args, no terminal}"
  new_home "empty-$o"
  label="empty, owner=$o"
  # shellcheck disable=SC2086
  run_safe "$label" DOTFILES_OWNER=$o -- $args
  exp=$(expected_defaults "$([ "$o" = 1 ] && echo 1)" "$omarchy" linux "" "$direnv_here")
  same_set "$(installed_pkgs)" "$exp" && ok "$label: installed $exp" || bad "$label: installed '$(installed_pkgs)', want '$exp'"
  # shellcheck disable=SC2086
  check_links "$label" linux $exp
  check_git_include "$label"
  check_bashrc_line "$label" linux
  check_tmux_ssh "$label"
  [ ! -d "$H/.dotfiles-backup" ] && ok "$label: no backup folder" || bad "$label: made a backup folder in an empty home"
  # shellcheck disable=SC2086
  run_again "$label" DOTFILES_OWNER=$o -- $args
  check_usability "$label" bash
}

scenario_typical() {
  local label="typical HOME, owner=0" exp
  section "$label"
  new_home typical && fill_typical
  run_dry "$label: -n -y" DOTFILES_OWNER=0 -- -n -y
  run_safe "$label" DOTFILES_OWNER=0 -- -y
  exp=$(expected_defaults "" "$omarchy" linux 1 "$direnv_here")
  same_set "$(installed_pkgs)" "$exp" && ok "$label: installed $exp" || bad "$label: installed '$(installed_pkgs)', want '$exp'"
  # shellcheck disable=SC2086
  check_links "$label" linux $exp
  check_git_include "$label"
  check_bashrc_line "$label" linux
  check_tmux_ssh "$label"
  grep -q 'email = someone@example.com' "$H/.config/git/config" && ok "$label: git identity kept" || bad "$label: git identity lost"
  if have python3; then
    python3 - "$H/.config/zed/settings.json" "$SRC"/zed/*.json <<'PY' && ok "$label: zed settings merged, own keys kept" || bad "$label: zed settings merge wrong"
import json, re, sys
def load(p):  # snippets are JSON with // comments and trailing commas, like Zed's own
    t = re.sub(r"^\s*//.*$", "", open(p).read(), flags=re.M)
    return json.loads(re.sub(r",(\s*[}\]])", r"\1", t))
s = json.load(open(sys.argv[1]))
assert s["my_own_key"] == {"kept": True}, "own key lost"
assert s["theme"] == "One Dark" or any("theme" in load(p) for p in sys.argv[2:]), "theme lost"
for p in sys.argv[2:]:
    for k in load(p):
        assert k in s, k
PY
  else
    grep -q '"my_own_key": { "kept": true }' "$H/.config/zed/settings.json" &&
      grep -q 'skipped: merging Zed settings needs python3' "$H.out" &&
      ok "$label: zed settings left alone without python3" || bad "$label: zed settings touched without python3"
  fi
  run_again "$label" DOTFILES_OWNER=0 -- -y
  check_usability "$label" bash
}

scenario_older() {
  local label="older install, owner=1" exp
  section "$label"
  new_home older && fill_older
  run_dry "$label: -n -y" DOTFILES_OWNER=1 -- -n -y
  run_safe "$label" DOTFILES_OWNER=1 -- -y
  exp=$(expected_defaults 1 "$omarchy" linux 1 "$direnv_here")
  same_set "$(installed_pkgs)" "$exp" && ok "$label: installed $exp" || bad "$label: installed '$(installed_pkgs)', want '$exp'"
  # shellcheck disable=SC2086
  check_links "$label" linux $exp
  check_git_include "$label"
  check_bashrc_line "$label" linux
  [ ! -e "$H/.config/oldpkg/old.conf" ] && [ ! -L "$H/.config/oldpkg/old.conf" ] &&
    [ ! -L "$H/.local/bin/oldtool" ] && ok "$label: stale links into the repo removed" || bad "$label: stale links left"
  [ -L "$H/.config/oldpkg/elsewhere" ] && [ -L "$H/.config/oldpkg/lookalike" ] && [ -f "$H/.config/oldpkg/real.conf" ] &&
    [ -L "$H/.oldrc" ] && ok "$label: other links and files next to them kept" || bad "$label: removed something that wasn't a stale repo link"
  check_tmux_ssh "$label"
  if case " $(installed_pkgs) " in *" tmux "*) true ;; *) false ;; esac; then
    [ -L "$H/.tmux.conf" ] && ok "$label: a linked ~/.tmux.conf stays a link" || bad "$label: ~/.tmux.conf link replaced by a file"
  fi
  if have python3; then
    grep -q '"my_own_key": 1' "$H/.config/zed/settings.json" && ok "$label: zed settings restored from the old backup" ||
      bad "$label: zed settings not restored from the old backup"
  fi
  run_again "$label" DOTFILES_OWNER=1 -- -y
}

scenario_all() {
  local label="every package, typical HOME, owner=1" pk=$ALL_LINUX envs=DOTFILES_OWNER=1 linked="" p
  section "$label"
  new_home all && fill_typical
  if have git; then
    notes_remote "$WORK/notes-remote-l.git"
    envs="$envs NOTES_REPO=$WORK/notes-remote-l.git"
  fi
  # shellcheck disable=SC2086
  ALLOW_ERR='^notes: ' run_dry "$label: -n" $envs -- -n $pk
  # shellcheck disable=SC2086
  NOTES_ALLOWED=1 ALLOW_ERR='^notes: ' run_safe "$label" $envs -- $pk
  for p in $pk; do case " $MAC_ONLY " in *" $p "*) ;; *) linked="$linked $p" ;; esac; done
  # shellcheck disable=SC2086
  check_links "$label" linux $linked
  for p in $MAC_ONLY; do
    grep -A1 -x "$p" "$H.out" | grep -q 'skipped: macOS only' || bad "$label: $p not skipped as macOS only"
  done
  if have git; then
    [ -d "$H/notes/.git" ] && ok "$label: notes repo cloned" || bad "$label: notes repo not cloned"
    grep -q 'no systemd user session' "$H.out" && ok "$label: notes says there's no systemd user session" ||
      bad "$label: notes timer message missing"
  fi
  check_units
  check_tmux_ssh "$label"
  # shellcheck disable=SC2086
  NOTES_ALLOWED=1 ALLOW_ERR='^notes: ' run_again "$label" $envs -- $pk
  have zsh && check_usability "$label" zsh
  check_usability "$label" bash
  if have zsh; then
    # the helpers that depend on a tool: the same ones in both shells
    [ "$(cat "$H.helpers.bash")" = "$(cat "$H.helpers.zsh")" ] && ok "$label: bash and zsh have the same helpers" ||
      bad "$label: bash and zsh differ: bash:$(cat "$H.helpers.bash") zsh:$(cat "$H.helpers.zsh")"
  fi
  section "bin scripts"
  check_scripts
}

# tmux: the user's config loads dotfiles.conf first, and it all loads without errors.
# ssh: the block is in ~/.ssh/config once, applies to any host, and the user's own Host wins.
check_tmux_ssh() {
  local label=$1 cfg out s mouse v sock=t$$ first
  first="if-shell 'test -f ~/.config/tmux/dotfiles.conf' 'source-file ~/.config/tmux/dotfiles.conf'"
  case " $(installed_pkgs) " in *" tmux "*)
    cfg=$H/.tmux.conf
    [ -e "$cfg" ] || cfg=$H/.config/tmux/tmux.conf
    [ "$(head -n 1 "$cfg")" = "$first" ] && [ "$(grep -c 'tmux/dotfiles.conf' "$cfg")" = 1 ] &&
      ok "$label: ~/${cfg#"$H"/} loads dotfiles.conf first, once" || bad "$label: ~/${cfg#"$H"/} doesn't load dotfiles.conf once at the top"
    if have tmux; then
      # a private server and socket folder: never the default tmux server
      mkdir -p "$WORK/tmux"
      (cd "$H" && env -i HOME="$H" PATH="$BASE_PATH" TERM=xterm TMUX_TMPDIR="$WORK/tmux" \
        tmux -L "$sock" -f /dev/null new -d 'sleep 60')
      out=$(cd "$H" && env -i HOME="$H" PATH="$BASE_PATH" TERM=xterm TMUX_TMPDIR="$WORK/tmux" tmux -L "$sock" source-file "$cfg" 2>&1)
      s=$?
      mouse=$(env -i TMUX_TMPDIR="$WORK/tmux" PATH="$BASE_PATH" tmux -L "$sock" show -gv mouse 2>/dev/null)
      env -i TMUX_TMPDIR="$WORK/tmux" PATH="$BASE_PATH" tmux -L "$sock" kill-server 2>/dev/null
      [ $s = 0 ] && [ -z "$out" ] && ok "$label: tmux $(tmux -V | cut -d' ' -f2) loads the config cleanly" ||
        { bad "$label: tmux config errors ($(tmux -V))"; echo "$out" | indent; }
      [ "$mouse" = on ] && ok "$label: dotfiles.conf applied" || bad "$label: dotfiles.conf not applied (mouse=$mouse)"
      # and tmux finds it by itself when it starts (no -f): old tmux only reads ~/.tmux.conf
      (cd "$H" && env -i HOME="$H" PATH="$BASE_PATH" TERM=xterm TMUX_TMPDIR="$WORK/tmux" \
        tmux -L "$sock" new -d 'sleep 60' 2>/dev/null)
      mouse=$(env -i TMUX_TMPDIR="$WORK/tmux" PATH="$BASE_PATH" tmux -L "$sock" show -gv mouse 2>/dev/null)
      env -i TMUX_TMPDIR="$WORK/tmux" PATH="$BASE_PATH" tmux -L "$sock" kill-server 2>/dev/null
      if [ "$mouse" = on ]; then ok "$label: tmux loads it at startup"
      elif [ "$cfg" = "$H/.config/tmux/tmux.conf" ] && tmux -V | awk '{ split($2, v, "."); exit !(v[1] + 0 < 3 || (v[1] == 3 && v[2] + 0 < 1)) }'; then
        note "$label: $(tmux -V) only reads ~/.tmux.conf, not this home's ~/.config/tmux/tmux.conf (nor the user's own settings in it)"
      else bad "$label: tmux doesn't load it at startup"; fi
    fi ;;
  esac
  case " $(installed_pkgs) " in *" ssh "*)
    cfg=$H/.ssh/config
    [ "$(grep -c '^# >>> dotfiles (ssh/ssh.conf)' "$cfg")" = 1 ] && [ "$(tail -n 1 "$cfg")" = '# <<< dotfiles' ] &&
      ok "$label: ssh block at the end of ~/.ssh/config, once" || bad "$label: ssh block missing, repeated or not last"
    case $(ls -l "$cfg") in -rw-------*|-rw-r--r--*) ok "$label: ~/.ssh/config permissions fine for ssh" ;;
      *) bad "$label: ~/.ssh/config is $(ls -l "$cfg" | cut -c1-10)" ;; esac
    if have ssh; then
      v=$(ssh -F "$cfg" -G anyhost.invalid 2>"$H.sserr" </dev/null | awk '$1 == "serveraliveinterval" { print $2 }')
      [ "$v" = 15 ] && ! grep -qi 'bad\|error' "$H.sserr" && ok "$label: ssh uses the keepalive for any host" ||
        { bad "$label: ssh keepalive not in effect ($v)"; indent < "$H.sserr"; }
      if grep -q '^Host box' "$cfg"; then
        v=$(ssh -F "$cfg" -G box 2>/dev/null </dev/null | awk '$1 == "serveraliveinterval" { print $2 }')
        [ "$v" = 60 ] && ok "$label: the user's own Host setting still wins" || bad "$label: dotfiles overrode the user's Host setting ($v)"
      fi
    fi ;;
  esac
}

# systemd units: the right files linked, sane contents; started only on a real machine
check_units() {
  local u=$H/.config/systemd/user
  if grep -q '^ExecStart=%h/.local/bin/notes-sync -q$' "$u/notes-sync.service" 2>/dev/null &&
    grep -q '^Type=oneshot$' "$u/notes-sync.service" &&
    grep -q '^OnUnitActiveSec=2min$' "$u/notes-sync.timer" &&
    grep -q '^WantedBy=timers.target$' "$u/notes-sync.timer"; then
    ok "notes-sync.service and .timer linked and complete"
  else bad "notes-sync systemd units missing or incomplete"; fi
  if have systemd-analyze; then
    if (cd "$H" && env -i HOME="$H" PATH="$H/.local/bin:$BASE_PATH" systemd-analyze verify --user \
      "$u/notes-sync.service" "$u/notes-sync.timer") > "$H.sa" 2>&1; then
      ok "systemd-analyze verify passes"
    else note "systemd-analyze verify (no user manager in the container):"; indent < "$H.sa" | head -n 5; fi
  fi
}

# An existing dotfiles block in ~/.ssh/config: an outdated one is replaced (with a backup),
# one that has lost a marker line is left exactly as it is
scenario_ssh_block() {
  local label b='# >>> dotfiles (ssh/ssh.conf): defaults for every host, keep this last' e='# <<< dotfiles'
  have ssh || return 0
  section "ssh block in ~/.ssh/config"
  new_home ssh-old && mkdir -m 700 "$H/.ssh"
  printf 'Host box\n  ServerAliveInterval 60\n\n%s\nMatch all\n  ServerAliveInterval 99\n%s\n\nHost later\n  User someone\n' "$b" "$e" > "$H/.ssh/config"
  chmod 600 "$H/.ssh/config"
  label="outdated ssh block"
  run_safe "$label" -- ssh
  grep -q 'ServerAliveInterval 99' "$H"/.dotfiles-backup/*/.ssh/config 2>/dev/null && ok "$label: backed up" || bad "$label: no backup"
  [ "$(grep -c '^# >>> dotfiles' "$H/.ssh/config")" = 1 ] && ! grep -q 'ServerAliveInterval 99' "$H/.ssh/config" &&
    grep -q '^Host later$' "$H/.ssh/config" && grep -q '^  User someone$' "$H/.ssh/config" &&
    ok "$label: replaced, the user's Host after it kept" || { bad "$label: not replaced cleanly"; indent < "$H/.ssh/config"; }
  [ "$(ssh -F "$H/.ssh/config" -G x.invalid 2>/dev/null </dev/null | awk '$1 == "serveraliveinterval" { print $2 }')" = 15 ] &&
    ok "$label: new value in effect" || bad "$label: new value not in effect"
  run_again "$label" -- ssh

  new_home ssh-broken && mkdir -m 700 "$H/.ssh"
  printf '%s\nMatch all\n  ServerAliveInterval 99\n\nHost later\n  User someone\n' "$b" > "$H/.ssh/config"
  chmod 600 "$H/.ssh/config"
  cp -p "$H/.ssh/config" "$WORK/ssh-broken.orig"
  label="ssh block missing its end marker"
  run_safe "$label" -- ssh
  cmp -s "$H/.ssh/config" "$WORK/ssh-broken.orig" && grep -q 'left ~/.ssh/config alone' "$H.out" &&
    ok "$label: left exactly as it was" || { bad "$label: changed"; indent < "$H/.ssh/config"; }
}

check_defaults_matrix() {
  local o m z exp got label
  section "default packages"
  for o in 0 1; do for m in "" 1; do for z in "" 1; do
    new_home "defaults-$o-$m-$z"
    [ -n "$z" ] && mkdir -p "$H/.config/zed"
    label="defaults owner=$o omarchy=${m:-0} zed=${z:-0}"
    if [ -n "$m" ]; then inst DOTFILES_OWNER=$o OMARCHY_PATH=/opt/omarchy -- -n -y
    else inst DOTFILES_OWNER=$o -- -n -y; fi
    inst_ok "$label"
    exp=$(expected_defaults "$([ $o = 1 ] && echo 1)" "${m:-$omarchy}" linux "$z" "$direnv_here")
    got=$(installed_pkgs)
    same_set "$got" "$exp" && ok "$label: $got" || bad "$label: '$got', want '$exp'"
  done; done; done
  # owner by the marker file, no DOTFILES_OWNER
  new_home defaults-marker && mkdir -p "$H/.config/dotfiles" && : > "$H/.config/dotfiles/owner"
  inst -- -n -y
  case " $(installed_pkgs) " in *" agents "*) ok "owner marker file: agents ticked" ;; *) bad "owner marker file ignored" ;; esac
  new_home defaults-none
  inst -- -n -y
  case " $(installed_pkgs) " in *" agents "*) bad "agents installed for a non-owner" ;; *) ok "no marker, no gh: not the owner" ;; esac
  # packages that can't work here are skipped when named, not failed
  inst -- -n peek ghostty
  [ $rc = 0 ] && [ "$(grep -c 'skipped: macOS only' "$H.out")" = 2 ] && ok "macOS packages named on Linux: skipped" ||
    bad "macOS packages named on Linux: not skipped cleanly"
  inst -- -n nosuchpkg
  [ $rc != 0 ] && grep -q 'no such package' "$H.err" && ok "unknown package: error" || bad "unknown package not rejected"
}

check_check() {
  local label="--check" want osr
  section "--check"
  new_home check
  inst -- --check
  inst_ok "$label"
  case $machine in
    arch|omarchy) want='sudo pacman -S --needed' ;;
    ubuntu|debian) want='sudo apt install' ;;
    fedora) want='sudo dnf install' ;;
    alpine) want='unknown package manager' ;;
    locked) want="no admin rights here, so apt isn't an option" ;;
    rocky8) want="no admin rights here, so dnf isn't an option" ;;
    *) want= ;;
  esac
  if [ -n "$want" ]; then
    grep -qF "$want" "$H.out" && ok "$label: '$want'" || { bad "$label: no '$want'"; indent < "$H.out"; }
  fi
  if [ -n "$admin" ] && [ "$machine" = alpine ]; then
    grep -q 'sudo' "$H.out" && bad "$label: suggests sudo with no package manager it knows" || ok "$label: no sudo for an unknown package manager"
  elif [ -n "$admin" ]; then
    grep -q 'sudo' "$H.out" && ok "$label: suggests sudo (admin group)" || bad "$label: no sudo though in an admin group"
  else
    grep -q 'sudo' "$H.out" && bad "$label: suggests sudo without an admin group" || ok "$label: no sudo without admin rights"
    grep -q 'user install: curl https://mise.run' "$H.out" && ok "$label: suggests mise" || bad "$label: no mise suggestion"
  fi
  # other distributions, faked through os-release
  osr=$WORK/os-release
  for want in "arch:pacman -S --needed" "ubuntu:apt install" "fedora:dnf install" "opensuse-tumbleweed:zypper install" "debian:apt install"; do
    printf 'ID=%s\nPRETTY_NAME="Fake %s"\n' "${want%%:*}" "${want%%:*}" > "$osr"
    [ "${want%%:*}" = opensuse-tumbleweed ] && echo 'ID_LIKE="suse opensuse"' >> "$osr"
    inst DOTFILES_OS_RELEASE="$osr" -- --check
    if [ -n "$admin" ]; then
      grep -qF "${want#*:}" "$H.out" && ok "$label as ${want%%:*}" || { bad "$label as ${want%%:*}: no '${want#*:}'"; indent < "$H.out"; }
    else
      grep -q "isn't an option" "$H.out" && ok "$label as ${want%%:*}, no admin" || bad "$label as ${want%%:*}, no admin: wrong advice"
    fi
  done
}

# ---------------------------------------------------------------------------------------

start=$(date +%s)
echo "== $machine: $(. /etc/os-release 2>/dev/null; echo "${PRETTY_NAME:-?}"), sh -> $(readlink -f /bin/sh 2>/dev/null || echo /bin/sh), user $(id -un) [$(id -nG)]"
case $machine in
  bash32)
    echo "   bash $BASH_VERSION"
    scenario_empty 0
    new_home all-b32 && inst DOTFILES_OWNER=1 -- shell bin
    inst_ok "bash32 install"
    section "bin scripts (bash $BASH_VERSION)"
    check_scripts
    ;;
  *)
    scenario_empty 0
    scenario_empty 1
    scenario_typical
    scenario_older
    scenario_all
    scenario_ssh_block
    check_defaults_matrix
    check_check
    check_mac
    ;;
esac
echo "RESULT $machine: $passes passed, $fails failed ($(( $(date +%s) - start ))s)"
[ $fails = 0 ]
