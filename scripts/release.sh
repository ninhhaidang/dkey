#!/bin/sh
# Publishes a release: bump the version in build.sh, commit and push, write the notes (Markdown), then
#   scripts/release.sh notes.md
# Builds, packages, signs the DMG with the Sparkle EdDSA key (login Keychain), writes appcast.xml and
# creates GitHub release vX.Y.Z with both, so installed copies see it via releases/latest/download/appcast.xml.
set -e
NOTES=${1:?usage: scripts/release.sh notes.md}
cd "$(dirname "$0")/.."
NOTES_TEXT=$(cat "$NOTES")
case "$NOTES_TEXT" in *']]>'*) echo "notes must not contain ]]>" >&2; exit 1;; esac
[ -z "$(git status --porcelain)" ] || { echo "commit your changes first" >&2; exit 1; }
git fetch -q origin && git merge-base --is-ancestor HEAD origin/main || { echo "push HEAD to origin/main first" >&2; exit 1; }
./build.sh
# An ad-hoc signature changes every build, so macOS would drop every user's Accessibility grant on update.
codesign -dv dKey.app 2>&1 | grep -q 'Signature=adhoc' && { echo "dKey.app is ad-hoc signed (no Apple Development cert): refusing to release" >&2; exit 1; }
DMG=$(scripts/make-dmg.sh | tail -1)
P=dKey.app/Contents/Info.plist
V=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" $P)
B=$(/usr/libexec/PlistBuddy -c "Print CFBundleVersion" $P)
SIG=$(build/sparkle/bin/sign_update "$DMG")  # sparkle:edSignature="…" length="…"
cat > build/rel/appcast.xml <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
<channel>
<title>dKey</title>
<item>
<title>dKey $V</title>
<pubDate>$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S +0000')</pubDate>
<sparkle:version>$B</sparkle:version>
<sparkle:shortVersionString>$V</sparkle:shortVersionString>
<sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
<description sparkle:format="markdown"><![CDATA[$NOTES_TEXT]]></description>
<enclosure url="https://github.com/ninhhaidang/dkey/releases/download/v$V/dKey-$V.dmg" $SIG type="application/octet-stream"/>
</item>
</channel>
</rss>
XML
gh release create "v$V" "$DMG" build/rel/appcast.xml --target "$(git rev-parse HEAD)" --title "dKey $V" --notes-file "$NOTES"
