#!/bin/sh
set -eu
cd "$(dirname "$0")"
app="$PWD/GlucoPulse.app"
codesign --verify --deep --strict "$app"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
mkdir -p ../work ../outputs
stage=$(mktemp -d "$PWD/../work/dmg.XXXXXX")
swift -module-cache-path "$PWD/cache" dmg-background.swift "$stage"
dmgbuild -s dmg-layout.py -Dapp="$app" -Dicon="$PWD/Pulse.icns" -Dbackground="$stage/install.png" \
    "GlucoPulse Link $version" "$stage/GlucoPulse-macOS.dmg"
if [ -n "${MAC_SIGN_IDENTITY:-}" ]; then
    codesign --sign "$MAC_SIGN_IDENTITY" --timestamp "$stage/GlucoPulse-macOS.dmg"
fi
hdiutil verify "$stage/GlucoPulse-macOS.dmg"
# Check the actual bundle after Finder metadata has been applied.
mkdir "$stage/volume"
hdiutil attach -nobrowse -readonly -mountpoint "$stage/volume" "$stage/GlucoPulse-macOS.dmg"
trap 'hdiutil detach "$stage/volume"' EXIT
test "$(readlink "$stage/volume/Applications")" = /Applications
codesign --verify --deep --strict "$stage/volume/GlucoPulse Link.app"
hdiutil detach "$stage/volume"
trap - EXIT
mv "$stage/GlucoPulse-macOS.dmg" ../outputs/
