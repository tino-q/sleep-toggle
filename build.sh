#!/bin/sh
# Builds a universal (Apple Silicon + Intel) Sleep Toggle.app, signed ad hoc for local use.
set -eu
cd "$(dirname "$0")"
app="Sleep Toggle.app"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for arch in arm64 x86_64; do
    xcrun swiftc SleepToggle.swift -O -framework AppKit -target "$arch-apple-macos13.0" -o "$tmp/SleepToggle-$arch"
done
mkdir -p "$app/Contents/MacOS"
lipo -create "$tmp/SleepToggle-arm64" "$tmp/SleepToggle-x86_64" -output "$app/Contents/MacOS/SleepToggle"
mkdir -p "$app/Contents/Resources"
cp icon/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
cp Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
printf '%s\n' "Built $app"
