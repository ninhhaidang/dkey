#!/bin/sh
# Builds dKey.app (standalone menu-bar app). Run: ./build.sh && open dKey.app
set -e
cd "$(dirname "$0")"
# Sparkle (auto-update), pinned and checksum-verified, cached in build/sparkle.
SPARKLE=2.10.1
SPARKLE_SHA=1a856d2a9edb8e628de88121d7be04cf0e2167f8641650b78fca00b14244cf27
SP=build/sparkle
if [ "$(cat $SP/.version 2>/dev/null)" != "$SPARKLE" ]; then
  mkdir -p build && rm -rf $SP build/sparkle.tar.xz
  curl -fsSL -o build/sparkle.tar.xz "https://github.com/sparkle-project/Sparkle/releases/download/$SPARKLE/Sparkle-$SPARKLE.tar.xz"
  echo "$SPARKLE_SHA  build/sparkle.tar.xz" | shasum -a 256 -c - >/dev/null
  mkdir -p $SP && tar -xJf build/sparkle.tar.xz -C $SP && echo $SPARKLE > $SP/.version
fi
swiftc -O -swift-version 5 -F $SP -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks Sources/*.swift -o dKey.bin
rm -rf dKey.app && mkdir -p dKey.app/Contents/MacOS dKey.app/Contents/Frameworks
mv dKey.bin dKey.app/Contents/MacOS/dKey
cp -R $SP/Sparkle.framework dKey.app/Contents/Frameworks/
F=dKey.app/Contents/Frameworks/Sparkle.framework
rm -rf $F/XPCServices $F/Versions/B/XPCServices  # only sandboxed apps need them
mkdir -p dKey.app/Contents/Resources build/icons
swiftc -O -swift-version 5 scripts/make-icons.swift -o build/make-icons
build/make-icons build/icons
cp build/icons/*.icns dKey.app/Contents/Resources/
cp $SP/LICENSE dKey.app/Contents/Resources/Sparkle-LICENSE.txt
cat > dKey.app/Contents/Info.plist <<'PL'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.dkey.app</string>
<key>CFBundleName</key><string>dKey</string>
<key>CFBundleExecutable</key><string>dKey</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleShortVersionString</key><string>1.3.1</string>
<key>CFBundleVersion</key><string>10</string>
<key>CFBundleLocalizations</key><array><string>vi</string></array>
<key>SUFeedURL</key><string>https://github.com/ninhhaidang/dkey/releases/latest/download/appcast.xml</string>
<key>SUPublicEDKey</key><string>TooyyyvidjkeAesDL1/bwUub7uIfPUR6aJAHRpnQZ1s=</string>
<key>SUEnableAutomaticChecks</key><true/>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
PL
# A stable identity keeps the Accessibility grant across rebuilds; falls back to ad-hoc.
ID=$(security find-identity -v -p codesigning | sed -n 's/.*"\(Apple Development[^"]*\)".*/\1/p' | head -1)
# Inside out, no --deep: Sparkle's helpers, then the framework, then the app.
for x in $F/Versions/B/Autoupdate $F/Versions/B/Updater.app $F dKey.app; do codesign --force --sign "${ID:--}" "$x"; done
echo "built dKey.app (drag it to /Applications)"
