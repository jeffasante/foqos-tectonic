#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-0.1.0}"
OUTPUT_DIR="$ROOT/.build/releases"
ARCHIVE="$OUTPUT_DIR/FoqosTectonic-$VERSION.xcframework.zip"

mkdir -p "$OUTPUT_DIR"
rm -f "$ARCHIVE"
ditto -c -k --sequesterRsrc --keepParent \
  "$ROOT/Frameworks/FoqosTectonic.xcframework" \
  "$ARCHIVE"

echo "Archive: $ARCHIVE"
echo "Size: $(du -h "$ARCHIVE" | awk '{print $1}')"
echo "Swift Package checksum:"
xcrun swift package compute-checksum "$ARCHIVE"
