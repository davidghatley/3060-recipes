# With ~1.8 GB of the card held by the desktop (the base recipe was tuned with ~0.95 GB) no 64k layout with the full loop core
# on the GPU loads. Find what does load today, then run the token-count comparison on it (token counts do not depend on layout).
#   tools/batch-5-today.sh fit | <label> <mode> [env...]
set -u
if [ "$1" = fit ]; then
  nvidia-smi --query-gpu=memory.used --format=csv,noheader | tee runs/today-vram-before.txt
  for cfg in "INK_CONTEXT=49152 CAV_UBATCH=128" "INK_CONTEXT=32768 CAV_UBATCH=128" "INK_OT=blk\.([0-5]|1[7-9]|2[0-3])\.ffn_.*_exps=CPU CAV_UBATCH=256 CAV_EXTRA=--no-op-offload"; do
    n=$(echo "$cfg" | md5sum | cut -c1-6)
    if env VARIANT=attnq8 $cfg tools/run.sh cav-q8-today-$n speed; then echo "TODAY FIT $cfg"; echo "$cfg" > runs/today.env; exit 0; fi
    echo "TODAY NOFIT $cfg"
  done
  exit 1
fi
label=$1; mode=$2; shift 2
env $(cat runs/today.env) "$@" tools/run.sh "$label" "$mode"
