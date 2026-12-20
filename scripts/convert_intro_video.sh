#!/usr/bin/env bash
set -euo pipefail

# Compress and transcode any oversized intro video (.mp4/.mov/.webm)
# into a compact Godot 4 native Ogg Theora (.ogv) asset (~1.5-2.5 MB for 10s).
#
# Usage:
#   ./scripts/convert_intro_video.sh /path/to/raw_intro.mp4 [assets/video/intro.ogv]

INPUT="${1:?Usage: $0 <input_video> [output_ogv]}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT="${2:-${REPO_ROOT}/assets/video/intro.ogv}"

if ! command -v ffmpeg >/dev/null 2>&1; then
  echo "ffmpeg is required (install via: sudo apt-get install -y ffmpeg)" >&2
  exit 1
fi

mkdir -p "$(dirname "${OUTPUT}")"

ffmpeg -y -i "${INPUT}" \
  -vf "scale='min(1280,iw)':-2:flags=lanczos,fps=30" \
  -c:v libtheora -q:v 6 \
  -c:a libvorbis -q:a 4 -ar 44100 \
  "${OUTPUT}"

ls -lh "${OUTPUT}"
echo "Converted intro video ready at: ${OUTPUT}"
