#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

plutil -lint "$PROJECT_DIR/Configuration/Info.plist" "$PROJECT_DIR/Configuration/Serein.entitlements"
for script in "$PROJECT_DIR"/scripts/*.sh; do bash -n "$script"; done
swift build --package-path "$PROJECT_DIR"
swift run --package-path "$PROJECT_DIR" -Xswiftc -DSELF_TEST Serein

TEST_LOG="$(mktemp "${TMPDIR:-/tmp}/serein-swift-test.XXXXXX")"
cleanup() {
    if [ -f "$TEST_LOG" ]; then find "$TEST_LOG" -delete; fi
}
trap cleanup EXIT

if swift test --package-path "$PROJECT_DIR" > "$TEST_LOG" 2>&1; then
    cat "$TEST_LOG"
else
    TEST_STATUS=$?
    cat "$TEST_LOG"
    if grep -F "no such module 'Testing'" "$TEST_LOG" >/dev/null; then
        printf 'Swift Testing is unavailable in the selected Command Line Tools-only toolchain; the embedded self-check covered the core contracts.\n'
    else
        printf 'Framework tests failed with status %s.\n' "$TEST_STATUS" >&2
        exit "$TEST_STATUS"
    fi
fi

printf 'Verification completed.\n'
