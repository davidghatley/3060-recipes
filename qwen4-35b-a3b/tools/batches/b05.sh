tools/run.sh m11-ctl-b speed -lv 4
env QW_DRAFT_N=3 tools/run.sh m13-mtp-n3 speed -lv 4
tools/run.sh m11-ctl-c speed -lv 4
env DEPTH=32000 NEEDLES=64000,124000 tools/run.sh q11-deep32k-needles deep -lv 4
env QW_PROFILE=stock QW_TABLE_OT=0 QW_CONTEXT=131072 DEPTH=32000 NEEDLES= tools/run.sh d02-stock-32k deep -lv 4
