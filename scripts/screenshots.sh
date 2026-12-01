#!/bin/sh
# Regenerates docs/images (README screenshots). Run after ./build.sh.
set -e
cd "$(dirname "$0")/.."
mkdir -p build docs/images
rm -rf build/Shots.app && cp -R dKey.app build/Shots.app  # run inside a bundle so the .icns resources load
# Own bundle id: fresh default settings, and the real dKey preferences stay untouched.
/usr/libexec/PlistBuddy -c "Set CFBundleIdentifier com.dkey.screenshots" build/Shots.app/Contents/Info.plist
defaults delete com.dkey.screenshots 2>/dev/null || true
swiftc -O -swift-version 5 scripts/screenshots/main.swift Sources/Telex.swift Sources/Macro.swift Sources/AppRules.swift Sources/Settings.swift -o build/Shots.app/Contents/MacOS/dKey
# Launched through LaunchServices so it may take focus: windows render active. Needs an unlocked screen; takes ~15 s.
rm -f build/shots.log
open -W -n --stderr "$PWD/build/shots.log" build/Shots.app --args "$PWD/docs/images"
defaults delete com.dkey.screenshots 2>/dev/null || true
cat build/shots.log
ls docs/images
