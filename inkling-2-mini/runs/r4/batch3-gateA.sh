# Gate A, 64k, sampled (env.sh lever): the old default build (r2inkfix-19c41d2ff, ub 128), then the new default
# (f6d944f6d, ub ${NEWUB:-1024}, load mode ${NEWLM:-mmap}): pp 8k (+32k on new) x2, code decode at 0 and 32k x6, chat x6 on new
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/r4/env.sh
LEVER_TEST="python3 -I tools/srvtest.py --label @L@ --reps 6 --pp 8000 --depths 0,32000" \
  lever r4-gateA-old-64k INK_BIN=/mnt/scratch/llama.cpp/r2inkfix-19c41d2ff/bin INK_UBATCH=128
LEVER_TEST="python3 -I tools/srvtest.py --label @L@ --reps 6 --pp 8000,32000 --depths 0,32000 --chat 0" \
  lever r4-gateA-new-64k INK_UBATCH=${NEWUB:-1024} ${NEWLM:+INK_LOAD_MODE=$NEWLM}
