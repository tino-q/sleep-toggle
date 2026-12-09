#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p "Sleep Toggle.app/Contents/MacOS"
xcrun swiftc SleepToggle.swift -O -framework AppKit -o "Sleep Toggle.app/Contents/MacOS/SleepToggle"
cp Info.plist "Sleep Toggle.app/Contents/Info.plist"
codesign --force --sign - "Sleep Toggle.app"
printf '%s\n' 'Built Sleep Toggle.app'
