# full gate for the drafter config: prefill 8k/32k, decode at 0 and 32k, chat, needles at 32k and 62k, then codeeval
# usage: batch4-gate.sh <label> <draft-n> [extra llama-server args]   (draft-n 0 = no drafter, the control)
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/dflash2/env.sh
l=$1; n=$2; shift 2
args=(); [ "$n" != 0 ] && args=($(dfl $n) --spec-draft-n-ubatch 16 "$@")
INK_TEST="python3 -I tools/srvtest.py --label $l --reps 6 --pp 8000,32000 --depths 0,32000 --chat 0 --needles 32000,62000 \
  && python3 -I ../scripts/codeeval.py --label $l --url http://127.0.0.1:$INK_PORT --out runs/dflash2" \
  tools/serverrun.sh $l -- "${args[@]}" || echo "FAIL $l"
