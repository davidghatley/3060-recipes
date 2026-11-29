# b02: KV type. (1) llama-bench tg64 after 32k / 131k tokens, f16 vs q8_0 (ncmoe 19, ub 1024); (2) q8_0 KV + the freed VRAM as MoE cache, between 03 controls
tools/lbench.sh lb02-kv-f16-depth -p 0 -n 64 -r 1 -d 32768,131072 -ub 1024 -ngl 99 -ncmoe 19 -ctk f16 -ctv f16 || echo "lb02 FAILED"
tools/lbench.sh lb03-kv-q8-depth -p 0 -n 64 -r 1 -d 32768,131072 -ub 1024 -ngl 99 -ncmoe 19 -ctk q8_0 -ctv q8_0 || echo "lb03 FAILED"
RA_MOE_CACHE_MIB=5000 tools/run.sh m03-ctl-a speed || echo "m03-ctl-a FAILED"
RA_KV=q8_0 RA_MOE_CACHE_MIB=5900 tools/run.sh m04-q8kv-cache5900 speed || echo "m04 FAILED"
RA_MOE_CACHE_MIB=5000 tools/run.sh m03-ctl-b speed || echo "m03-ctl-b FAILED"
