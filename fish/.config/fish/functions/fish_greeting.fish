# Replaces fish's "Welcome to fish..." banner. On CachyOS the preset in
# conf.d/cachyos.fish defines its own fish_greeting first, which wins over
# this autoloaded one.
function fish_greeting
    type -q fastfetch; and fastfetch
end
