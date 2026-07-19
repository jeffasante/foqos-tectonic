#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-0.1.0}"
OUTPUT_DIR="$ROOT/.build/releases"
ARCHIVE="$OUTPUT_DIR/FoqosTectonic-$VERSION.xcframework.zip"
CHECKSUM_FILE="$ARCHIVE.sha256"

mkdir -p "$OUTPUT_DIR"
rm -f "$ARCHIVE" "$CHECKSUM_FILE"
ditto -c -k --sequesterRsrc --keepParent \
  "$ROOT/Frameworks/FoqosTectonic.xcframework" \
  "$ARCHIVE"

CHECKSUM="$(xcrun swift package compute-checksum "$ARCHIVE")"
printf '%s  %s\n' "$CHECKSUM" "$(basename "$ARCHIVE")" > "$CHECKSUM_FILE"

echo "Archive: $ARCHIVE"
echo "Size: $(du -h "$ARCHIVE" | awk '{print $1}')"
echo "Swift Package checksum:"
echo "$CHECKSUM"
echo "Checksum file: $CHECKSUM_FILE"
