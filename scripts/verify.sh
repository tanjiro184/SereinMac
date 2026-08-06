#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

plutil -lint "$PROJECT_DIR/Configuration/Info.plist" "$PROJECT_DIR/Configuration/Serein.entitlements"
for script in "$PROJECT_DIR"/scripts/*.sh; do bash -n "$script"; done
swift build --package-path "$PROJECT_DIR"
swift run --package-path "$PROJECT_DIR" -Xswiftc -DSELF_TEST Serein

if swift -e 'import XCTest' >/dev/null 2>&1 || swift -e 'import Testing' >/dev/null 2>&1; then
    swift test --package-path "$PROJECT_DIR"
else
    printf 'Framework test modules are unavailable in this Command Line Tools-only environment; self-check covered the core contracts.\n'
fi

printf 'Verification completed.\n'
