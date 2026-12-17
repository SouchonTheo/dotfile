# ~/.zshrc
# Same file on macOS and CachyOS: each block checks that the tool exists first.

typeset -U path PATH 
# ----- Homebrew (macOS) -----
if [ -x /opt/homebrew/bin/brew ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

# ----- OrbStack / cargo -----
[ -f ~/.orbstack/shell/init.zsh ] && source ~/.orbstack/shell/init.zsh
[ -f ~/.cargo/env ] && source ~/.cargo/env

# ----- Env -----
export EDITOR=nvim
export VISUAL=nvim
# lazygit looks in ~/Library/Application Support on macOS, point it at the stowed file
export LG_CONFIG_FILE="$HOME/.config/lazygit/config.yml"

# pnpm
if [ "$(uname)" = "Darwin" ]; then
  export PNPM_HOME="$HOME/Library/pnpm"
else
  export PNPM_HOME="$HOME/.local/share/pnpm"
fi
export PATH="$PNPM_HOME/bin:$PNPM_HOME:$HOME/.local/bin:$PATH"

# ZVM
export ZVM_INSTALL="$HOME/.zvm/self"
export PATH="$PATH:$HOME/.zvm/bin:$ZVM_INSTALL"

# ----- History -----
HISTFILE=~/.zsh_history
HISTSIZE=50000
SAVEHIST=50000
setopt SHARE_HISTORY         # shared between terminals
setopt HIST_IGNORE_ALL_DUPS  # no duplicates
setopt HIST_IGNORE_SPACE     # commands starting with a space are not saved

# ----- Keys -----
bindkey -e   # emacs keys: Ctrl+A, Ctrl+E, Ctrl+W...

# Up/Down search the history with what is already typed
autoload -U up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search

# ----- Completion -----
if [ -n "$HOMEBREW_PREFIX" ]; then
  fpath=("$HOMEBREW_PREFIX/share/zsh-completions" $fpath)
fi
autoload -Uz compinit
compinit
zstyle ':completion:*' menu select                         # navigate with arrows
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'  # case-insensitive

# ----- Aliases -----
alias v="nvim"
alias src="exec zsh"
alias mod="nvim ~/.zshrc"     # edit the zsh config
if [ "$(uname)" = "Darwin" ]; then
  alias ll="ls -lahG"              # -G = colors on macOS
else
  alias ll="ls -lh --color=auto"
fi
# remote hosts rarely know the ghostty terminfo
alias ssh="TERM=xterm-256color ssh"

# ----- Functions -----
startclaude() {
  if [ ! -d .devcontainer ]; then
    devc . || return
  fi
  sudo "$HOME/Code/ai-security/sandboxed-claude-code/firewall/iptables-apply-sandbox.sh" || return
  devc up || return
  devc shell
}

# ----- Tools -----
command -v starship >/dev/null && eval "$(starship init zsh)"
command -v zoxide   >/dev/null && eval "$(zoxide init zsh)"
command -v fzf      >/dev/null && source <(fzf --zsh)       # Ctrl+R history, Ctrl+T files, Alt+C cd
command -v atuin >/dev/null && eval "$(atuin init zsh)"
command -v direnv   >/dev/null && eval "$(direnv hook zsh)" # per-project .envrc
command -v just     >/dev/null && source <(JUST_COMPLETE=zsh just)

# Safe-chain
[ -f ~/.safe-chain/scripts/init-posix.sh ] && source ~/.safe-chain/scripts/init-posix.sh

# ----- Plugins (fish-like suggestions and colors) -----
# macOS:   brew install zsh-autosuggestions zsh-syntax-highlighting zsh-completions
# CachyOS: sudo pacman -S zsh-autosuggestions zsh-syntax-highlighting zsh-completions
if [ -n "$HOMEBREW_PREFIX" ]; then
  ZSH_PLUGINS="$HOMEBREW_PREFIX/share"
else
  ZSH_PLUGINS="/usr/share/zsh/plugins"
fi
[ -f "$ZSH_PLUGINS/zsh-autosuggestions/zsh-autosuggestions.zsh" ] && source "$ZSH_PLUGINS/zsh-autosuggestions/zsh-autosuggestions.zsh"
# must stay last
[ -f "$ZSH_PLUGINS/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ] && source "$ZSH_PLUGINS/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"

# ----- Greeting -----
# fastfetch in the first shell of the day, not in every pane.
# Skipped for `zsh -c …`, which is how the Rex lazygit float starts.
if [[ -z $ZSH_EXECUTION_STRING ]] && command -v fastfetch >/dev/null; then
  greeted="${XDG_RUNTIME_DIR:-${TMPDIR:-$HOME/.cache}}/greeted-$(date +%F)"
  if [[ ! -e $greeted ]]; then
    : >| "$greeted"
    fastfetch
  fi
  unset greeted
fi
