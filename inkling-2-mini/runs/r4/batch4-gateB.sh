# Gate B, 64k, new default: needles at 32k and 62k, scripts/codeeval.py, then image input (mmproj Q8_0) with a 62k needle
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/r4/env.sh
NEWUB=${NEWUB:-1024}
l=r4-gateB-new-64k
INK_UBATCH=$NEWUB INK_TEST="python3 -I tools/srvtest.py --label $l --pp '' --depths '' --needles 32000,62000 && python3 -I ../scripts/codeeval.py --label $l --url http://127.0.0.1:\$INK_PORT --out runs/r4" \
  tools/serverrun.sh $l || echo "FAIL $l"
l=r4-image-new-64k
INK_UBATCH=$NEWUB INK_MMPROJ=/mnt/models/llm/inkling-2-mini/mmproj-Inkling-2-Mini-Q8_0.gguf \
INK_TEST="python3 -I tools/smoke.py --url http://127.0.0.1:\$INK_PORT --image > runs/r4/smoke-$l.json; cat runs/r4/smoke-$l.json; python3 -I tools/srvtest.py --label $l --pp '' --depths '' --needles 62000" \
  tools/serverrun.sh $l || echo "FAIL $l"
