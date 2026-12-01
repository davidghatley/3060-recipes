# Uncensored default (VARIANT=atomicchat, AD-Q4_K) on f6d944f6d at 64k: ub 96 (shipped) vs ub 512 (gated in batch7), ub 96 both ends.
# pp 8k x2 + code decode x6, sampled (env.sh lever). Ledger: ../inkling-2-mini-uncensored/runs/ledger.jsonl
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/r4/env.sh
export INK_SERVE=/home/davidhatley/Projects/3060-recipes/inkling-2-mini-uncensored/serve.sh VARIANT=atomicchat
export LEVER_TEST="python3 -I tools/srvtest.py --label @L@ --ledger /home/davidhatley/Projects/3060-recipes/inkling-2-mini-uncensored/runs/ledger.jsonl --reps 6 --pp 8000 --depths 0"
lever r4u-ac-ub96-ctl-1-64k INK_UBATCH=96 ${ULM:+INK_LOAD_MODE=$ULM}
lever r4u-ac-ub512-64k INK_UBATCH=512 ${ULM:+INK_LOAD_MODE=$ULM}
lever r4u-ac-ub96-ctl-2-64k INK_UBATCH=96 ${ULM:+INK_LOAD_MODE=$ULM}
