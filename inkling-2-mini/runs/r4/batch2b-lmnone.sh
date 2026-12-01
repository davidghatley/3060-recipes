# Repeat of --load-mode none at ub 1024 (r4-lmnone-ub1024-64k was +14% prefill; its trailing control ran on a busy host, void)
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/r4/env.sh
lever r4-ub1024-ctl-5-64k INK_UBATCH=1024
lever r4-lmnone-ub1024-rep-64k INK_UBATCH=1024 INK_LOAD_MODE=none
lever r4-ub1024-ctl-6-64k INK_UBATCH=1024
