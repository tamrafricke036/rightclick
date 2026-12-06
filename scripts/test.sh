#!/bin/bash
# Builds and runs the tests for the shared file-creation code and the Office templates.
set -euo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
xcrun swiftc -swift-version 5 -sdk "$(xcrun --sdk macosx --show-sdk-path)" -module-name RightClickTests \
  Tests/*.swift Sources/Shared/*.swift -o "$TMP/tests"
"$TMP/tests" "$PWD/Resources/Templates"
