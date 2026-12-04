# Fit and speed for the attnQ8 file (attention in Q8_0, same tensor sizes as the base NVFP4 file) on the base layout:
# largest ubatch that survives speed (8k prefill) and deep (32k decode, 32k and 62k needles).
nvidia-smi --query-gpu=memory.used --format=csv,noheader | tee runs/fit-vram-before.txt
for ub in 1024 512 256 128; do
  if VARIANT=attnq8 CAV_UBATCH=$ub tools/run.sh cav-q8-ub$ub speed && VARIANT=attnq8 CAV_UBATCH=$ub tools/run.sh cav-q8-ub$ub-deep deep; then
    echo "FIT ub $ub"; printf '\n%s\n' "$ub" > runs/fit.txt; exit 0
  fi
  echo "NOFIT ub $ub"
done
