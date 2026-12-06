#!/bin/bash
# Builds RightClick, copies it to ~/Applications, and turns the Finder extension on.
set -euo pipefail
cd "$(dirname "$0")/.."
DEST="$HOME/Applications"
ID="local.rightclick.extension"

scripts/build.sh build
mkdir -p "$DEST"
pkill -x RightClick 2>/dev/null || true
pkill -x RightClickExtension 2>/dev/null || true
rm -rf "$DEST/RightClick.app"
cp -R build/RightClick.app "$DEST/"

LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
"$LSREGISTER" -f "$DEST/RightClick.app"
pluginkit -a "$DEST/RightClick.app/Contents/PlugIns/RightClickExtension.appex"
pluginkit -e use -i "$ID"

echo "Installed $DEST/RightClick.app"
if pluginkit -m -i "$ID" | grep -q '^+'; then
  echo "The Finder extension is on. Right-click empty space in a Finder window and look for New File."
else
  echo "The Finder extension is not on yet. Open RightClick and click Open Extension Settings…, then switch RightClick on."
fi
