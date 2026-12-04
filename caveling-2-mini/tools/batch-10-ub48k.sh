# 48k loads at ub 128 with ~570 MiB of the card left. Largest ubatch that also survives an 8k prompt, biggest first.
nvidia-smi --query-gpu=memory.used --format=csv,noheader | tee runs/ub48k-vram-before.txt
for ub in 512 384 256 192; do
  if VARIANT=attnq8 INK_CONTEXT=49152 CAV_UBATCH=$ub tools/run.sh cav-q8-48k-ub$ub speed; then echo "FIT48 ub $ub"; else echo "NOFIT48 ub $ub"; fi
done
VARIANT=attnq8 INK_CONTEXT=49152 CAV_UBATCH=128 tools/run.sh cav-q8-48k-ub128-ctl speed; echo "ctl exit $?"
