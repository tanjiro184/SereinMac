#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
DIST_DIR="$PROJECT_DIR/dist"
APP_BUNDLE="$DIST_DIR/Serein.app"
APP_CONTENTS="$APP_BUNDLE/Contents"
ICONSET_DIR="$DIST_DIR/Serein.iconset"
VERSION="${VERSION:-0.1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
UNIVERSAL="${UNIVERSAL:-1}"

if pgrep -x Serein >/dev/null 2>&1; then
    printf 'Serein is running. Quit it before rebuilding the application bundle.\n' >&2
    exit 1
fi

safe_clear() {
    local target="$1"
    case "$target" in
        "$DIST_DIR"/*) if [ -e "$target" ]; then find "$target" -depth -delete; fi ;;
        *) printf 'Refusing to clear path outside dist: %s\n' "$target" >&2; exit 1 ;;
    esac
}

safe_clear "$APP_BUNDLE"
safe_clear "$ICONSET_DIR"
mkdir -p "$APP_CONTENTS/MacOS" "$APP_CONTENTS/Resources" "$ICONSET_DIR"

printf 'Building Serein %s (%s)…\n' "$VERSION" "$BUILD_NUMBER"
if [ "$UNIVERSAL" = "1" ]; then
    ARM_SCRATCH="$PROJECT_DIR/.build/release-arm64"
    INTEL_SCRATCH="$PROJECT_DIR/.build/release-x86_64"
    swift build --package-path "$PROJECT_DIR" --triple arm64-apple-macosx13.0 \
        --scratch-path "$ARM_SCRATCH" -c release --product Serein
    swift build --package-path "$PROJECT_DIR" --triple x86_64-apple-macosx13.0 \
        --scratch-path "$INTEL_SCRATCH" -c release --product Serein
    ARM_BIN_DIR="$(swift build --package-path "$PROJECT_DIR" --triple arm64-apple-macosx13.0 --scratch-path "$ARM_SCRATCH" -c release --show-bin-path)"
    INTEL_BIN_DIR="$(swift build --package-path "$PROJECT_DIR" --triple x86_64-apple-macosx13.0 --scratch-path "$INTEL_SCRATCH" -c release --show-bin-path)"
    lipo -create "$ARM_BIN_DIR/Serein" "$INTEL_BIN_DIR/Serein" -output "$APP_CONTENTS/MacOS/Serein"
    chmod 0755 "$APP_CONTENTS/MacOS/Serein"
else
    swift build --package-path "$PROJECT_DIR" -c release --product Serein
    BIN_DIR="$(swift build --package-path "$PROJECT_DIR" -c release --show-bin-path)"
    install -m 0755 "$BIN_DIR/Serein" "$APP_CONTENTS/MacOS/Serein"
fi
lipo -info "$APP_CONTENTS/MacOS/Serein"
ARCHS="$(lipo -archs "$APP_CONTENTS/MacOS/Serein")"
if [ "$UNIVERSAL" = "1" ]; then
    case " $ARCHS " in *" arm64 "*) ;; *) printf 'Missing arm64 slice: %s\n' "$ARCHS" >&2; exit 1 ;; esac
    case " $ARCHS " in *" x86_64 "*) ;; *) printf 'Missing x86_64 slice: %s\n' "$ARCHS" >&2; exit 1 ;; esac
    if [ "$(printf '%s\n' "$ARCHS" | wc -w | tr -d ' ')" != "2" ]; then
        printf 'Unexpected Universal 2 architecture set: %s\n' "$ARCHS" >&2
        exit 1
    fi
fi

cp "$PROJECT_DIR/Configuration/Info.plist" "$APP_CONTENTS/Info.plist"
plutil -replace CFBundleShortVersionString -string "$VERSION" "$APP_CONTENTS/Info.plist"
plutil -replace CFBundleVersion -string "$BUILD_NUMBER" "$APP_CONTENTS/Info.plist"

ICON_SOURCE="$PROJECT_DIR/Brand/AppIcon-1024.png"
sips -z 16 16 "$ICON_SOURCE" --out "$ICONSET_DIR/icon_16x16.png" >/dev/null
sips -z 32 32 "$ICON_SOURCE" --out "$ICONSET_DIR/icon_16x16@2x.png" >/dev/null
sips -z 32 32 "$ICON_SOURCE" --out "$ICONSET_DIR/icon_32x32.png" >/dev/null
sips -z 64 64 "$ICON_SOURCE" --out "$ICONSET_DIR/icon_32x32@2x.png" >/dev/null
sips -z 128 128 "$ICON_SOURCE" --out "$ICONSET_DIR/icon_128x128.png" >/dev/null
sips -z 256 256 "$ICON_SOURCE" --out "$ICONSET_DIR/icon_128x128@2x.png" >/dev/null
sips -z 256 256 "$ICON_SOURCE" --out "$ICONSET_DIR/icon_256x256.png" >/dev/null
sips -z 512 512 "$ICON_SOURCE" --out "$ICONSET_DIR/icon_256x256@2x.png" >/dev/null
sips -z 512 512 "$ICON_SOURCE" --out "$ICONSET_DIR/icon_512x512.png" >/dev/null
sips -z 1024 1024 "$ICON_SOURCE" --out "$ICONSET_DIR/icon_512x512@2x.png" >/dev/null
iconutil -c icns "$ICONSET_DIR" -o "$APP_CONTENTS/Resources/AppIcon.icns"
safe_clear "$ICONSET_DIR"

if [ -f "$PROJECT_DIR/LICENSE" ]; then cp "$PROJECT_DIR/LICENSE" "$APP_CONTENTS/Resources/LICENSE.txt"; fi
if [ -f "$PROJECT_DIR/PRIVACY.md" ]; then cp "$PROJECT_DIR/PRIVACY.md" "$APP_CONTENTS/Resources/PRIVACY.md"; fi

# Generated artwork can inherit Finder metadata that code signing rejects.
xattr -cr "$APP_BUNDLE"

if [ "$SIGN_IDENTITY" = "-" ]; then
    printf 'Applying an ad hoc local signature…\n'
    codesign --force --options runtime --entitlements "$PROJECT_DIR/Configuration/Serein.entitlements" --sign - "$APP_BUNDLE"
else
    printf 'Signing with Developer ID identity: %s\n' "$SIGN_IDENTITY"
    codesign --force --options runtime --timestamp \
        --entitlements "$PROJECT_DIR/Configuration/Serein.entitlements" \
        --sign "$SIGN_IDENTITY" "$APP_BUNDLE"
fi

codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"
if xattr -lr "$APP_BUNDLE" 2>/dev/null | grep -E 'com\.apple\.(FinderInfo|ResourceFork)' >/dev/null; then
    printf 'Disallowed Finder metadata appeared after signing. Refusing the bundle.\n' >&2
    exit 1
fi
printf 'Built %s\n' "$APP_BUNDLE"
