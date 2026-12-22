#!/usr/bin/env bash
# Linux x64 build. Run on ubuntu-22.04 (glibc 2.35, the AppImage's baseline).
set -euo pipefail
cd "$(dirname "$0")"
source common.sh
fetch_source

OUTPUT_DIR=artifacts/linux-x64
EXE=
CC_VERSION_CMD="gcc --version"
build_ffmpeg
