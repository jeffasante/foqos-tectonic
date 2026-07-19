#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_ROOT="$REPO_ROOT/.build"
DOWNLOADS="$BUILD_ROOT/downloads"
SOURCES="$BUILD_ROOT/sources"
TECTONIC_ROOT="$REPO_ROOT/ThirdParty/tectonic"
TECTONIC_COMMIT="5ee6cc2451ee6fd264beaf6d53ba6130ddd7925f"

mkdir -p "$DOWNLOADS" "$SOURCES" "$REPO_ROOT/ThirdParty"

fetch() {
  local url="$1"
  local output="$2"
  if [[ ! -s "$output" ]]; then
    curl --fail --location "$url" --output "$output"
  fi
}

extract() {
  local archive="$1"
  local directory="$2"
  if [[ ! -d "$SOURCES/$directory" ]]; then
    tar -xf "$archive" -C "$SOURCES"
  fi
}

fetch \
  "https://github.com/pnggroup/libpng/releases/download/v1.6.58/libpng-1.6.58.tar.xz" \
  "$DOWNLOADS/libpng-1.6.58.tar.xz"
fetch \
  "https://download.savannah.gnu.org/releases/freetype/freetype-2.14.3.tar.xz" \
  "$DOWNLOADS/freetype-2.14.3.tar.xz"
fetch \
  "https://github.com/silnrsi/graphite/releases/download/1.3.15/graphite2-1.3.15.tgz" \
  "$DOWNLOADS/graphite2-1.3.15.tgz"
fetch \
  "https://www.freedesktop.org/software/fontconfig/release/fontconfig-2.18.2.tar.xz" \
  "$DOWNLOADS/fontconfig-2.18.2.tar.xz"

extract "$DOWNLOADS/libpng-1.6.58.tar.xz" "libpng-1.6.58"
extract "$DOWNLOADS/freetype-2.14.3.tar.xz" "freetype-2.14.3"
extract "$DOWNLOADS/graphite2-1.3.15.tgz" "graphite2-1.3.15"
extract "$DOWNLOADS/fontconfig-2.18.2.tar.xz" "fontconfig-2.18.2"

if [[ ! -d "$TECTONIC_ROOT/.git" ]]; then
  git clone https://github.com/tectonic-typesetting/tectonic.git "$TECTONIC_ROOT"
fi
git -C "$TECTONIC_ROOT" checkout "$TECTONIC_COMMIT"
git -C "$TECTONIC_ROOT" submodule update --init --recursive

if [[ ! -x "$BUILD_ROOT/venv/bin/meson" ]]; then
  python3 -m venv "$BUILD_ROOT/venv"
  "$BUILD_ROOT/venv/bin/pip" install meson
fi

echo "Apple Tectonic sources are ready."
