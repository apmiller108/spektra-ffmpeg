#!/usr/bin/env python3
"""Print FFmpeg's configure flags for components.json, one per line.

Everything is disabled first; only the listed components are enabled.
Refuses to print a line that would enable GPL or nonfree code.
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
KINDS = {
    "decoders": "decoder",
    "demuxers": "demuxer",
    "parsers": "parser",
    "encoders": "encoder",
    "muxers": "muxer",
    "filters": "filter",
    "protocols": "protocol",
}
BASE = [
    "--disable-everything",
    "--disable-autodetect",
    "--disable-network",
    "--disable-doc",
    "--disable-debug",
    "--disable-programs",
    "--enable-ffmpeg",
    "--disable-avdevice",
    "--disable-swscale",
    "--enable-static",
    "--disable-shared",
    "--enable-pic",
]


def flags(components):
    unknown = set(components) - set(KINDS) - {"$comment"}
    if unknown:
        sys.exit(f"components.json: unknown kinds {sorted(unknown)}")
    out = list(BASE)
    for kind, flag in KINDS.items():
        names = components.get(kind, [])
        if len(names) != len(set(names)):
            sys.exit(f"components.json: duplicate {kind}")
        out += [f"--enable-{flag}={name}" for name in names]
    banned = [f for f in out if f.startswith(("--enable-gpl", "--enable-nonfree", "--enable-version3"))]
    if banned:
        sys.exit(f"refusing non-LGPL-2.1 flags: {banned}")
    return out


if __name__ == "__main__":
    path = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "components.json"
    print("\n".join(flags(json.loads(path.read_text()))))
