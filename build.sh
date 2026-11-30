#!/bin/sh
# Builds dKey.app (standalone menu-bar app). Run: ./build.sh && open dKey.app
set -e
cd "$(dirname "$0")"
swiftc -O -swift-version 5 Sources/*.swift -o dKey.bin
rm -rf dKey.app && mkdir -p dKey.app/Contents/MacOS
mv dKey.bin dKey.app/Contents/MacOS/dKey
cat > dKey.app/Contents/Info.plist <<'PL'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.dkey.app</string>
<key>CFBundleName</key><string>dKey</string>
<key>CFBundleExecutable</key><string>dKey</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
PL
codesign --force --sign - dKey.app
echo "built dKey.app (drag it to /Applications)"
