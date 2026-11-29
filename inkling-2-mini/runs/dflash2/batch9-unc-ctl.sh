# control for batch9-unc-gate.sh: atomicchat at 48k without the drafter, code decode after 32k (6) and the coding eval.
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/dflash2/env.sh
export INK_SERVE=/home/davidhatley/Projects/3060-recipes/inkling-2-mini-uncensored/serve.sh
UL=/home/davidhatley/Projects/3060-recipes/inkling-2-mini-uncensored/runs/ledger.jsonl
l=d2u-ac-ctl-48k-gate
VARIANT=atomicchat INK_CONTEXT=49152 \
INK_TEST="python3 -I tools/srvtest.py --label $l --ledger $UL --reps 6 --pp '' --depths 32000 && python3 -I ../scripts/codeeval.py --label $l --url http://127.0.0.1:\$INK_PORT --out runs/dflash2" \
  tools/serverrun.sh $l || echo "FAIL $l"
