#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TECTONIC_ROOT="$REPO_ROOT/ThirdParty/tectonic"
BRIDGE_ROOT="$REPO_ROOT/Native/bridge"
TARGET_DIR="$REPO_ROOT/.build/cargo-target"
LIB_STAGE="$REPO_ROOT/.build/xcframework-libs"
OUTPUT="$REPO_ROOT/Frameworks/FoqosTectonic.xcframework"
FLUTTER_IOS_OUTPUT="$REPO_ROOT/flutter/foqos_tectonic/ios/FoqosTectonic.xcframework"
FLUTTER_MACOS_OUTPUT="$REPO_ROOT/flutter/foqos_tectonic/macos/FoqosTectonic.xcframework"

if [[ ! -d "$TECTONIC_ROOT/.git" ]]; then
  "$SCRIPT_DIR/setup-sources.sh"
fi

if [[ ! -f "$REPO_ROOT/.build/prefix/ios-device/lib/libfontconfig.a" ||
      ! -f "$REPO_ROOT/.build/prefix/ios-simulator/lib/libfontconfig.a" ||
      ! -f "$REPO_ROOT/.build/prefix/macos-arm64/lib/libfreetype.a" ]]; then
  "$SCRIPT_DIR/build-apple-deps.sh"
fi

build_bridge() {
  local target="$1"
  local prefix="$2"
  local minimum_flag

  case "$target" in
    aarch64-apple-ios)
      minimum_flag="-miphoneos-version-min=13.0"
      ;;
    aarch64-apple-ios-sim)
      minimum_flag="-mios-simulator-version-min=13.0"
      ;;
    aarch64-apple-darwin)
      minimum_flag="-mmacosx-version-min=11.0"
      ;;
  esac

  env \
    CARGO_TARGET_DIR="$TARGET_DIR" \
    PKG_CONFIG_ALLOW_CROSS=1 \
    PKG_CONFIG_LIBDIR="$REPO_ROOT/.build/prefix/$prefix/lib/pkgconfig" \
    TECTONIC_PKGCONFIG_FORCE_SEMI_STATIC=1 \
    CFLAGS="-DU_DISABLE_RENAMING=1 $minimum_flag" \
    CXXFLAGS="-DU_DISABLE_RENAMING=1 $minimum_flag" \
    cargo build \
      --manifest-path "$BRIDGE_ROOT/Cargo.toml" \
      --offline \
      --locked \
      --target "$target" \
      --release
}

build_bridge aarch64-apple-ios ios-device
build_bridge aarch64-apple-ios-sim ios-simulator
build_bridge aarch64-apple-darwin macos-arm64

mkdir -p "$LIB_STAGE/ios" "$LIB_STAGE/ios-simulator" "$LIB_STAGE/macos"
cp "$TARGET_DIR/aarch64-apple-ios/release/libfoqos_tectonic_bridge.a" \
  "$LIB_STAGE/ios/libFoqosTectonic.a"
cp "$TARGET_DIR/aarch64-apple-ios-sim/release/libfoqos_tectonic_bridge.a" \
  "$LIB_STAGE/ios-simulator/libFoqosTectonic.a"
cp "$TARGET_DIR/aarch64-apple-darwin/release/libfoqos_tectonic_bridge.a" \
  "$LIB_STAGE/macos/libFoqosTectonic.a"

rm -rf "$OUTPUT"
xcodebuild -create-xcframework \
  -library "$LIB_STAGE/ios/libFoqosTectonic.a" \
  -headers "$REPO_ROOT/Native/include" \
  -library "$LIB_STAGE/ios-simulator/libFoqosTectonic.a" \
  -headers "$REPO_ROOT/Native/include" \
  -library "$LIB_STAGE/macos/libFoqosTectonic.a" \
  -headers "$REPO_ROOT/Native/include" \
  -output "$OUTPUT"

rm -rf "$FLUTTER_IOS_OUTPUT" "$FLUTTER_MACOS_OUTPUT"
xcodebuild -create-xcframework \
  -library "$LIB_STAGE/ios/libFoqosTectonic.a" \
  -headers "$REPO_ROOT/Native/include" \
  -library "$LIB_STAGE/ios-simulator/libFoqosTectonic.a" \
  -headers "$REPO_ROOT/Native/include" \
  -output "$FLUTTER_IOS_OUTPUT"
xcodebuild -create-xcframework \
  -library "$LIB_STAGE/macos/libFoqosTectonic.a" \
  -headers "$REPO_ROOT/Native/include" \
  -output "$FLUTTER_MACOS_OUTPUT"

echo "Created $OUTPUT"
echo "Created $FLUTTER_IOS_OUTPUT"
echo "Created $FLUTTER_MACOS_OUTPUT"
