#!/usr/bin/env bash
# Re-render the Qwen4-35B-A3B promo stills from ../promo-data.json: data, six stills, lint.
#   ./render.sh [stills]    data + the thread stills + lint (seconds)
# This package has stills and copy only: there are no video compositions.
# CPU only: Chromium with SwiftShader (--gl=swangle), niced, so a GPU job elsewhere is not disturbed.
set -euo pipefail
export TMPDIR=${TMPDIR:-/mnt/scratch/tmp/promo-qwen4}; mkdir -p "$TMPDIR"
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
what=${1:-stills}
N=qwen4-35b-a3b
R=(--public-dir=public --browser-executable=/usr/bin/chromium --gl=swangle --log=error)
REM="nice -n 19 node_modules/.bin/remotion"
LINT=$HOME/Projects/secret-sauce/tools/lint/sauce-lint.mjs

case $what in stills|all) ;; *) echo "usage: ./render.sh [stills]   (this package has no video)" >&2; exit 2;; esac

python3 -I tools/prep.py
mkdir -p out

# the six thread stills: results, flags and poster, each light and dark
for k in Results Flags Poster; do
  lk=$(echo $k | tr A-Z a-z)
  $REM still src/index.ts ${k}Light "out/$N-$lk-light.png" "${R[@]}"
  $REM still src/index.ts ${k}Dark  "out/$N-$lk-dark.png"  "${R[@]}"
done

# results and poster are social cards (sun + cobalt); the flags card is a plate (cobalt + vermilion, docs pair).
# A lint error fails the script.
rc=0
if [ -f "$LINT" ]; then
  node "$LINT" out/$N-results-*.png out/$N-poster-*.png --surface social --quiet || rc=1
  node "$LINT" out/$N-flags-*.png --surface docs --quiet || rc=1
else
  echo "lint: sauce-lint not found at $LINT" >&2; rc=1
fi

python3 -I -c "
import json, sys
d = json.load(open('src/data.json'))
print('status:', d['status'], '| problems:', '; '.join(d['problems']) or 'none')
sys.exit(0 if d['status'] == 'measured' else 1)" || rc=1
exit $rc
