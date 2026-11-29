# fit probe: buffer sizes at 64k without the drafter, does the drafter work at 32k, does it fit at 64k with ub 64
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/dflash2/env.sh
INK_TEST='python3 -I tools/srvtest.py --label d2-probe-nodraft-64k --reps 2 --pp "" --depths 0' \
  tools/serverrun.sh d2-probe-nodraft-64k -- -lv 4 || echo FAIL a
INK_CONTEXT=32768 INK_TEST='python3 -I tools/srvtest.py --label d2-probe-n7-bs-32k --reps 3 --pp "" --depths 0 --chat 0' \
  tools/serverrun.sh d2-probe-n7-bs-32k -- $(dfl 7) -bs -lv 4 || echo FAIL b
INK_UBATCH=64 INK_TEST='python3 -I tools/srvtest.py --label d2-probe-n7-bs-64k-ub64 --reps 2 --pp "" --depths 0 --chat 0' \
  tools/serverrun.sh d2-probe-n7-bs-64k-ub64 -- $(dfl 7) -bs -lv 4 || echo FAIL c
