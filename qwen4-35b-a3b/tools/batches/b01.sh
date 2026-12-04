S="QW_PROFILE=stock QW_TABLE_OT=0 QW_CONTEXT=131072"
env $S tools/run.sh m02-ctl-a speed
env QW_PROFILE=nospec QW_MOE_CACHE_MIB=3400 tools/run.sh m03-cpumoe-cache3400 speed -lv 4
env $S tools/run.sh m02-ctl-b speed
env QW_PROFILE=nospec QW_KV=q8_0 QW_MOE_CACHE_MIB=4600 tools/run.sh m04-q8kv-cache4600 speed -lv 4
env $S tools/run.sh m02-ctl-c speed
