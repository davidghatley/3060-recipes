# INK_SPEC=dflash2 on the new default ubatch: does the drafter still fit at 64k? decode x6 + a 62k needle; ub $DUB
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/r4/env.sh
for ub in ${DUBS:-512}; do
  l=r4-d2-ub$ub-64k
  INK_SPEC=dflash2 INK_UBATCH=$ub INK_TEST="python3 -I tools/srvtest.py --label $l --reps 6 --pp 8000 --depths 0 --needles 62000" \
    tools/serverrun.sh $l || echo "FAIL $l"
done
