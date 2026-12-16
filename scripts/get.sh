#!/bin/sh
# Installs the latest released NotchFocus. No clone and no Xcode:
#   curl -fsSL https://raw.githubusercontent.com/maulana1k/NotchFocus/main/scripts/get.sh | sh
set -eu

# The body is a function, so a download cut off half way runs nothing.
main() {
    url="${NOTCHFOCUS_URL:-https://github.com/maulana1k/NotchFocus/releases/latest/download/NotchFocus.zip}"
    app="$HOME/Applications/NotchFocus.app"

    if [ "$(sw_vers -productVersion | cut -d. -f1)" -lt 26 ]; then
        echo "NotchFocus needs macOS 26 or later." >&2
        exit 1
    fi

    work=$(mktemp -d)
    trap 'rm -rf "$work"' EXIT
    curl -fsSL "$url" -o "$work/NotchFocus.zip"
    ditto -x -k "$work/NotchFocus.zip" "$work"
    codesign --verify --deep --strict "$work/NotchFocus.app"

    pkill -x NotchFocus || true
    mkdir -p "$HOME/Applications"
    rm -rf "$app"
    mv "$work/NotchFocus.app" "$app"
    open "$app" --args --launch-at-login
    echo "Installed $app"
}

main
