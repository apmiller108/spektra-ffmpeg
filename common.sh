#!/usr/bin/env bash
# Shared by the platform build scripts. Source it after `cd` to the repo root.

# The FFmpeg pin. Bump both together; the SHA-256 is of the upstream release
# tarball, whose signature was checked against the FFmpeg release key
# (FCF9 86EA 15E6 E293 A564 4F10 B432 2F04 D676 58D8) when the pin was set.
FFMPEG_VERSION=9.1
FFMPEG_SHA256=1a4d394ae63d190a526cd052eb4415c156b5c5e2df37efab41a7de0b8fde2433
FFMPEG_TARBALL=ffmpeg-$FFMPEG_VERSION.tar.xz
FFMPEG_TARBALL_URL=https://ffmpeg.org/releases/$FFMPEG_TARBALL

sha256_of() {
    if command -v sha256sum >/dev/null; then sha256sum "$1" | cut -d' ' -f1
    else shasum -a 256 "$1" | cut -d' ' -f1; fi
}

# Downloads the pinned tarball once and refuses one that doesn't match the pin.
fetch_source() {
    if [ ! -e "$FFMPEG_TARBALL" ]; then
        curl -fsSL -o "$FFMPEG_TARBALL.part" "$FFMPEG_TARBALL_URL"
        mv "$FFMPEG_TARBALL.part" "$FFMPEG_TARBALL"
    fi
    local actual
    actual=$(sha256_of "$FFMPEG_TARBALL")
    if [ "$actual" != "$FFMPEG_SHA256" ]; then
        echo "$FFMPEG_TARBALL: SHA-256 $actual, expected $FFMPEG_SHA256" >&2
        rm -f "$FFMPEG_TARBALL"
        exit 1
    fi
}

# Configure flags come from components.json; see scripts/configure-flags.py.
FFMPEG_CONFIGURE_FLAGS=()
while IFS= read -r flag; do FFMPEG_CONFIGURE_FLAGS+=("$flag"); done \
    < <(python3 scripts/configure-flags.py)

# Unpacks, configures, builds and copies the binary to $OUTPUT_DIR, then writes
# BUILD_INFO next to it. Callers add their platform flags to
# FFMPEG_CONFIGURE_FLAGS and set OUTPUT_DIR, EXE and CC_VERSION_CMD first.
build_ffmpeg() {
    local base_dir
    base_dir=$(pwd)
    # Global, so the EXIT trap still sees it after this function returns.
    BUILD_DIR=$(mktemp -d "$base_dir/build.XXXXXXXX")
    trap 'rm -rf "$BUILD_DIR"' EXIT

    (
        cd "$BUILD_DIR"
        tar --strip-components=1 -xf "$base_dir/$FFMPEG_TARBALL"
        ./configure "${FFMPEG_CONFIGURE_FLAGS[@]}" || { cat ffbuild/config.log; exit 1; }
        make -j"${JOBS:-4}"
    )

    mkdir -p "$OUTPUT_DIR"
    cp "$BUILD_DIR/ffmpeg$EXE" "$OUTPUT_DIR/"
    {
        echo "ffmpeg_version: $FFMPEG_VERSION"
        echo "source: $FFMPEG_TARBALL_URL"
        echo "source_sha256: $FFMPEG_SHA256"
        echo "build_repo_commit: $(git rev-parse HEAD 2>/dev/null || echo unknown)"
        echo "runner: ${ImageOS:-local} ${ImageVersion:-}"
        echo "compiler: $($CC_VERSION_CMD 2>&1 | head -1)"
        echo "configure: $(printf '%q ' "${FFMPEG_CONFIGURE_FLAGS[@]}")"
    } > "$OUTPUT_DIR/BUILD_INFO"
}
