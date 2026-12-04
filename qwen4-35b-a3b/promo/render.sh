#!/usr/bin/env bash
# Re-render the Qwen4-35B-A3B promo from ../promo-data.json: data, stills, review frames, video, lint.
#   ./render.sh stills    data + the thread stills + lint (seconds)
#   ./render.sh frames    one frame per plate in each theme and ratio, for review + lint
#   ./render.sh video     the four cuts (16:9 and 9:16, light and dark) with the music bed
#   ./render.sh           all of the above
# CPU only: Chromium with SwiftShader (--gl=swangle), niced, 4 frames at a time (CONC=), so a GPU job elsewhere is not disturbed.
# Exits non-zero on a lint error or if prep does not call the set measured.
set -euo pipefail
export TMPDIR=${TMPDIR:-/mnt/scratch/tmp/promo-qwen4}; mkdir -p "$TMPDIR"
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
what=${1:-all}
N=qwen4-35b-a3b
R=(--public-dir=public --browser-executable=/usr/bin/chromium --gl=swangle --log=error)
REM="nice -n 19 node_modules/.bin/remotion"
LINT=$HOME/Projects/secret-sauce/tools/lint/sauce-lint.mjs
COMPS=${COMPS:-"QwLight QwDark QwLightV QwDarkV"}   # COMPS=QwDark ./render.sh video renders one cut
# the last frame before each cut (60 fps), everything entered: plates 01-07, then the dh card
FRAMESET="240 424 668 914 1098 1282 1466 1640"

case $what in all|stills|frames|video) ;; *) echo "usage: ./render.sh [stills|frames|video]" >&2; exit 2;; esac
[ -f "$LINT" ] || { echo "lint: sauce-lint not found at $LINT" >&2; exit 1; }
rc=0

python3 -I tools/prep.py
mkdir -p out/frames out/video/silent

if [ "$what" = all ] || [ "$what" = stills ]; then
  # the six thread stills: results, flags and poster, each light and dark
  for k in Results Flags Poster; do
    lk=$(echo $k | tr A-Z a-z)
    $REM still src/index.ts ${k}Light "out/$N-$lk-light.png" "${R[@]}"
    $REM still src/index.ts ${k}Dark  "out/$N-$lk-dark.png"  "${R[@]}"
  done
  # results and poster are social cards (sun + cobalt); the flags card is a plate (cobalt + vermilion, docs pair)
  node "$LINT" out/$N-results-*.png out/$N-poster-*.png --surface social --quiet || rc=1
  node "$LINT" out/$N-flags-*.png --surface docs --quiet || rc=1
fi

if [ "$what" = all ] || [ "$what" = frames ]; then
  for comp in $COMPS; do
    for f in $FRAMESET; do
      $REM still src/index.ts $comp "out/frames/$comp-$f.png" --frame=$f "${R[@]}"
    done
  done
  node "$LINT" out/frames/*.png --surface docs --quiet || rc=1
fi

if [ "$what" = all ] || [ "$what" = video ]; then
  # music: the Flint 30 s bed (public/audio/bed.m4a, 117.5 BPM, sound ends at 23.86 s) unchanged; plates cut on its bars
  for comp in $COMPS; do
    th=$(case $comp in *Dark*) echo dark;; *) echo light;; esac)
    ar=$(case $comp in *V) echo 9x16;; *) echo 16x9;; esac)
    s="out/video/silent/$N-video-$th-$ar-silent.mp4"
    $REM render src/index.ts $comp "$s" "${R[@]}" --concurrency=${CONC:-4} --codec=h264 --crf=16 --pixel-format=yuv420p
    ffmpeg -loglevel error -y -i "$s" -i public/audio/bed.m4a -map 0:v -map 1:a \
      -c:v copy -c:a aac -b:a 256k -movflags +faststart -shortest "out/$N-video-$th-$ar.mp4"
  done
  ls -l out/$N-video-*.mp4
fi

python3 -I -c "
import json, sys
d = json.load(open('src/data.json'))
print('status:', d['status'], '| problems:', '; '.join(d['problems']) or 'none')
sys.exit(0 if d['status'] == 'measured' else 1)" || rc=1
exit $rc
