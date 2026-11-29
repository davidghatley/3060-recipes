# b06: on the q8_0 KV + cache config (04): DFlash2 n 2 and n 3 with cache 4900, and backend sampling, between 04 controls
RA_KV=q8_0 RA_MOE_CACHE_MIB=5900 tools/run.sh m04-ctl-a speed || echo "m04-ctl-a FAILED"
RA_KV=q8_0 RA_SPEC=dflash RA_DRAFT_N=2 RA_MOE_CACHE_MIB=4900 tools/run.sh m07-q8-dflash-n2 speed || echo "m07 FAILED"
RA_KV=q8_0 RA_SPEC=dflash RA_DRAFT_N=3 RA_MOE_CACHE_MIB=4900 tools/run.sh m08-q8-dflash-n3 speed || echo "m08 FAILED"
RA_KV=q8_0 RA_MOE_CACHE_MIB=5900 RA_BS=1 tools/run.sh m09-q8-bs speed || echo "m09 FAILED"
RA_KV=q8_0 RA_MOE_CACHE_MIB=5900 tools/run.sh m04-ctl-b speed || echo "m04-ctl-b FAILED"
