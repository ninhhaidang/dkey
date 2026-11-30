#!/bin/sh
# Packages dKey.app into build/rel/dKey-<version>.dmg, mounted as "dKey <version>". Run after ./build.sh.
set -e
cd "$(dirname "$0")/.."
V=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" dKey.app/Contents/Info.plist)
S=build/rel/stage
rm -rf "$S" && mkdir -p "$S"
cp -R dKey.app "$S/" && ln -s /Applications "$S/Applications"
rm -f "build/rel/dKey-$V.dmg"
hdiutil create -quiet -volname "dKey $V" -srcfolder "$S" -format UDZO "build/rel/dKey-$V.dmg"
echo "build/rel/dKey-$V.dmg"
