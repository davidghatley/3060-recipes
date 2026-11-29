# b08: repeat 08 (q8_0 + DFlash2 n 3 + cache 4900) between fresh 04 controls; then both drafter configs at 128k depth
RA_KV=q8_0 RA_MOE_CACHE_MIB=5900 tools/run.sh m04-ctl-c speed || echo "m04-ctl-c FAILED"
RA_KV=q8_0 RA_SPEC=dflash RA_DRAFT_N=3 RA_MOE_CACHE_MIB=4900 tools/run.sh m08-r2 speed || echo "m08-r2 FAILED"
RA_KV=q8_0 RA_MOE_CACHE_MIB=5900 tools/run.sh m04-ctl-d speed || echo "m04-ctl-d FAILED"
DEPTH=128000 NEEDLES= RA_KV=q8_0 RA_SPEC=dflash RA_DRAFT_N=3 RA_MOE_CACHE_MIB=4900 tools/run.sh d08-q8-dflash-128k deep || echo "d08 FAILED"
DEPTH=128000 NEEDLES= RA_SPEC=dflash RA_DRAFT_N=3 RA_MOE_CACHE_MIB=4000 tools/run.sh d12-f16-dflash-128k deep || echo "d12 FAILED"
