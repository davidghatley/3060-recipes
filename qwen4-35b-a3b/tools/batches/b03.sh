B="QW_PROFILE=nospec QW_KV=q8_0 QW_MOE_CACHE_MIB=4300 QW_MOE_CACHE_SHARE=0.95"
env $B tools/run.sh m06-ctl-a speed -lv 4
env $B QW_MOE_CACHE_SHARE=1.0 tools/run.sh m08-cpushare100 speed -lv 4
env $B tools/run.sh m06-ctl-b speed -lv 4
env $B QW_SPEC=mtp QW_DRAFT_N=2 tools/run.sh m09-mtp-n2 speed -lv 4
env $B tools/run.sh m06-ctl-c speed -lv 4
env $B QW_SPEC=mtp QW_DRAFT_N=1 tools/run.sh m10-mtp-n1 speed -lv 4
env $B tools/run.sh m06-ctl-d speed -lv 4
