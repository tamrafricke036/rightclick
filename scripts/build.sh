#!/bin/bash
# Builds RightClick.app (helper app + Finder extension) into build/, or into the given directory.
# Usage: scripts/build.sh [output-dir]
#
# Signing: uses SIGN_IDENTITY if set ("-" means ad-hoc). Otherwise the first code-signing identity
# in the keychain, so macOS remembers granted permissions across rebuilds; ad-hoc if there is none.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$(mkdir -p "${1:-build}" && cd "${1:-build}" && pwd)"

APP="$OUT/RightClick.app"
EXT="$APP/Contents/PlugIns/RightClickExtension.appex"
SDK="$(xcrun --sdk macosx --show-sdk-path)"
FLAGS=(-swift-version 5 -O -sdk "$SDK" -target "$(uname -m)-apple-macos13.0")

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Templates" "$EXT/Contents/MacOS"
cp Resources/App-Info.plist "$APP/Contents/Info.plist"
cp Resources/Extension-Info.plist "$EXT/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
cp Resources/Templates/* "$APP/Contents/Resources/Templates/"

xcrun swiftc "${FLAGS[@]}" -module-name RightClickExtension -parse-as-library -application-extension \
  -framework Cocoa -framework FinderSync -Xlinker -e -Xlinker _NSExtensionMain \
  Sources/RightClickExtension/*.swift Sources/Shared/*.swift -o "$EXT/Contents/MacOS/RightClickExtension"
xcrun swiftc "${FLAGS[@]}" -module-name RightClick -framework Cocoa -framework FinderSync \
  Sources/RightClick/*.swift Sources/Shared/*.swift -o "$APP/Contents/MacOS/RightClick"

IDENTITY="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning 2>/dev/null | awk 'NR==1 && $2 ~ /^[0-9A-F]{40}$/ {print $2}')}"
IDENTITY="${IDENTITY:--}"

sign() { # sign <identity>; the extension first, because the app's signature covers it
  codesign --force --timestamp=none -s "$1" --entitlements Resources/Extension.entitlements "$EXT" 2>&1 &&
  codesign --force --timestamp=none -s "$1" "$APP" 2>&1
}
if [ "$IDENTITY" != "-" ] && ! LOG="$(sign "$IDENTITY")"; then
  echo "Signing with the keychain identity failed; using an ad-hoc signature instead." >&2
  echo "$LOG" >&2
  IDENTITY="-"
  sign - >/dev/null
elif [ "$IDENTITY" = "-" ]; then
  sign - >/dev/null
fi
codesign --verify --deep --strict "$APP"

[ "$IDENTITY" = "-" ] && echo "Built $APP (ad-hoc signature)" || echo "Built $APP (signed with keychain identity)"
