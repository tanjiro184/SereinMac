#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
DIST_DIR="$PROJECT_DIR/dist"
APP_BUNDLE="$DIST_DIR/Serein.app"
VERSION="${VERSION:-0.1.0}"
DMG_PATH="$DIST_DIR/Serein-${VERSION}.dmg"
ZIP_PATH="$DIST_DIR/Serein-${VERSION}.zip"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
TEMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/serein-package.XXXXXX")"
DMG_ROOT="$TEMP_ROOT/dmg-root"
MOUNT_ROOT="$TEMP_ROOT/mount"
MOUNTED=0

cleanup() {
    if [ "$MOUNTED" = "1" ]; then hdiutil detach "$MOUNT_ROOT" >/dev/null 2>&1 || true; fi
    if [ -d "$TEMP_ROOT" ]; then find "$TEMP_ROOT" -depth -delete; fi
}
trap cleanup EXIT

safe_clear() {
    local target="$1"
    case "$target" in
        "$DIST_DIR"/*) if [ -e "$target" ]; then find "$target" -depth -delete; fi ;;
        *) printf 'Refusing to clear path outside dist: %s\n' "$target" >&2; exit 1 ;;
    esac
}

if [ ! -d "$APP_BUNDLE" ]; then
    printf 'Serein.app is missing. Run scripts/build-app.sh first.\n' >&2
    exit 1
fi

assert_universal() {
    local executable="$1"
    local architectures
    architectures="$(lipo -archs "$executable")"
    case " $architectures " in *" arm64 "*) ;; *) printf 'Missing arm64 slice: %s\n' "$architectures" >&2; exit 1 ;; esac
    case " $architectures " in *" x86_64 "*) ;; *) printf 'Missing x86_64 slice: %s\n' "$architectures" >&2; exit 1 ;; esac
    if [ "$(printf '%s\n' "$architectures" | wc -w | tr -d ' ')" != "2" ]; then
        printf 'Unexpected architecture set: %s\n' "$architectures" >&2
        exit 1
    fi
}

assert_universal "$APP_BUNDLE/Contents/MacOS/Serein"

safe_clear "$DMG_PATH"
safe_clear "$ZIP_PATH"
mkdir -p "$DMG_ROOT"
ditto --norsrc --noextattr --noqtn --noacl "$APP_BUNDLE" "$DMG_ROOT/Serein.app"
xattr -cr "$DMG_ROOT/Serein.app"
codesign --verify --deep --strict --verbose=2 "$DMG_ROOT/Serein.app"
assert_universal "$DMG_ROOT/Serein.app/Contents/MacOS/Serein"
ln -s /Applications "$DMG_ROOT/Applications"

hdiutil create \
    -volname "Serein" \
    -srcfolder "$DMG_ROOT" \
    -format UDZO \
    -imagekey zlib-level=9 \
    -ov "$DMG_PATH"

if [ "$SIGN_IDENTITY" != "-" ]; then
    codesign --force --timestamp --identifier "com.tanjiro184.Serein.dmg" --sign "$SIGN_IDENTITY" "$DMG_PATH"
    codesign --verify --verbose=2 "$DMG_PATH"
fi

ditto -c -k --norsrc --noextattr --noqtn --keepParent "$DMG_ROOT/Serein.app" "$ZIP_PATH"
hdiutil verify "$DMG_PATH"

mkdir -p "$MOUNT_ROOT"
hdiutil attach "$DMG_PATH" -nobrowse -readonly -mountpoint "$MOUNT_ROOT" >/dev/null
MOUNTED=1
codesign --verify --deep --strict --verbose=2 "$MOUNT_ROOT/Serein.app"
assert_universal "$MOUNT_ROOT/Serein.app/Contents/MacOS/Serein"
hdiutil detach "$MOUNT_ROOT" >/dev/null
MOUNTED=0

VERSION="$VERSION" "$PROJECT_DIR/scripts/checksums.sh"
printf 'Created %s\nCreated %s\n' "$DMG_PATH" "$ZIP_PATH"
