# b00: VRAM bandwidth, the card line, stock --fit at 262k, first Maxwell-style candidate, ncmoe sweep
echo "== gpubw $(date +%T)"; python3 -I ../qwen35-3d-coder/tools/gpubw.py 2>&1 | tee runs/gpubw.txt || echo "gpubw FAILED"
RA_PROFILE=card tools/run.sh m00-card-line speed || echo "m00 FAILED"
RA_PROFILE=stock tools/run.sh m01-stock-fit speed || echo "m01 FAILED"
RA_MOE_CACHE_MIB=3000 tools/run.sh m02-cpumoe-cache3000 speed || echo "m02 FAILED"
# llama-bench decode vs RAM-resident MoE layers (f16 KV, empty context): slope = cost per RAM layer, intercept = all-GPU practical
tools/lbench.sh lb01-ncmoe-sweep -p 0 -n 128 -r 3 -ctk f16 -ctv f16 -ngl 99 -ncmoe 25,22,19,17 || echo "lb01 FAILED"
