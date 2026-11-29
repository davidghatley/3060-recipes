# b12: qualification on the default profile: decode near the top of the window (245k of context), prefill 32k,
# thinking-on decode at empty context
env DEPTH=245000 NEEDLES= REPS=6 tools/run.sh q08-deep245k deep || echo "q08-deep245k FAILED"
env PP=32000 tools/run.sh q08-pp32k speedpp || echo "q08-pp32k FAILED"
env THINK=on EFFORT=low MAX=1024 tools/run.sh q08-think speed || echo "q08-think FAILED"
