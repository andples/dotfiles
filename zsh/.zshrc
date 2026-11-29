typeset -U path # don't add duplicate PATH entries in nested shells
export PATH="$HOME/.local/bin:$PATH"

# --- History ---
HISTFILE=~/.zsh_history
HISTSIZE=50000
SAVEHIST=50000
setopt SHARE_HISTORY HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE

# --- Tab completion ---
# Completes commands' own arguments: git branches, brew packages, `just` recipes from the
# justfile here, ... Homebrew's completions are on zsh's path already (it's
# /opt/homebrew/share/zsh/site-functions); the others are added if they exist.
for _d in /usr/local/share/zsh/site-functions /usr/share/zsh/site-functions; do
  [[ -d $_d && ${fpath[(Ie)$_d]} -eq 0 ]] && fpath=("$_d" $fpath)
done
unset _d
autoload -Uz compinit
# The full check (new completion files, insecure folders) takes ~20ms, so it runs once a day;
# other shells reuse the cached ~/.zcompdump
_dump=(~/.zcompdump(N.mh-24))
if (( $#_dump )); then compinit -C; else compinit; fi
unset _dump
# just: Tab offers the justfile's recipes (with their # comments); its options only after `-`
_just_recipes() {
  if [[ $PREFIX == -* ]]; then _just "$@"; return; fi
  local -a recipes
  local line
  for line in ${(f)"$(just --list --list-heading '' --list-prefix '' 2>/dev/null)"}; do
    if [[ $line == *' # '* ]]; then recipes+=("${line%% *}:${line#* \# }"); else recipes+=("${line%% *}"); fi
  done
  if (( $#recipes )); then _describe -t recipes 'recipe' recipes; else _message 'no justfile here or in a parent folder'; fi
}
(( $+commands[just] )) && compdef _just_recipes just

# Vim keys on the command line (zsh-vi-mode): you type in insert mode, Esc for normal mode
# (b/w/e, dw, ciw, cs"' to change quotes, v for visual, vv opens the line in $EDITOR).
# Cursor is a bar in insert mode and a block in normal mode.
# Loaded before the bindings below so it doesn't wipe them ('sourcing' sets up its keys
# right away instead of on the first prompt).
ZVM_INIT_MODE=sourcing
ZVM_LINE_INIT_MODE=i # every new prompt starts in insert mode, even after Enter in normal mode
ZVM_KEYTIMEOUT=0.15   # wait for a 2nd key (cs, ds, ...) 0.15s, not 0.4s: the 0.4s felt laggy
for f in /opt/homebrew/opt/zsh-vi-mode/share/zsh-vi-mode/zsh-vi-mode.plugin.zsh \
         /usr/local/opt/zsh-vi-mode/share/zsh-vi-mode/zsh-vi-mode.plugin.zsh \
         /usr/share/zsh/plugins/zsh-vi-mode/zsh-vi-mode.plugin.zsh \
         /usr/share/zsh-vi-mode/zsh-vi-mode.plugin.zsh; do
  [ -f "$f" ] && source "$f" && break
done
# Keep the usual editing keys in insert mode, so most edits never need normal mode:
# Option-Backspace / Option-d delete a word, Option-b / Option-f jump a word.
bindkey -M viins '^[^?' backward-kill-word '^[d' kill-word '^[b' backward-word '^[f' forward-word
zstyle ':completion:*' menu select                 # Tab again to pick from the list with arrows
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}' # lower case matches upper case
zstyle ':completion:*:messages' format '%F{yellow}%d%f'   # e.g. "no justfile here"

# Up/Down search history for commands starting with what you've typed
autoload -U up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[OA' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[OB' down-line-or-beginning-search

# Double-space types " && " (make<space><space>./run -> make && ./run).
# Ctrl-V then space for a literal second space.
space-or-and() {
  if [[ $LBUFFER == *[^\ ]\  && $LBUFFER != *'&& ' ]]; then
    LBUFFER="${LBUFFER% } && "
  else
    zle self-insert
  fi
}
zle -N space-or-and
bindkey ' ' space-or-and

unsetopt BEEP # stop beep

# Rebindings
alias c='clear'
alias n='nvim'
t() { tree -L "${1:-2}"; }

# Aliases, functions and tool setup shared with bash. It loads this machine's
# private ~/.config/shell/local.sh and secrets.sh last, so they can override anything.
[ -f ~/.config/shell/shared.sh ] && source ~/.config/shell/shared.sh

# zsh-autosuggestions: shows a dim inline suggestion as you type,
# based on history / what completion would fill in. Accept with -> or End.
# (keep this last)
# Its widgets are wrapped once here instead of before every prompt (~9ms each time with
# zsh-vi-mode's 460-odd widgets); fine as long as nothing defines widgets after this.
ZSH_AUTOSUGGEST_MANUAL_REBIND=1
for f in /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
         /usr/local/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
         /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
         /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh; do
  [ -f "$f" ] && source "$f" && break
done

md() {
  local width=80
  local cols=$(tput cols)
  local pad=$(( (cols - width) / 2 ))
  (( pad < 0 )) && pad=0
  glow -w "$width" "$@" | sed "s/^/$(printf '%*s' "$pad" '')/" | less -R
}
