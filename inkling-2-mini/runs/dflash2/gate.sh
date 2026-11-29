# gate halves for the drafter A/B at 64k.  usage: gate.sh A|B <label> <draft-n>   (draft-n 0 = no drafter, the control)
#   A: prefill 8k and 32k (2 each), code decode at 0 and 32k context and chat at 0 (6 each)
#   B: needles at 32k and 62k, then scripts/codeeval.py (8 tasks, temperature 0)
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/dflash2/env.sh
half=$1; l=$2; n=$3
args=(); [ "$n" != 0 ] && args=($(dfl $n) -bs --spec-draft-n-ubatch 16)
if [ "$half" = A ]; then
  t="python3 -I tools/srvtest.py --label $l --reps 6 --pp 8000,32000 --depths 0,32000 --chat 0"
else
  t="python3 -I tools/srvtest.py --label $l --pp '' --depths '' --needles 32000,62000 && python3 -I ../scripts/codeeval.py --label $l --url http://127.0.0.1:\$INK_PORT --out runs/dflash2"
fi
INK_TEST="$t" tools/serverrun.sh $l -- "${args[@]}" || echo "FAIL $l"
