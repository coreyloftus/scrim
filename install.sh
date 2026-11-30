#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP="build/Scrim.app"
DEST="/Applications/Scrim.app"

./build.sh

echo "==> Quitting any running Scrim"
osascript -e 'tell application id "com.loftuslogic.scrim" to quit' 2>/dev/null || true
sleep 1

echo "==> Installing to $DEST"
rm -rf "$DEST"
ditto "$APP" "$DEST"

echo "==> Registering with LaunchServices"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST"

if [[ "${1:-}" == "--login" ]]; then
    echo "==> Ensuring Login Item"
    osascript <<'OSA' || true
tell application "System Events"
    if not (exists login item "Scrim") then
        make login item at end with properties {path:"/Applications/Scrim.app", hidden:true}
    end if
end tell
OSA
fi

echo "==> Launching"
open "$DEST"
echo "==> Done. Scrim installed and running."
