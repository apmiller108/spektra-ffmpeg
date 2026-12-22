#!/usr/bin/env bash
# macOS build for ARCH=arm64 or ARCH=x86_64, on a macos-15 runner. Both target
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
FFMPEG_CONFIGURE_FLAGS+=(
    --cc=/usr/bin/clang
    --enable-cross-compile
    --target-os=darwin
    --arch="$ARCH"
    --extra-cflags="$TARGET_FLAGS"
    --extra-ldflags="$TARGET_FLAGS"
    --enable-runtime-cpudetect
    # --disable-autodetect still leaves VideoToolbox linked (CoreFoundation,
    # CoreVideo, CoreMedia); an audio-only build needs none of Apple's media frameworks.
    --disable-videotoolbox
    --disable-audiotoolbox
    --disable-avfoundation
    --disable-coreimage
    --disable-appkit
    --disable-securetransport
)
OUTPUT_DIR=artifacts/darwin-$NODE_ARCH
EXE=
CC_VERSION_CMD="/usr/bin/clang --version"
build_ffmpeg
