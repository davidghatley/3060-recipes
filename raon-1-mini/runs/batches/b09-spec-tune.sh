# b09: around 08 (q8_0 + DFlash2 n 3 + cache 4900): n 4, greedy draft sampling, cache 5200, between 08 controls
env RA_KV=q8_0 RA_SPEC=dflash RA_MOE_CACHE_MIB=4900 RA_DRAFT_N=3 tools/run.sh m08-ctl-a speed || echo "m08-ctl-a FAILED"
env RA_KV=q8_0 RA_SPEC=dflash RA_MOE_CACHE_MIB=4900 RA_DRAFT_N=3 RA_DRAFT_N=4 tools/run.sh m13-n4 speed || echo "m13 FAILED"
env RA_KV=q8_0 RA_SPEC=dflash RA_MOE_CACHE_MIB=4900 RA_DRAFT_N=3 RA_DRAFT_SAMPLING=greedy tools/run.sh m14-greedy speed || echo "m14 FAILED"
env RA_KV=q8_0 RA_SPEC=dflash RA_MOE_CACHE_MIB=4900 RA_DRAFT_N=3 RA_MOE_CACHE_MIB=5200 tools/run.sh m15-cache5200 speed || echo "m15 FAILED"
env RA_KV=q8_0 RA_SPEC=dflash RA_MOE_CACHE_MIB=4900 RA_DRAFT_N=3 tools/run.sh m08-ctl-b speed || echo "m08-ctl-b FAILED"
