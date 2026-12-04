B="QW_PROFILE=nospec QW_KV=q8_0 QW_MOE_CACHE_MIB=4300"
env $B tools/run.sh m05-q8kv-cache4300 speed -lv 4
env $B QW_MOE_CACHE_SHARE=0.95 tools/run.sh m06-cpushare95 speed -lv 4
env $B tools/run.sh m05-ctl-b speed -lv 4
env $B QW_MOE_CACHE_SHARE=0.5 tools/run.sh m07-cpushare50 speed -lv 4
env $B tools/run.sh m05-ctl-c speed -lv 4
