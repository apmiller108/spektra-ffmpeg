spektra-ffmpeg
==============

The FFmpeg binary that ships inside [Spektra](https://github.com/apmiller108/spektra),
and the scripts that build it. **This repository is Spektra's LGPL source offer:**
anyone who has a Spektra build can get the exact FFmpeg source and build scripts
for the binary inside it from this repository's releases.

What the binary is
------------------

- **FFmpeg 9.1** (`common.sh` pins the version and the source tarball's SHA-256),
  unmodified upstream source.
- **Audio only.** It decodes audio, and encodes AAC for playing on a phone.
  Configured with `--disable-everything`; only the components in
  [`components.json`](components.json) are enabled: the audio decoders, demuxers
  and parsers Spektra needs, the `pcm_s16le`/`pcm_f32le` encoders and muxers,
  FFmpeg's own `aac` encoder and the `mp4` muxer, a few audio filters,
  and the `file` and `pipe` protocols. No network, no video, no external
  libraries.
- **LGPL-2.1-or-later.** Never configured with `--enable-gpl`,
  `--enable-version3` or `--enable-nonfree`; `scripts/configure-flags.py`
  refuses to produce such a line.
- **Platforms:** `linux-x64` (built on Ubuntu 22.04, links only libc and libm),
  `win32-x64` (cross-compiled with mingw-w64), `darwin-arm64` and `darwin-x64`
  (macOS 13.0 and newer).

Releases
--------

Tags are `n<ffmpeg-version>-spektra.<build>`, for example `n9.1-spektra.1`; a
rebuild of the same FFmpeg version (new component list or toolchain) bumps
`<build>`. Each release carries:

| Asset | What it is |
|---|---|
| `ffmpeg-<platform>-<arch>[.exe]` | The binary, one per platform |
| `ffmpeg-<version>.tar.xz` | The exact upstream source it was built from |
| `components.json` | The enabled components |
| `BUILD_INFO` | Per platform: configure line, compiler, runner and this repo's commit |
| `SHA256SUMS` | Checksums of all of the above |

Spektra pins one release (tag and checksums) in its `build/ffmpeg/manifest.json`
and downloads it at install time; it never compiles FFmpeg.

Building locally
----------------

Needs `nasm`, `python3`, a C compiler and, for Windows, `mingw-w64`.

```sh
./build-linux.sh                    # artifacts/linux-x64/ffmpeg
./build-windows.sh                  # artifacts/win32-x64/ffmpeg.exe
ARCH=arm64 ./build-macos.sh         # artifacts/darwin-arm64/ffmpeg
ARCH=x86_64 ./build-macos.sh        # artifacts/darwin-x64/ffmpeg
scripts/smoke.sh artifacts/linux-x64/ffmpeg
```

`scripts/smoke.sh` decodes every file in `fixtures/` (synthetic 1 s tones; see
`scripts/make-fixtures.sh`) with the argument shapes Spektra uses, converts
each one to AAC in MP4, and expects the MACE6 fixture to be refused.
CI runs it on each platform's own OS.

Updating FFmpeg
---------------

A weekly workflow opens an issue when upstream tags a newer release on the
pinned line. To bump:

1. Download the new tarball and its `.asc`, and verify the signature against
   the FFmpeg release key (`FCF9 86EA 15E6 E293 A564 4F10 B432 2F04 D676 58D8`).
2. Set `FFMPEG_VERSION` and `FFMPEG_SHA256` in `common.sh`; open a PR and let CI
   build and smoke-test all four platforms.
3. Merge, then push the tag `n<version>-spektra.1`. The workflow publishes the
   release.
4. In Spektra, update `build/ffmpeg/manifest.json` to the new tag and checksums.

Credits and licences
--------------------

The build scripts started as a fork of
[acoustid/ffmpeg-build](https://github.com/acoustid/ffmpeg-build) by Lukas
Lalinsky. They're under the MIT licence in [`LICENSE`](LICENSE), as are the
changes made here. FFmpeg itself is licensed under the LGPL 2.1 or later in this
configuration; its licence texts are in the source tarball attached to every
release (`COPYING.LGPLv2.1`, `LICENSE.md`).
