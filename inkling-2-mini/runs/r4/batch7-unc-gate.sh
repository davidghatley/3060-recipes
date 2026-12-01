# Uncensored default gate on f6d944f6d at 64k, ub $UUB: decode after 32k x6, needles at 32k and 62k, refusal probe (20 prompts)
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/r4/env.sh
U=/home/davidhatley/Projects/3060-recipes/inkling-2-mini-uncensored
export INK_SERVE=$U/serve.sh VARIANT=atomicchat
l=r4u-ac-gate-64k
env INK_UBATCH=${UUB:?UUB} ${ULM:+INK_LOAD_MODE=$ULM} \
  INK_TEST="python3 -I tools/srvtest.py --label $l --ledger $U/runs/ledger.jsonl --reps 6 --pp '' --depths 32000 --needles 32000,62000 && python3 -I ../scripts/refusal_probe.py --url http://127.0.0.1:\$INK_PORT --label $l --out $U/runs --max-tokens 1024" \
  tools/serverrun.sh $l || echo "FAIL $l"
