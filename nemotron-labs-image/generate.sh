#!/usr/bin/env bash
# Prompt -> PNG with Nemotron-Labs-Image-30B-A3B on the 3060.
#   ./generate.sh [-s 1024x1024] [-S 42] [-n 1] [-o out.png] "prompt"
#   -s  size (multiples of 16; the card recommends 1024x1024, 1184x880, 1248x832, 880x1184)
#   -S  first seed; -n  images (seeds S, S+1, ...; one server start for all of them)
#   -o  output PNG (with -n > 1: out.png becomes out-s<seed>.png)
# Steps: NVIDIA's tokenizer builds the prompt ids (CPU); then ONE gpu_run hold starts serve.sh (port 8107), writes the
# visual tokens, stops the server, and runs NVIDIA's decoder on the freed GPU (NL_DECODE_DEVICE=cpu decodes on the CPU
# after the lock is released: ~30 s per 1024x1024 image instead of under a second). Every NL_* knob of serve.sh applies.
# Sampling is the card's (temperature 0.9, top-p 1.0, top-k off); see tools/nli.py.
set -euo pipefail
R=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
size=1024x1024; seed=42; n=1; out=$PWD/output.png
while getopts "s:S:n:o:" o; do case $o in s) size=$OPTARG ;; S) seed=$OPTARG ;; n) n=$OPTARG ;; o) out=$OPTARG ;; *) exit 2 ;; esac; done
shift $((OPTIND - 1)); prompt=${1:?usage: generate.sh [-s WxH] [-S seed] [-n count] [-o out.png] "prompt"}
case "$out" in /*) ;; *) out=$PWD/$out ;; esac
dir=$(dirname "$out"); base=$(basename "$out" .png); work="$dir/.$base.nli"; mkdir -p "$work"
seeds=$(seq -s, "$seed" $((seed + n - 1)))
python3 -I -c 'import json,sys; json.dump({"user": sys.argv[1]}, open(sys.argv[2], "w"))' "$prompt" "$work/prompt.json"
"$R/tools/py.sh" "$R/tools/nli.py" tokenize --prompts "$work/prompt.json" --sizes "$size" --out "$work/ids.json" > /dev/null
key="user@${size}"; dev=${NL_DECODE_DEVICE:-cuda}
export PORT=${NL_PORT:-8107} NL_PORT=${NL_PORT:-8107} NLI_LEDGER=$work/ledger.jsonl GPU_RUN_MEM=${GPU_RUN_MEM:-44G}
job() {   # runs inside the gpu_run hold
  NL_NO_GPU_RUN=1 READY_WAIT=600 "$R/../scripts/with_server.sh" gen "$R/serve.sh" "$work" -- \
    python3 -I "$R/tools/nli.py" gen --ids "$work/ids.json" --key "$key" --seed "$seeds" --out "$work" --label generate
  if [ "$dev" != cpu ]; then
    "$R/tools/py.sh" "$R/tools/nli.py" decode --device "$dev" --label generate --tokens "$work"/*.tokens.json
  fi
}
export -f job; export R work key seeds dev
"$HOME/anime-pipeline/tools/gpu_run" --need "${NL_NEED:-10500}" --wait "${NL_WAIT:-7200}" bash -c job
[ "$dev" = cpu ] && "$R/tools/py.sh" "$R/tools/nli.py" decode --device cpu --dtype fp32 --label generate --tokens "$work"/*.tokens.json
for s in $(seq "$seed" $((seed + n - 1))); do
  src="$work/user-${size}-s$s.png"; [ -f "$src" ] || { echo "no image for seed $s (see $work)" >&2; continue; }
  dst=$out; [ "$n" -gt 1 ] && dst="$dir/$base-s$s.png"
  cp "$src" "$dst"; cp "$work/user-${size}-s$s.txt" "${dst%.png}.txt"; echo "saved $dst"
done
