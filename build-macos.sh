#!/usr/bin/env bash
# macOS build for ARCH=arm64 (on macos-26) or ARCH=x86_64 (on macos-15-intel). Both target
# macOS 13.0, Spektra's minimumSystemVersion.
set -euo pipefail
cd "$(dirname "$0")"
source common.sh
fetch_source

: "${ARCH?set ARCH to arm64 or x86_64}"
case $ARCH in
    arm64) NODE_ARCH=arm64 ;;
    x86_64) NODE_ARCH=x64 ;;
    *) echo "Unknown ARCH: $ARCH" >&2; exit 1 ;;
esac

TARGET_FLAGS="-arch $ARCH -mmacosx-version-min=13.0"
# configure always links CoreFoundation, CoreMedia and CoreVideo into libavutil
# when their headers exist (no flag turns that off). Nothing audio-only calls
# them, so let the linker drop unused dylibs; check-linkage.sh fails if any stay.
LINK_FLAGS="$TARGET_FLAGS -Wl,-dead_strip_dylibs"
FFMPEG_CONFIGURE_FLAGS+=(
    --cc=/usr/bin/clang
    --enable-cross-compile
    --target-os=darwin
    --arch="$ARCH"
    --extra-cflags="$TARGET_FLAGS"
    --extra-ldflags="$LINK_FLAGS"
    --enable-runtime-cpudetect
)
OUTPUT_DIR=artifacts/darwin-$NODE_ARCH
EXE=
CC_VERSION_CMD="/usr/bin/clang --version"
build_ffmpeg
