#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP="build/Scrim.app"
BINARY=""

echo "==> swift build -c release"
if swift build -c release 2>/dev/null; then
    BINARY="$(swift build -c release --show-bin-path)/Scrim"
else
    echo "==> SwiftPM build failed; falling back to direct swiftc"
    mkdir -p .build/direct
    SWIFT_FILES=()
    while IFS= read -r file; do
        SWIFT_FILES+=("$file")
    done < <(find Sources/Scrim -name '*.swift' | sort)
    swiftc -O "${SWIFT_FILES[@]}" -o .build/direct/Scrim
    BINARY=".build/direct/Scrim"
fi

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BINARY" "$APP/Contents/MacOS/Scrim"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

echo "==> Ad-hoc codesigning"
codesign --force --deep --sign - "$APP"

echo "==> Done: $APP"
