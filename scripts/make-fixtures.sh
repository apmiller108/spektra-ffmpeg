#!/usr/bin/env bash
# Regenerates fixtures/ with a full system FFmpeg (one with libopus,
# libmp3lame and the image encoders). The fixtures are committed; this script
# only documents how they were made. Each is a 1 s synthetic tone, so nothing
# in them is anyone's recording.
set -euo pipefail
cd "$(dirname "$0")/.."
FF=${FF:-ffmpeg}
OUT=fixtures
SRC=(-f lavfi -i "sine=frequency=440:sample_rate=44100:duration=1" -f lavfi -i "sine=frequency=660:sample_rate=44100:duration=1" -filter_complex "[0][1]amerge=inputs=2")
ART=(-f lavfi -i "testsrc=size=64x64:rate=1:duration=1")
# With cover art, the mixed tone needs a label so it can be mapped next to the picture.
SRC_ART=("${SRC[@]:0:8}" -filter_complex "[0][1]amerge=inputs=2[a]" "${ART[@]}")
ff() { "$FF" -hide_banner -loglevel error -y "$@"; }

mkdir -p "$OUT"
ff "${SRC[@]}" -c:a pcm_s16le "$OUT/pcm_s16le.wav"
ff "${SRC[@]}" -c:a pcm_f32le "$OUT/pcm_f32le.wav"
ff "${SRC[@]}" -c:a adpcm_ms "$OUT/adpcm_ms.wav"
ff "${SRC[@]}" -c:a pcm_s16le -rf64 never -f w64 "$OUT/pcm_s16le.w64"
ff "${SRC[@]}" -c:a pcm_s24be "$OUT/pcm_s24be.aiff"
ff "${SRC[@]}" -c:a adpcm_ima_qt "$OUT/adpcm_ima_qt.aifc"
ff "${SRC[@]}" -c:a alac "$OUT/alac.caf"
ff "${SRC[@]}" -c:a alac "$OUT/alac.m4a"
ff "${SRC[@]}" -c:a aac -b:a 96k "$OUT/aac.m4a"
ff "${SRC[@]}" -c:a aac -b:a 96k -f adts "$OUT/aac.aac"
ff "${SRC[@]}" -c:a aac -b:a 96k "$OUT/aac.mka"
ff "${SRC[@]}" -c:a libmp3lame -b:a 96k "$OUT/mp3.mp3"
ff "${SRC_ART[@]}" -map "[a]" -map 2:v -c:a libmp3lame -b:a 96k -c:v mjpeg -frames:v 1 \
    -id3v2_version 3 -metadata:s:v comment="Cover (front)" "$OUT/mp3_jpeg_art.mp3"
ff "${SRC[@]}" -c:a mp2 -b:a 128k "$OUT/mp2.mp2"
ff "${SRC[@]}" -c:a flac "$OUT/flac.flac"
ff "${SRC_ART[@]}" -map "[a]" -map 2:v -c:a flac -c:v png -frames:v 1 -disposition:v attached_pic \
    "$OUT/flac_png_art.flac"
ff "${SRC[@]}" -c:a flac "$OUT/flac.ogg"
ff "${SRC[@]}" -c:a vorbis -strict experimental "$OUT/vorbis.ogg"
ff "${SRC[@]}" -ar 48000 -c:a libopus -b:a 64k "$OUT/opus.opus"
ff "${SRC[@]}" -ar 48000 -c:a libopus -b:a 64k "$OUT/opus.mka"
ff "${SRC[@]}" -c:a wavpack "$OUT/wavpack.wv"
ff "${SRC[@]}" -c:a tta "$OUT/tta.tta"
ff "${SRC[@]}" -c:a wmav2 -b:a 96k "$OUT/wmav2.wma"
ff "${SRC[@]}" -c:a ac3 -b:a 96k "$OUT/ac3.ac3"
ff "${SRC[@]}" -c:a eac3 -b:a 96k "$OUT/eac3.eac3"

# No MACE encoder exists, so the MACE6 fixture is the IMA4 AIFF-C with its COMM
# compression type patched to MAC6. The build has no mace6 decoder, and the
# smoke test expects this file to fail.
python3 - "$OUT/adpcm_ima_qt.aifc" "$OUT/mace6_must_fail.aifc" <<'PY'
import sys
data = bytearray(open(sys.argv[1], "rb").read())
comm = data.index(b"COMM")
at = data.index(b"ima4", comm)
data[at:at + 4] = b"MAC6"
open(sys.argv[2], "wb").write(data)
PY
