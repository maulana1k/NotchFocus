#!/bin/sh
# Builds a release, installs it in ~/Applications, starts it and turns on launch at login.
set -eu
cd "$(dirname "$0")/.."

build=$(mktemp -d)
xcodegen generate --quiet
xcodebuild build -quiet -project NotchFocus.xcodeproj -scheme NotchFocus -configuration Release \
    -destination 'platform=macOS' -derivedDataPath "$build"

pkill -x NotchFocus || true
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/NotchFocus.app"  # ditto merges, so an old file would stay
ditto "$build/Build/Products/Release/NotchFocus.app" "$HOME/Applications/NotchFocus.app"
open "$HOME/Applications/NotchFocus.app" --args --launch-at-login
echo "Installed in ~/Applications/NotchFocus.app"
