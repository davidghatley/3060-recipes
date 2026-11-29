# b05: DFlash2 with the drafter's ubatch capped at 128, cache 4000 and 3000, n 7 and n 3, between 03 controls
RA_MOE_CACHE_MIB=5000 tools/run.sh m03-ctl-e speed || echo "m03-ctl-e FAILED"
RA_SPEC=dflash RA_DRAFT_N=7 RA_MOE_CACHE_MIB=4000 tools/run.sh m05-dflash-n7 speed || echo "m05 FAILED"
RA_SPEC=dflash RA_DRAFT_N=3 RA_MOE_CACHE_MIB=4000 tools/run.sh m06-dflash-n3 speed || echo "m06 FAILED"
RA_SPEC=dflash RA_DRAFT_N=7 RA_MOE_CACHE_MIB=3000 tools/run.sh m05b-dflash-n7-c3000 speed || echo "m05b FAILED"
RA_MOE_CACHE_MIB=5000 tools/run.sh m03-ctl-f speed || echo "m03-ctl-f FAILED"
