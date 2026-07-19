#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SOURCES="$ROOT/.build/sources"
BUILDS="$ROOT/.build/native"
PREFIXES="$ROOT/.build/prefix"
MESON="$ROOT/.build/venv/bin/meson"
ICU_INCLUDE_DIR="${ICU_INCLUDE_DIR:-}"

if [[ -z "$ICU_INCLUDE_DIR" ]] && command -v brew >/dev/null 2>&1; then
  ICU_INCLUDE_DIR="$(brew --prefix icu4c@78 2>/dev/null || true)/include"
fi
ICU_INCLUDE_DIR="${ICU_INCLUDE_DIR:-/opt/homebrew/opt/icu4c@78/include}"

if [[ ! -f "$ICU_INCLUDE_DIR/unicode/utypes.h" ]]; then
  echo "ICU headers not found at $ICU_INCLUDE_DIR" >&2
  echo "Install icu4c@78 or set ICU_INCLUDE_DIR." >&2
  exit 1
fi

target="${1:-all}"

target_settings() {
  case "$1" in
    ios-device)
      SDK_NAME=iphoneos
      RUST_TARGET=aarch64-apple-ios
      CMAKE_SYSTEM=iOS
      DEPLOYMENT_TARGET=13.0
      MIN_FLAG=-miphoneos-version-min=13.0
      NEEDS_EXE_WRAPPER=true
      ;;
    ios-simulator)
      SDK_NAME=iphonesimulator
      RUST_TARGET=aarch64-apple-ios-sim
      CMAKE_SYSTEM=iOS
      DEPLOYMENT_TARGET=13.0
      MIN_FLAG=-mios-simulator-version-min=13.0
      NEEDS_EXE_WRAPPER=true
      ;;
    macos-arm64)
      SDK_NAME=macosx
      RUST_TARGET=aarch64-apple-darwin
      CMAKE_SYSTEM=Darwin
      DEPLOYMENT_TARGET=11.0
      MIN_FLAG=-mmacosx-version-min=11.0
      NEEDS_EXE_WRAPPER=false
      ;;
    *)
      echo "unknown target: $1" >&2
      exit 2
      ;;
  esac

  SDKROOT="$(xcrun --sdk "$SDK_NAME" --show-sdk-path)"
  CC="$(xcrun --sdk "$SDK_NAME" --find clang)"
  CXX="$(xcrun --sdk "$SDK_NAME" --find clang++)"
  AR="$(xcrun --sdk "$SDK_NAME" --find ar)"
  RANLIB="$(xcrun --sdk "$SDK_NAME" --find ranlib)"
  STRIP="$(xcrun --sdk "$SDK_NAME" --find strip)"
  PREFIX="$PREFIXES/$1"
  BUILD_ROOT="$BUILDS/$1"
  TOOLCHAIN="$BUILD_ROOT/apple-toolchain.cmake"
  MESON_CROSS="$BUILD_ROOT/meson-cross.ini"
}

write_toolchain_files() {
  mkdir -p "$BUILD_ROOT" "$PREFIX/lib/pkgconfig" "$PREFIX/include"

  {
    echo 'set(CMAKE_SYSTEM_NAME "'"$CMAKE_SYSTEM"'")'
    echo 'set(CMAKE_OSX_SYSROOT "'"$SDKROOT"'")'
    echo 'set(CMAKE_OSX_ARCHITECTURES "arm64")'
    echo 'set(CMAKE_OSX_DEPLOYMENT_TARGET "'"$DEPLOYMENT_TARGET"'")'
    echo 'set(CMAKE_C_COMPILER "'"$CC"'")'
    echo 'set(CMAKE_CXX_COMPILER "'"$CXX"'")'
    echo 'set(CMAKE_AR "'"$AR"'")'
    echo 'set(CMAKE_RANLIB "'"$RANLIB"'")'
    echo 'set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)'
    echo 'set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)'
    echo 'set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)'
    echo 'set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)'
    echo 'set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)'
  } > "$TOOLCHAIN"

  {
    echo '[binaries]'
    echo "c = '$CC'"
    echo "cpp = '$CXX'"
    echo "ar = '$AR'"
    echo "strip = '$STRIP'"
    echo "pkg-config = 'pkg-config'"
    echo
    echo '[built-in options]'
    echo "c_args = ['-arch', 'arm64', '-isysroot', '$SDKROOT', '$MIN_FLAG']"
    echo "cpp_args = ['-arch', 'arm64', '-isysroot', '$SDKROOT', '$MIN_FLAG']"
    echo "c_link_args = ['-arch', 'arm64', '-isysroot', '$SDKROOT', '$MIN_FLAG']"
    echo "cpp_link_args = ['-arch', 'arm64', '-isysroot', '$SDKROOT', '$MIN_FLAG']"
    echo
    echo '[host_machine]'
    echo "system = 'darwin'"
    echo "cpu_family = 'aarch64'"
    echo "cpu = 'arm64'"
    echo "endian = 'little'"
    echo
    echo '[properties]'
    echo "needs_exe_wrapper = $NEEDS_EXE_WRAPPER"
  } > "$MESON_CROSS"

  # Apple supplies these libraries in every SDK. The generated metadata lets
  # target-aware pkg-config consumers use them without seeing Homebrew paths.
  {
    echo "prefix=$SDKROOT/usr"
    echo 'includedir=${prefix}/include'
    echo 'libdir=${prefix}/lib'
    echo
    echo 'Name: expat'
    echo 'Description: Apple SDK Expat'
    echo 'Version: 2.0.0'
    echo 'Libs: -lexpat'
    echo 'Cflags: -I${includedir}'
  } > "$PREFIX/lib/pkgconfig/expat.pc"

  {
    echo "prefix=$SDKROOT/usr"
    echo 'includedir=${prefix}/include'
    echo 'libdir=${prefix}/lib'
    echo
    echo 'Name: zlib'
    echo 'Description: Apple SDK zlib'
    echo 'Version: 1.2.12'
    echo 'Libs: -lz'
    echo 'Cflags: -I${includedir}'
  } > "$PREFIX/lib/pkgconfig/zlib.pc"

  # Apple ships libicucore but omits most ICU headers. We compile against the
  # matching ICU 78 headers and disable upstream symbol renaming so calls bind
  # to Apple's stable unversioned libicucore exports.
  {
    echo "prefix=$PREFIX"
    echo "includedir=$ICU_INCLUDE_DIR"
    echo
    echo 'Name: icu-uc'
    echo 'Description: Apple SDK ICU Core'
    echo 'Version: 78.3'
    echo 'Libs: -licucore'
    echo 'Cflags: -I${includedir} -DU_DISABLE_RENAMING=1'
  } > "$PREFIX/lib/pkgconfig/icu-uc.pc"
}

cmake_common() {
  cmake -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$PREFIX" \
    -DCMAKE_PREFIX_PATH="$PREFIX" \
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
    -DCMAKE_C_FLAGS="$MIN_FLAG" \
    -DCMAKE_CXX_FLAGS="$MIN_FLAG" \
    -DBUILD_SHARED_LIBS=OFF \
    "$@"
}

build_libpng() {
  local build="$BUILD_ROOT/libpng"
  rm -rf "$build"
  cmake_common \
    -S "$SOURCES/libpng-1.6.58" -B "$build" \
    -DPNG_SHARED=OFF -DPNG_STATIC=ON -DPNG_FRAMEWORK=OFF \
    -DPNG_TESTS=OFF -DPNG_TOOLS=OFF \
    -DZLIB_LIBRARY="$SDKROOT/usr/lib/libz.tbd" \
    -DZLIB_INCLUDE_DIR="$SDKROOT/usr/include"
  cmake --build "$build"
  cmake --install "$build"
}

build_graphite2() {
  local build="$BUILD_ROOT/graphite2"
  rm -rf "$build"
  cmake_common \
    -S "$SOURCES/graphite2-1.3.15" -B "$build" \
    -DBUILD_TESTING=OFF \
    -DGRAPHITE2_NFILEFACE=ON \
    -DGRAPHITE2_NTRACING=ON \
    -DGRAPHITE2_TELEMETRY=OFF
  cmake --build "$build"
  cmake --install "$build"
}

build_freetype() {
  local build="$BUILD_ROOT/freetype"
  rm -rf "$build"
  cmake_common \
    -S "$SOURCES/freetype-2.14.3" -B "$build" \
    -DFT_DISABLE_BZIP2=ON \
    -DFT_DISABLE_BROTLI=ON \
    -DFT_DISABLE_HARFBUZZ=ON \
    -DFT_DISABLE_PNG=OFF \
    -DFT_REQUIRE_PNG=ON \
    -DFT_DISABLE_ZLIB=OFF \
    -DFT_REQUIRE_ZLIB=ON \
    -DZLIB_LIBRARY="$SDKROOT/usr/lib/libz.tbd" \
    -DZLIB_INCLUDE_DIR="$SDKROOT/usr/include" \
    -DPNG_LIBRARY="$PREFIX/lib/libpng16.a" \
    -DPNG_PNG_INCLUDE_DIR="$PREFIX/include/libpng16"
  cmake --build "$build"
  cmake --install "$build"
}

build_fontconfig() {
  local build="$BUILD_ROOT/fontconfig"
  rm -rf "$build"
  PKG_CONFIG_ALLOW_CROSS=1 \
  PKG_CONFIG_LIBDIR="$PREFIX/lib/pkgconfig:$PREFIX/share/pkgconfig" \
  "$MESON" setup "$build" "$SOURCES/fontconfig-2.18.2" \
    --cross-file "$MESON_CROSS" \
    --prefix "$PREFIX" --libdir lib --buildtype release \
    --default-library static \
    -Dtools=disabled -Dtests=disabled -Dtests-external-fonts=disabled \
    -Ddoc=disabled -Dnls=disabled -Dcache-build=disabled \
    -Diconv=disabled -Dxml-backend=expat \
    -Ddefault-fonts-dirs=[] -Dadditional-fonts-dirs=[] \
    -Dcache-dir=/tmp/foqos-tectonic-fontconfig-cache
  PKG_CONFIG_ALLOW_CROSS=1 \
  PKG_CONFIG_LIBDIR="$PREFIX/lib/pkgconfig:$PREFIX/share/pkgconfig" \
  "$MESON" compile -C "$build"
  PKG_CONFIG_ALLOW_CROSS=1 \
  PKG_CONFIG_LIBDIR="$PREFIX/lib/pkgconfig:$PREFIX/share/pkgconfig" \
  "$MESON" install -C "$build"
}

verify_archives() {
  for archive in \
    "$PREFIX/lib/libpng16.a" \
    "$PREFIX/lib/libfreetype.a" \
    "$PREFIX/lib/libgraphite2.a" \
    "$PREFIX/lib/libfontconfig.a"; do
    test -s "$archive"
    xcrun lipo -info "$archive"
  done
}

build_target() {
  target_settings "$1"
  echo "==> Building Apple dependencies for $1 ($RUST_TARGET)"
  write_toolchain_files
  build_libpng
  build_graphite2
  build_freetype
  build_fontconfig
  verify_archives
}

if [[ "$target" == all ]]; then
  build_target ios-device
  build_target ios-simulator
  build_target macos-arm64
else
  build_target "$target"
fi
