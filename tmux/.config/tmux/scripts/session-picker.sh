#!/bin/sh
# Session picker, opened in a popup by prefix + o (see tmux.conf).
#
# Lists the open sessions (blue), then the zoxide directories:
#   - a session        -> switch to it
#   - a directory      -> switch to its session, created there if needed
#                         (named after the directory)
#   - typed text only  -> new session with that name, in $HOME
# ctrl-x kills the highlighted session.
#
# Each line is "<type>\t<value>", fzf only shows the value.

# Sessions by most recent use (except the current one and the popup scratch
# session), then zoxide dirs
list() {
    tmux list-sessions -F '#{session_last_attached} #{session_name}' |
        sort -rn | cut -d' ' -f2- |
        grep -vxF -e "$PICKER_CURRENT" -e popup |
        awk '{ printf "s\t\033[34m%s\033[0m\n", $0 }'
    zoxide query -l 2>/dev/null |
        awk -v home="$HOME" '{ sub("^" home, "~"); printf "d\t%s\n", $0 }'
}

if [ "$1" = --list ]; then
    list
    exit
fi

command -v fzf >/dev/null || {
    echo "fzf is not installed (brew install fzf / pacman -S fzf)"
    exit 1   # non-zero: the popup stays open so the message can be read
}

PICKER_CURRENT=$(tmux display -p '#{session_name}')
export PICKER_CURRENT

out=$(list | fzf \
    --ansi --reverse --no-sort --print-query \
    --delimiter '\t' --with-nth 2 \
    --prompt 'session> ' \
    --header 'enter: open   ctrl-x: kill session   esc: cancel' \
    --bind "ctrl-x:execute-silent([ {1} = s ] && tmux kill-session -t ={2})+reload(sh '$0' --list)")
[ $? -eq 130 ] && exit 0   # esc / ctrl-c

query=$(printf '%s\n' "$out" | sed -n 1p)
type=$(printf '%s\n' "$out" | sed -n 2p | cut -f1)
value=$(printf '%s\n' "$out" | sed -n 2p | cut -f2-)

case "$type" in
    s)
        name=$value
        ;;
    d)
        dir=$(printf '%s' "$value" | sed "s|^~|$HOME|")
        # tmux turns "." and ":" into "_" in session names, do it ourselves
        name=$(basename "$dir" | tr '.:' '__')
        tmux has-session -t "=$name" 2>/dev/null ||
            tmux new-session -d -s "$name" -c "$dir"
        ;;
    *)
        [ -n "$query" ] || exit 0
        name=$(printf '%s' "$query" | tr '.:' '__')
        tmux has-session -t "=$name" 2>/dev/null ||
            tmux new-session -d -s "$name" -c "$HOME"
        ;;
esac

tmux switch-client -t "=$name"
