#!/usr/bin/env bash
# Smoke-tests a built binary on its own OS: version and configuration, then
# every fixture decoded with the argument shapes Spektra uses (analysis f32le,
# audition s16le, downmix, resample, seek and trim, sample-rate probe), with Spektra's runtime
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
trap 'rm -f "$ERR" "$ERR.status"' EXIT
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
    probe=$("$FF" -hide_banner -nostdin -codec_whitelist "$DECODERS" -i "$f" 2>&1 | tr -d '\r' || true)
    check "$name sample-rate probe" 'grep -qE "Audio: .*, [0-9]+ Hz" <<<"$probe"'
done

[ $fail -eq 0 ] && echo "smoke: all checks passed" || { echo "smoke: failures above"; exit 1; }
