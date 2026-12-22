#!/usr/bin/env bash
# Windows x64 build, cross-compiled with mingw-w64 on Ubuntu.
set -euo pipefail
cd "$(dirname "$0")"
source common.sh
fetch_source

FFMPEG_CONFIGURE_FLAGS+=(
    --target-os=mingw32
    --arch=x86_64
    --cross-prefix=x86_64-w64-mingw32-
    --extra-ldflags='-static -static-libgcc'
)
OUTPUT_DIR=artifacts/win32-x64
EXE=.exe
CC_VERSION_CMD="x86_64-w64-mingw32-gcc --version"
build_ffmpeg
