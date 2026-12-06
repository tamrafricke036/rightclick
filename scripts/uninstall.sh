#!/bin/bash
# Turns the Finder extension off and removes the app. Settings and templates are kept
# unless --purge is given.
set -euo pipefail
APP="$HOME/Applications/RightClick.app"
ID="local.rightclick.extension"

pluginkit -e ignore -i "$ID" 2>/dev/null || true
[ -d "$APP" ] && pluginkit -r "$APP/Contents/PlugIns/RightClickExtension.appex" 2>/dev/null || true
pkill -x RightClick 2>/dev/null || true
pkill -x RightClickExtension 2>/dev/null || true
rm -rf "$APP"
echo "Removed $APP"

if [ "${1:-}" = "--purge" ]; then
  defaults delete local.rightclick 2>/dev/null || true
  rm -rf "$HOME/Library/Application Support/RightClick"
  echo "Removed settings and templates"
fi
