#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
DIST_DIR="$PROJECT_DIR/dist"
VERSION="${VERSION:-0.1.0}"
DMG_NAME="Serein-${VERSION}.dmg"
ZIP_NAME="Serein-${VERSION}.zip"

if [ ! -f "$DIST_DIR/$DMG_NAME" ] || [ ! -f "$DIST_DIR/$ZIP_NAME" ]; then
    printf 'Both final artifacts are required before checksums are generated.\n' >&2
    exit 1
fi

(
    cd "$DIST_DIR"
    shasum -a 256 "$DMG_NAME" "$ZIP_NAME" > SHA256SUMS.txt
    shasum -a 256 -c SHA256SUMS.txt
)
