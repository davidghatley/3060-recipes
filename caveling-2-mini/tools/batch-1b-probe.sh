# Fit probe for the BF16-attention file (a download runs alongside, so speeds here are indicative only).
# fit2: moving core layers 17 / 16-17 to RAM did not help, the compute buffer grew (984 -> 1101 -> 1648 MiB at ub 256).
nvidia-smi --query-gpu=memory.used --format=csv,noheader | tee runs/probe-vram-before.txt
try() { name=$1; shift; if env "$@" tools/run.sh cav-probe-$name speed; then echo "PROBE OK $name"; else echo "PROBE FAIL $name"; fi; }
try c617-48k-ub128 INK_CONTEXT=49152 CAV_UBATCH=128
try c617-32k-ub128 INK_CONTEXT=32768 CAV_UBATCH=128
try c616-noop-ub256 'INK_OT=blk\.([0-5]|1[7-9]|2[0-3])\.ffn_.*_exps=CPU' CAV_UBATCH=256 CAV_EXTRA=--no-op-offload
