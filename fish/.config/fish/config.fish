# Per-OS bits live in conf.d/ (homebrew, cachyos, rustup), each one a no-op
# when its tool is absent. Loaded before this file.

set -gx EDITOR nvim
set -gx VISUAL nvim
# lazygit looks in ~/Library/Application Support on macOS, point it at the stowed file
set -gx LG_CONFIG_FILE ~/.config/lazygit/config.yml

# pnpm
if test (uname) = Darwin
    set -gx PNPM_HOME "$HOME/Library/pnpm"
else
    set -gx PNPM_HOME "$HOME/.local/share/pnpm"
end
# pnpm >= 11 puts global bins in $PNPM_HOME/bin; $PNPM_HOME keeps the v10 shims
fish_add_path -g $PNPM_HOME/bin $PNPM_HOME ~/.local/bin

# ZVM
set -gx ZVM_INSTALL "$HOME/.zvm/self"
fish_add_path -g -a ~/.zvm/bin $ZVM_INSTALL

if status is-interactive
    alias v="nvim"
    # remote hosts rarely know the ghostty terminfo
    alias ssh="env TERM=xterm-256color ssh"

    type -q starship; and starship init fish | source
    type -q zoxide; and zoxide init fish | source
    # Ctrl+R = historique, Ctrl+T = fichiers, Alt+C = cd
    type -q fzf; and fzf --fish | source
    # env par projet (.envrc)
    type -q direnv; and direnv hook fish | source
end
source /Users/theo.souchon/.safe-chain/scripts/init-fish.fish # Safe-chain Fish initialization script
