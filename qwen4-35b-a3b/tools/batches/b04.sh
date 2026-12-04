B="QW_PROFILE=nospec QW_KV=q8_0 QW_MOE_CACHE_MIB=4300 QW_MOE_CACHE_SHARE=0.95"
M="QW_PROFILE=nospec QW_KV=q8_0 QW_MOE_CACHE_MIB=3800 QW_MOE_CACHE_SHARE=0.95 QW_SPEC=mtp"
env $B tools/run.sh m06-ctl-e speed -lv 4
env $M QW_DRAFT_N=2 tools/run.sh m11-mtp-n2 speed -lv 4
env $B tools/run.sh m06-ctl-f speed -lv 4
env $M QW_DRAFT_N=1 tools/run.sh m12-mtp-n1 speed -lv 4
env $B tools/run.sh m06-ctl-g speed -lv 4
