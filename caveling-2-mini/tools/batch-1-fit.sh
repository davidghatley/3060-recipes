# Fit and speed. The base layout (core 6-17 experts on the GPU) does not load at any ubatch with this file (runs/fit1-core617):
# its BF16 attention is 0.6 GB bigger. Try core layers 17, then 16-17, back in RAM; largest ubatch that survives speed and deep.
nvidia-smi --query-gpu=memory.used --format=csv,noheader > runs/fit-vram-before.txt
for lay in "616:blk\.([0-5]|1[7-9]|2[0-3])\.ffn_.*_exps=CPU" "615:blk\.([0-5]|1[6-9]|2[0-3])\.ffn_.*_exps=CPU"; do
  name=${lay%%:*}; ot=${lay#*:}
  for ub in 1024 256; do
    if INK_OT=$ot CAV_UBATCH=$ub tools/run.sh cav-c$name-ub$ub speed && INK_OT=$ot CAV_UBATCH=$ub tools/run.sh cav-c$name-ub$ub-deep deep; then
      echo "FIT core $name ub $ub"; printf '%s\n%s\n' "$ot" "$ub" > runs/fit.txt; exit 0
    fi
    echo "NOFIT core $name ub $ub"
  done
done
