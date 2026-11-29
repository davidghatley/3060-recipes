# b03: DFlash2 drafter (card settings n 7, and n 3) with a 4000 MiB MoE cache, between 03 controls (f16 KV, 5000)
RA_MOE_CACHE_MIB=5000 tools/run.sh m03-ctl-c speed || echo "m03-ctl-c FAILED"
RA_SPEC=dflash RA_DRAFT_N=7 RA_MOE_CACHE_MIB=4000 tools/run.sh m05-dflash-n7 speed || echo "m05 FAILED"
RA_SPEC=dflash RA_DRAFT_N=3 RA_MOE_CACHE_MIB=4000 tools/run.sh m06-dflash-n3 speed || echo "m06 FAILED"
RA_MOE_CACHE_MIB=5000 tools/run.sh m03-ctl-d speed || echo "m03-ctl-d FAILED"
