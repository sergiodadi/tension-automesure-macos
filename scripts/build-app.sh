#!/bin/bash
# build-app.sh : compile Tension et installe ~/Applications/Tension.app (signature ad hoc, pas de sudo).
# La version du bundle est celle de TensionCore (Tension.version dans Sources/TensionCore/Modele.swift).
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release 2>&1 | tail -20
BIN="$(swift build -c release --show-bin-path)/Tension"
VERSION=$(sed -n 's/.*static let version = "\(.*\)".*/\1/p' Sources/TensionCore/Modele.swift)
OUT=build/Tension.app
rm -rf build && mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"
cp "$BIN" "$OUT/Contents/MacOS/Tension"
cp Resources/Info.plist "$OUT/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$OUT/Contents/Info.plist"
codesign --force --sign - "$OUT"
codesign --verify "$OUT" && echo "signature ad hoc OK"
DEST="$HOME/Applications/Tension.app"
mkdir -p "$HOME/Applications"
[ -d "$DEST" ] && rm -rf "$DEST"
cp -R "$OUT" "$DEST"
echo "installé : $DEST ($VERSION)"
