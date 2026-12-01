# Lever A/B on f6d944f6d at 64k, from the ub 1024 candidate: --load-mode none, ub 2048; and the MoE cache (768 MiB) at ub 128
# (at ub 1024 there is no room for it), between ub 1024 controls
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/r4/env.sh
lever r4-ub1024-ctl-3-64k INK_UBATCH=1024
lever r4-lmnone-ub1024-64k INK_UBATCH=1024 INK_LOAD_MODE=none
lever r4-ub2048-64k INK_UBATCH=2048
lever r4-moec768-ub128-64k INK_MOE_CACHE_MIB=768
lever r4-ub1024-ctl-4-64k INK_UBATCH=1024
