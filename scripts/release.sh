#!/bin/sh
# Builds dist/NotchFocus.zip, the file to attach to a GitHub release. It never contains the
# mascot artwork, even if you keep a copy in your working folder.
set -eu
cd "$(dirname "$0")/.."

work=$(mktemp -d)
rsync -a --exclude clawd.svg --exclude NotchFocus.xcodeproj --exclude dist ./ "$work/source/"
(
    cd "$work/source"
    xcodegen generate --quiet
    # "generic" builds for both Apple silicon and Intel.
    xcodebuild build -quiet -project NotchFocus.xcodeproj -scheme NotchFocus -configuration Release \
        -destination 'generic/platform=macOS' -derivedDataPath "$work/build"
)

mkdir -p dist
ditto -c -k --keepParent "$work/build/Build/Products/Release/NotchFocus.app" dist/NotchFocus.zip
echo "Built dist/NotchFocus.zip"
