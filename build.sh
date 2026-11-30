#!/bin/sh
# Builds dKey.app (standalone menu-bar app). Run: ./build.sh && open dKey.app
set -e
cd "$(dirname "$0")"
swiftc -O -swift-version 5 Sources/*.swift -o dKey.bin
rm -rf dKey.app && mkdir -p dKey.app/Contents/MacOS
mv dKey.bin dKey.app/Contents/MacOS/dKey
mkdir -p dKey.app/Contents/Resources build/icons
swiftc -O -swift-version 5 scripts/make-icons.swift -o build/make-icons
build/make-icons build/icons
cp build/icons/*.icns dKey.app/Contents/Resources/
cat > dKey.app/Contents/Info.plist <<'PL'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.dkey.app</string>
<key>CFBundleName</key><string>dKey</string>
<key>CFBundleExecutable</key><string>dKey</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleShortVersionString</key><string>1.0.2</string>
<key>CFBundleVersion</key><string>3</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
PL
# A stable identity keeps the Accessibility grant across rebuilds; falls back to ad-hoc.
ID=$(security find-identity -v -p codesigning | sed -n 's/.*"\(Apple Development[^"]*\)".*/\1/p' | head -1)
codesign --force --sign "${ID:--}" dKey.app
echo "built dKey.app (drag it to /Applications)"
