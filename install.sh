#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP="build/Scrim.app"
DEST="/Applications/Scrim.app"

BUILD_ARGS=()
INSTALL_LOGIN=0
for arg in "$@"; do
    case "$arg" in
        --login) INSTALL_LOGIN=1 ;;
        --dev|--debug|--release) BUILD_ARGS+=("$arg") ;;
        *) echo "Usage: $0 [--dev|--release] [--login]" >&2; exit 1 ;;
    esac
done

./build.sh "${BUILD_ARGS[@]}"

echo "==> Quitting any running Scrim"
osascript -e 'tell application id "com.loftuslogic.scrim" to quit' 2>/dev/null || true
sleep 1

echo "==> Installing to $DEST"
rm -rf "$DEST"
ditto "$APP" "$DEST"

echo "==> Registering with LaunchServices"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST"

if [[ "$INSTALL_LOGIN" -eq 1 ]]; then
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
