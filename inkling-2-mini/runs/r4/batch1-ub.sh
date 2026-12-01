# Lever A/B on f6d944f6d at 64k: ubatch 512 and 1024 against the shipped ub 128 (control both sides)
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/r4/env.sh
lever r4-ctl-1-64k
lever r4-ub512-64k INK_UBATCH=512
lever r4-ub1024-64k INK_UBATCH=1024
lever r4-ctl-2-64k
