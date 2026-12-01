# --load-mode none at ub 1024, third try (batch2b's decode was voided by another session's Chromium bursts); sampled levers
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/r4/env.sh
lever r4-ub1024-ctl-7-64k INK_UBATCH=1024
lever r4-lmnone-ub1024-rep2-64k INK_UBATCH=1024 INK_LOAD_MODE=none
lever r4-ub1024-ctl-8-64k INK_UBATCH=1024
