# b13: stock --fit baseline at 128k depth (for the deep row of the table), then codeeval with thinking on (effort low)
# quiet-host RAM bandwidth rerun (inside the GPU-lock hold, no server running)
{ echo "# rerun $(date '+%F %T'), loadavg $(cut -d' ' -f1-3 /proc/loadavg)"; for t in 6 12; do /tmp/claude-1000/-home-davidhatley-Projects-3060-recipes/b6d38302-85c6-4fcf-a84a-9a76e17d64d6/scratchpad/membw $t; done; } | tee -a runs/membw.txt
env RA_PROFILE=stock DEPTH=128000 NEEDLES= tools/run.sh d01-stock-128k deep || echo "d01-stock-128k FAILED"
env CODE_EFFORT=low CODE_MAX=8192 tools/run.sh q08-code-think code || echo "q08-code-think FAILED"
