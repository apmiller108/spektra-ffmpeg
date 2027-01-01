#!/usr/bin/env bash
# Smoke-tests a built binary on its own OS: version and configuration, then
# every fixture decoded with the argument shapes Spektra uses (analysis f32le,
# audition s16le, downmix, resample, seek and trim, sample-rate probe) and converted
# to AAC in MP4 as Spektra does for the phone, with Spektra's runtime
# -codec_whitelist. The MACE6 fixture must fail.
#   scripts/smoke.sh artifacts/linux-x64/ffmpeg
set -euo pipefail
cd "$(dirname "$0")/.."
source common.sh >/dev/null
FF=${1:?usage: smoke.sh <ffmpeg binary>}
PY=$(command -v python3 || command -v python)
DECODERS=$("$PY" -c 'import json; print(",".join(json.load(open("components.json"))["decoders"]))')
fail=0
check() { if eval "$2"; then echo "ok    $1"; else echo "FAIL  $1"; fail=1; fi; }

version=$("$FF" -hide_banner -version | head -1 | tr -d '\r')
check "version is $FFMPEG_VERSION ($version)" '[[ "$version" == "ffmpeg version $FFMPEG_VERSION "* ]]'

buildconf=$("$FF" -hide_banner -buildconf | tr -d '\r')
check "configured with --disable-everything" '[[ "$buildconf" == *--disable-everything* ]]'
check "no GPL, version3 or nonfree" '! grep -qE -- "--enable-(gpl|version3|nonfree)" <<<"$buildconf"'

protocols=$("$FF" -hide_banner -protocols | tr -d '\r' | grep -vE '^(Supported file protocols:|Input:|Output:)$' | sed 's/^ *//' | sort -u | tr '\n' ' ')
check "protocols are file and pipe only ($protocols)" '[ "$protocols" = "file pipe " ]'

ERR=$(mktemp)
# Relative, so the Windows binary gets a path it understands.
OUT=smoke-out
mkdir -p "$OUT"
trap 'rm -f "$ERR" "$ERR.status"; rm -f "$OUT/phone.mp4"; rmdir "$OUT" 2>/dev/null || true' EXIT
decode() { # <args before -i> -- <file> <args after -i>: fails on an error or no output
    local pre=()  # expanded as ${pre[@]+…}: macOS bash 3.2 calls an empty array unbound under set -u
    while [ "$1" != -- ]; do pre+=("$1"); shift; done; shift
    local file=$1; shift
    local bytes status
    bytes=$( { "$FF" -hide_banner -nostdin -loglevel error -codec_whitelist "$DECODERS" ${pre[@]+"${pre[@]}"} -i "$file" "$@" pipe:1 2>"$ERR"; echo $? > "$ERR.status"; } | wc -c | tr -d ' ')
    status=$(cat "$ERR.status")
    if [ "$status" -ne 0 ] || [ "$bytes" -eq 0 ]; then
        echo "      exit $status, $bytes bytes; stderr: $(head -c 400 "$ERR" | tr '\n' ' ')"
        return 1
    fi
}

convert() { # <file> <mp4>: fails on an error, or if the MP4 isn't what the phone needs
    if ! "$FF" -hide_banner -nostdin -y -loglevel error -codec_whitelist "$DECODERS" -i "$1" \
        -map 0:a:0 -vn -map_metadata -1 -map_chapters -1 \
        -af 'aformat=sample_rates=44100|48000:channel_layouts=stereo' \
        -c:a aac -b:a 256k -movflags +faststart -f mp4 "$2" 2>"$ERR"; then
        echo "      stderr: $(head -c 400 "$ERR" | tr '\n' ' ')"
        return 1
    fi
    local info rate bytes
    info=$("$FF" -hide_banner -nostdin -codec_whitelist "$DECODERS" -i "$2" 2>&1 | tr -d '\r' | sed -n '/Audio:/p' || true)
    if ! grep -qE 'Audio: aac \(LC\).*, (44100|48000) Hz, stereo' <<<"$info"; then
        echo "      unexpected stream: $info"
        return 1
    fi
    # Every fixture is about 1 s long, so the MP4 must decode back to about 1 s.
    rate=$(sed -E 's/.*, ([0-9]+) Hz.*/\1/' <<<"$info")
    bytes=$("$FF" -hide_banner -nostdin -loglevel error -codec_whitelist "$DECODERS" -i "$2" -f s16le -c:a pcm_s16le pipe:1 | wc -c | tr -d ' ')
    if [ "$bytes" -lt $((rate * 4 * 95 / 100)) ] || [ "$bytes" -gt $((rate * 4 * 110 / 100)) ]; then
        echo "      decodes back to $bytes bytes at $rate Hz"
        return 1
    fi
    # The index (moov) comes before the audio (mdat), so playback can start at once.
    "$PY" -c 'import sys; d = open(sys.argv[1], "rb").read(); sys.exit(not 0 < d.find(b"moov") < d.find(b"mdat"))' "$2" \
        || { echo "      moov isn't before mdat"; return 1; }
}

for f in fixtures/*; do
    name=$(basename "$f")
    case $name in
        mace6_*)
            check "$name is refused" '! "$FF" -hide_banner -nostdin -loglevel error -codec_whitelist "$DECODERS" -i "$f" -f f32le - >/dev/null 2>&1'
            continue ;;
    esac
    # Analysis, CLAP and the RMS envelope: f32le, no -vn, seek and trim after -i.
    check "$name analysis: f32le mono 22.05 kHz" 'decode -- "$f" -f f32le -ac 1 -ar 22050'
    check "$name analysis: seek 0.2 s, trim 0.5 s" 'decode -- "$f" -ss 0.2 -t 0.5 -f f32le -ac 1 -ar 22050'
    # Audition: s16le, input seek, first audio stream only.
    check "$name audition: s16le stereo 44.1 kHz" 'decode -ss 0.2 -- "$f" -vn -map 0:a:0 -ar 44100 -ac 2 -f s16le -c:a pcm_s16le'
    check "$name phone: AAC in MP4" 'convert "$f" "$OUT/phone.mp4"'
    probe=$("$FF" -hide_banner -nostdin -codec_whitelist "$DECODERS" -i "$f" 2>&1 | tr -d '\r' || true)
    check "$name sample-rate probe" 'grep -qE "Audio: .*, [0-9]+ Hz" <<<"$probe"'
done

[ $fail -eq 0 ] && echo "smoke: all checks passed" || { echo "smoke: failures above"; exit 1; }
