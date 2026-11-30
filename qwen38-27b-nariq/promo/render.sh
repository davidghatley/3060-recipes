#!/usr/bin/env bash
# Re-render the Qwen3.8-27B NariQ promo from ../promo-data.json: data, stills, review frames, video, lint.
#   ./render.sh stills    data + the thread stills + lint (seconds)
#   ./render.sh frames    one frame per plate in each theme and ratio, for review + lint
#   ./render.sh video     the four cuts (16:9 and 9:16, light and dark) with the music bed
#   ./render.sh           all of the above
# CPU only: Chromium with SwiftShader (--gl=swangle), niced, 2 frames at a time (CONC=; another promo render may share the box), so a GPU job elsewhere is not disturbed.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
what=${1:-all}
N=qwen38-27b-nariq
R=(--public-dir=public --browser-executable=/usr/bin/chromium --gl=swangle --log=error)
REM="nice -n 19 node_modules/.bin/remotion"
LINT=$HOME/Projects/secret-sauce/tools/lint/sauce-lint.mjs

export TMPDIR=${TMPDIR:-/mnt/scratch/tmp-qwen38-27b-nariq/promo}; mkdir -p "$TMPDIR"
python3 -I tools/prep.py
mkdir -p out/stills out/frames out/video/silent

if [ "$what" = all ] || [ "$what" = stills ]; then
  # the six thread stills: results, flags and poster, each light and dark
  for k in Results Flags Poster; do
    lk=$(echo $k | tr A-Z a-z)
    $REM still src/index.ts ${k}Light "out/$N-$lk-light.png" "${R[@]}"
    $REM still src/index.ts ${k}Dark  "out/$N-$lk-dark.png"  "${R[@]}"
  done
  # results and poster are social cards (sun + cobalt); the flags card is a plate (cobalt + vermilion, docs pair)
  [ -f "$LINT" ] && { node "$LINT" out/$N-results-*.png out/$N-poster-*.png --surface social --quiet || echo "lint: see above"; }
  [ -f "$LINT" ] && { node "$LINT" out/$N-flags-*.png --surface docs --quiet || echo "lint: see above"; }
fi

if [ "$what" = all ] || [ "$what" = frames ]; then
  # one frame per plate once everything has entered (seconds -> frames at 60 fps), plus the dh card
  for comp in NqLight NqDark NqLightV NqDarkV; do
    for f in 230 400 700 940 1200 1440 1640; do
      $REM still src/index.ts $comp "out/frames/$comp-$f.png" --frame=$f "${R[@]}"
    done
  done
  [ -f "$LINT" ] && { node "$LINT" out/frames/*.png --surface docs --quiet || echo "lint: see above"; }
fi

if [ "$what" = all ] || [ "$what" = video ]; then
  # music: the Flint 30 s bed (public/audio/bed.m4a, 117.5 BPM, sound ends at 23.86 s) unchanged; plates cut on its bars
  for comp in NqLight NqDark NqLightV NqDarkV; do
    th=$(case $comp in *Dark*) echo dark;; *) echo light;; esac)
    ar=$(case $comp in *V) echo 9x16;; *) echo 16x9;; esac)
    s="out/video/silent/$N-video-$th-$ar-silent.mp4"
    $REM render src/index.ts $comp "$s" "${R[@]}" --concurrency=${CONC:-2} --codec=h264 --crf=16 --pixel-format=yuv420p
    ffmpeg -loglevel error -y -i "$s" -i public/audio/bed.m4a -map 0:v -map 1:a \
      -c:v copy -c:a aac -b:a 256k -movflags +faststart -shortest "out/$N-video-$th-$ar.mp4"
  done
  ls -l out/$N-video-*.mp4
fi

python3 -I -c "import json; d=json.load(open('src/data.json')); print('status:', d['status'], '| problems:', '; '.join(d['problems']) or 'none')"
