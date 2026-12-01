# Uncensored refusal probe on f6d944f6d at 64k, ub 512, with the server flag the published probe used
# (--chat-template-kwargs reasoning_effort low; batch7 ran without it and 4/20 answers ran out of tokens in reasoning)
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/r4/env.sh
U=/home/davidhatley/Projects/3060-recipes/inkling-2-mini-uncensored
export INK_SERVE=$U/serve.sh VARIANT=atomicchat
l=r4u-ac-refusal-low-64k
env INK_UBATCH=512 \
  INK_TEST="python3 -I ../scripts/refusal_probe.py --url http://127.0.0.1:\$INK_PORT --label $l --out $U/runs --max-tokens 1024" \
  tools/serverrun.sh $l -- --chat-template-kwargs '{"reasoning_effort":"low"}' || echo "FAIL $l"
# AD-Q4_K with the base Q8_0 projector (UNC_MMPROJ=1 -> ub 64, as shipped) on f6d944f6d: smoke with image + a 62k needle
l=r4u-ac-image-ub64-64k
env UNC_MMPROJ=1 \
  INK_TEST="python3 -I tools/smoke.py --url http://127.0.0.1:\$INK_PORT --image > $U/runs/smoke-$l.json; cat $U/runs/smoke-$l.json; python3 -I tools/srvtest.py --label $l --ledger $U/runs/ledger.jsonl --pp '' --depths '' --needles 62000" \
  tools/serverrun.sh $l || echo "FAIL $l"
