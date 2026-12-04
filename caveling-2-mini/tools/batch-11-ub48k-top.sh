# ub 512 fits at 48k (355 tok/s prefill, 11845 MiB). Try above it, then the deep test (32k decode, needles 24k / 46k) on the largest that passes.
best=512
for ub in 1024 768; do
  if VARIANT=attnq8 INK_CONTEXT=49152 CAV_UBATCH=$ub tools/run.sh cav-q8-48k-ub$ub speed; then echo "FIT48 ub $ub"; best=$ub; break; else echo "NOFIT48 ub $ub"; fi
done
VARIANT=attnq8 INK_CONTEXT=49152 CAV_UBATCH=$best NEEDLES=24000,46000 tools/run.sh cav-q8-48k-ub$best-deep deep; echo "deep ub $best exit $?"
