# macOS: Homebrew is not on fish's default PATH (no-op elsewhere)
for brew in /opt/homebrew/bin/brew /usr/local/bin/brew
    if test -x $brew
        $brew shellenv fish | source
        break
    end
end
