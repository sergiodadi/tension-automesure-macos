#!/bin/bash
# build-app.sh : compile Tension et installe /Applications/Tension.app (signature ad hoc, pas de sudo).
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
# Icône : PNG 1024 dessiné par make-icon.swift, déclinaisons par sips, .icns par iconutil.
IS=build/AppIcon.iconset; mkdir -p "$IS"
swift scripts/make-icon.swift build/icon-1024.png >/dev/null
for t in 16 32 128 256 512; do
  sips -z $t $t build/icon-1024.png --out "$IS/icon_${t}x${t}.png" >/dev/null
  sips -z $((t*2)) $((t*2)) build/icon-1024.png --out "$IS/icon_${t}x${t}@2x.png" >/dev/null
done
iconutil -c icns "$IS" -o "$OUT/Contents/Resources/AppIcon.icns" && echo "icône : AppIcon.icns"
codesign --force --sign - "$OUT"
codesign --verify "$OUT" && echo "signature ad hoc OK"
# --sans-installer : construit build/Tension.app sans toucher à /Applications (essais pendant que l'app installée tourne).
if [ "${1:-}" = "--sans-installer" ]; then echo "construit : $OUT (non installé)"; exit 0; fi
DEST="/Applications/Tension.app"
[ -d "$DEST" ] && rm -rf "$DEST"
cp -R "$OUT" "$DEST"
echo "installé : $DEST ($VERSION)"
