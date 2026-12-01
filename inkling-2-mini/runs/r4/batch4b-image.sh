# Image input at 64k on f6d944f6d with the Q8_0 projector: ub 1024 runs out of memory (batch4); try 512, then 256 if 512 fails.
# smoke (chat, arithmetic, code, image) + a 62k needle
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/r4/env.sh
for ub in 512 256; do
  l=r4-image-ub$ub-64k
  INK_UBATCH=$ub INK_MMPROJ=/mnt/models/llm/inkling-2-mini/mmproj-Inkling-2-Mini-Q8_0.gguf \
  INK_TEST="python3 -I tools/smoke.py --url http://127.0.0.1:\$INK_PORT --image > runs/r4/smoke-$l.json; cat runs/r4/smoke-$l.json; python3 -I tools/srvtest.py --label $l --pp '' --depths '' --needles 62000" \
    tools/serverrun.sh $l && grep -q "needle-62k.*found=3/3" <(grep "\"$l\"" runs/ledger.jsonl | sed 's/"case": "/needle-62k /') && break
  echo "FAIL $l"
done
