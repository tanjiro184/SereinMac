#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
VERSION="${VERSION:-0.1.0}"
DMG_PATH="$PROJECT_DIR/dist/Serein-${VERSION}.dmg"
ZIP_PATH="$PROJECT_DIR/dist/Serein-${VERSION}.zip"
APP_BUNDLE="$PROJECT_DIR/dist/Serein.app"
NOTARY_LOG="$PROJECT_DIR/dist/notarization-log.json"
NOTARY_PROFILE="${NOTARY_PROFILE:-}"
NOTARY_KEYCHAIN="${NOTARY_KEYCHAIN:-}"
TEMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/serein-notary.XXXXXX")"
RESULT_PLIST="$TEMP_ROOT/result.plist"
trap 'if [ -d "$TEMP_ROOT" ]; then find "$TEMP_ROOT" -depth -delete; fi' EXIT

NOTARY_AUTH=(--keychain-profile "$NOTARY_PROFILE")
if [ -n "$NOTARY_KEYCHAIN" ]; then
    NOTARY_AUTH+=(--keychain "$NOTARY_KEYCHAIN")
fi

if [ -z "$NOTARY_PROFILE" ]; then
    printf 'Set NOTARY_PROFILE to a notarytool Keychain profile.\n' >&2
    printf 'Create it interactively with: xcrun notarytool store-credentials "serein-notary"\n' >&2
    exit 1
fi
if [ ! -f "$DMG_PATH" ]; then
    printf 'Missing DMG: %s\n' "$DMG_PATH" >&2
    exit 1
fi
if [ ! -d "$APP_BUNDLE" ]; then
    printf 'Missing app bundle: %s\n' "$APP_BUNDLE" >&2
    exit 1
fi

ARCHS="$(lipo -archs "$APP_BUNDLE/Contents/MacOS/Serein")"
case " $ARCHS " in *" arm64 "*) ;; *) printf 'Missing arm64 slice: %s\n' "$ARCHS" >&2; exit 1 ;; esac
case " $ARCHS " in *" x86_64 "*) ;; *) printf 'Missing x86_64 slice: %s\n' "$ARCHS" >&2; exit 1 ;; esac
if [ "$(printf '%s\n' "$ARCHS" | wc -w | tr -d ' ')" != "2" ]; then
    printf 'Unexpected architecture set: %s\n' "$ARCHS" >&2
    exit 1
fi

xattr -cr "$APP_BUNDLE"
codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"
APP_DETAILS="$(codesign -dvvv "$APP_BUNDLE" 2>&1)"
printf '%s\n' "$APP_DETAILS" | grep 'Authority=Developer ID Application' >/dev/null
printf '%s\n' "$APP_DETAILS" | grep 'Timestamp=' >/dev/null
printf '%s\n' "$APP_DETAILS" | grep -E 'flags=.*runtime' >/dev/null
if codesign -d --entitlements - "$APP_BUNDLE" 2>/dev/null | grep 'com.apple.security.get-task-allow' >/dev/null; then
    printf 'Development entitlement get-task-allow is forbidden in a public release.\n' >&2
    exit 1
fi

codesign --verify --verbose=2 "$DMG_PATH"
DMG_DETAILS="$(codesign -dvvv "$DMG_PATH" 2>&1)"
printf '%s\n' "$DMG_DETAILS" | grep 'Authority=Developer ID Application' >/dev/null
hdiutil verify "$DMG_PATH"

if ! xcrun notarytool submit "$DMG_PATH" \
    "${NOTARY_AUTH[@]}" \
    --wait --timeout 2h --output-format plist > "$RESULT_PLIST"; then
    SUBMISSION_ID="$(plutil -extract id raw "$RESULT_PLIST" 2>/dev/null || true)"
    if [ -n "$SUBMISSION_ID" ]; then
        xcrun notarytool log "$SUBMISSION_ID" "${NOTARY_AUTH[@]}" "$NOTARY_LOG" || true
    fi
    printf 'Apple notarization submission failed.\n' >&2
    exit 1
fi

STATUS="$(plutil -extract status raw "$RESULT_PLIST")"
SUBMISSION_ID="$(plutil -extract id raw "$RESULT_PLIST")"
xcrun notarytool log "$SUBMISSION_ID" "${NOTARY_AUTH[@]}" "$NOTARY_LOG"
if [ "$STATUS" != "Accepted" ]; then
    printf 'Apple notarization status is %s, not Accepted. See %s\n' "$STATUS" "$NOTARY_LOG" >&2
    exit 1
fi

xcrun stapler staple "$APP_BUNDLE"
xcrun stapler validate "$APP_BUNDLE"
xcrun stapler staple "$DMG_PATH"
xcrun stapler validate "$DMG_PATH"
codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"
codesign --verify --verbose=2 "$DMG_PATH"

APP_ASSESSMENT="$(spctl -a -t exec -vvv "$APP_BUNDLE" 2>&1)" || {
    printf '%s\n' "$APP_ASSESSMENT" >&2
    exit 1
}
printf '%s\n' "$APP_ASSESSMENT"
printf '%s\n' "$APP_ASSESSMENT" | grep 'source=Notarized Developer ID' >/dev/null

DMG_ASSESSMENT="$(spctl -a -t open --context context:primary-signature -vvv "$DMG_PATH" 2>&1)" || {
    printf '%s\n' "$DMG_ASSESSMENT" >&2
    exit 1
}
printf '%s\n' "$DMG_ASSESSMENT"
printf '%s\n' "$DMG_ASSESSMENT" | grep 'source=Notarized Developer ID' >/dev/null

if command -v syspolicy_check >/dev/null 2>&1; then
    syspolicy_check distribution "$APP_BUNDLE"
fi

if [ -e "$ZIP_PATH" ]; then find "$ZIP_PATH" -delete; fi
ditto -c -k --norsrc --noextattr --noqtn --keepParent "$APP_BUNDLE" "$ZIP_PATH"
VERSION="$VERSION" "$PROJECT_DIR/scripts/checksums.sh"
printf 'Notarization and stapling completed for %s\n' "$DMG_PATH"
