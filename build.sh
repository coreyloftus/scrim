#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

MODE="release"
OPT_FLAG="-O"
for arg in "$@"; do
    case "$arg" in
        --dev|--debug)
            MODE="debug"
            OPT_FLAG="-Onone"
            ;;
        --release)
            MODE="release"
            OPT_FLAG="-O"
            ;;
        *)
            echo "Usage: $0 [--dev|--release]" >&2
            exit 1
            ;;
    esac
done

APP="build/Scrim.app"
BUILD_DIR=".build/inc-${MODE}"
OBJ_DIR="$BUILD_DIR/obj"
OFM="$BUILD_DIR/output-file-map.json"
BINARY="$BUILD_DIR/Scrim"
JOBS="$(sysctl -n hw.ncpu 2>/dev/null || echo 4)"

# CommandLineTools' macOS 27 SDK requires a SwiftUI macro plugin it does not ship;
# pin to the 26 SDK automatically when using bare CommandLineTools.
CLT="/Library/Developer/CommandLineTools"
if [[ -z "${SDKROOT:-}" ]] && [[ "$(xcode-select -p 2>/dev/null || true)" == "$CLT" ]]; then
    if [[ -d "$CLT/SDKs/MacOSX26.sdk" ]]; then
        export SDKROOT="$CLT/SDKs/MacOSX26.sdk"
    else
        SDK26="$(ls -d "$CLT"/SDKs/MacOSX26.*.sdk 2>/dev/null | sort -rV | head -n 1 || true)"
        if [[ -n "$SDK26" ]]; then
            export SDKROOT="$SDK26"
        fi
    fi
fi

mkdir -p "$OBJ_DIR"

SWIFT_FILES=()
while IFS= read -r file; do
    SWIFT_FILES+=("$file")
done < <(find "$PWD/Sources/Scrim" -name '*.swift' | sort)

# Build output-file-map.json for swiftc incremental compilation.
{
    printf '{\n  "": {"swift-dependencies": "%s/master.swiftdeps"}' "$BUILD_DIR"
    idx=0
    for file in "${SWIFT_FILES[@]}"; do
        printf ',\n  "%s": {"object": "%s/%d.o", "dependencies": "%s/%d.d", "swift-dependencies": "%s/%d.swiftdeps"}' \
            "$file" "$OBJ_DIR" "$idx" "$OBJ_DIR" "$idx" "$OBJ_DIR" "$idx"
        idx=$((idx + 1))
    done
    printf '\n}\n'
} > "$OFM"

echo "==> swiftc incremental (${MODE}, -j${JOBS})"
SDK_ARGS=()
if [[ -n "${SDKROOT:-}" ]]; then
    SDK_ARGS=(-sdk "$SDKROOT")
fi

if ! swiftc -incremental -output-file-map "$OFM" \
    "$OPT_FLAG" -j "$JOBS" \
    -target arm64-apple-macos14.0 \
    -swift-version 5 \
    -module-name Scrim \
    "${SDK_ARGS[@]}" \
    "${SWIFT_FILES[@]}" \
    -o "$BINARY"; then
    echo "==> Incremental build failed; retrying clean swiftc"
    rm -rf "$OBJ_DIR" "$BUILD_DIR/master.swiftdeps"
    mkdir -p "$OBJ_DIR"
    swiftc "$OPT_FLAG" -j "$JOBS" \
        -target arm64-apple-macos14.0 \
        -swift-version 5 \
        -module-name Scrim \
        "${SDK_ARGS[@]}" \
        "${SWIFT_FILES[@]}" \
        -o "$BINARY"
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
xattr -cr "$APP" 2>/dev/null || true
codesign --force --deep --sign - "$APP"

echo "==> Done: $APP"
