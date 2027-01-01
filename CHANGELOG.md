# Changelog

## n9.1-spektra.2
### Added
- FFmpeg's own `aac` encoder and the `mp4` muxer, so Spektra can convert lossless
  tracks for playing on a phone. The smoke test converts every fixture.

## n9.1-spektra.1
### Changed
- Forked from acoustid/ffmpeg-build as Spektra's FFmpeg build.
- FFmpeg 9.1, pinned by version and source SHA-256 (`.tar.xz`, signature checked).
- Configured with `--disable-everything` plus the components in `components.json`,
  which the configure line is generated from.
- Platforms: linux-x64, win32-x64, darwin-arm64 and darwin-x64 (macOS 13.0+).
- Releases publish plain binaries, the upstream source, `components.json`,
  `BUILD_INFO` and `SHA256SUMS`, on `n<version>-spektra.<build>` tags.

### Added
- Smoke test over synthetic fixtures on every platform's own OS, and a linkage check.
- Weekly upstream-tag watcher.

### Removed
- The `encode` variant and LAME, `ffprobe`, and the i686, arm64 Linux and armhf targets.

Earlier history: [acoustid/ffmpeg-build](https://github.com/acoustid/ffmpeg-build/blob/main/CHANGELOG.md).
