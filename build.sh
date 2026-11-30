#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP="build/Scrim.app"
BINARY=""

build_release() {
    swift build -c release 2>/dev/null && return 0
    local sdk
    for sdk in $(ls -d /Library/Developer/CommandLineTools/SDKs/MacOSX[0-9]*.[0-9]*.sdk 2>/dev/null | sort -rV); do
        echo "==> retrying with $(basename "$sdk")"
        swift build -c release --sdk "$sdk" 2>/dev/null && return 0
    done
    return 1
}

echo "==> swift build -c release"
if build_release; then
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
if COMMIT=$(git rev-parse HEAD 2>/dev/null); then
    /usr/libexec/PlistBuddy -c "Add :GitCommit string $COMMIT" "$APP/Contents/Info.plist"
fi
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

echo "==> Ad-hoc codesigning"
codesign --force --deep --sign - "$APP"

echo "==> Done: $APP"
