env QW_THINK=0 tools/run.sh q11-code-nothink code -lv 4
env CODE_MAX=4096 tools/run.sh q11-code-think code -lv 4
env PP=32000 tools/run.sh q11-pp32k pp -lv 4
env QW_PROFILE=nospec PP=32000 tools/run.sh q06-pp32k pp -lv 4
env QW_PROFILE=stock QW_TABLE_OT=0 QW_CONTEXT=131072 PP=32000 tools/run.sh d02-stock-pp32k pp -lv 4
env DEPTH=120000 NEEDLES= tools/run.sh q11-deep120k deep -lv 4
