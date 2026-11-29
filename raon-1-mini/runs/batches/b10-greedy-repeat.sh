# b10: repeat greedy draft sampling (14) between 08 controls; presence penalty 1.5 (card chat setting) on 08
env RA_KV=q8_0 RA_SPEC=dflash RA_MOE_CACHE_MIB=4900 RA_DRAFT_N=3 tools/run.sh m08-ctl-c speed || echo "m08-ctl-c FAILED"
env RA_KV=q8_0 RA_SPEC=dflash RA_MOE_CACHE_MIB=4900 RA_DRAFT_N=3 RA_DRAFT_SAMPLING=greedy tools/run.sh m14-r2 speed || echo "m14-r2 FAILED"
env RA_KV=q8_0 RA_SPEC=dflash RA_MOE_CACHE_MIB=4900 RA_DRAFT_N=3 tools/run.sh m08-ctl-d speed || echo "m08-ctl-d FAILED"
env RA_KV=q8_0 RA_SPEC=dflash RA_MOE_CACHE_MIB=4900 RA_DRAFT_N=3 RA_DRAFT_SAMPLING=greedy tools/run.sh m14-r3 speed || echo "m14-r3 FAILED"
env RA_KV=q8_0 RA_SPEC=dflash RA_MOE_CACHE_MIB=4900 RA_DRAFT_N=3 RA_PRESENCE=1.5 tools/run.sh m16-presence15 speed || echo "m16 FAILED"
env RA_KV=q8_0 RA_SPEC=dflash RA_MOE_CACHE_MIB=4900 RA_DRAFT_N=3 tools/run.sh m08-ctl-e speed || echo "m08-ctl-e FAILED"
