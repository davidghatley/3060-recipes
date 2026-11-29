# b01: MoE cache (every expert in RAM + cache, f16 KV, ub 1024, load-mode none, 262k) between stock --fit controls
RA_PROFILE=stock tools/run.sh m01-ctl-a speed || echo "m01-ctl-a FAILED"
RA_MOE_CACHE_MIB=3000 tools/run.sh m02-cpumoe-cache3000 speed || echo "m02 FAILED"
RA_MOE_CACHE_MIB=5000 tools/run.sh m03-cpumoe-cache5000 speed || echo "m03 FAILED"
RA_PROFILE=stock tools/run.sh m01-ctl-b speed || echo "m01-ctl-b FAILED"
