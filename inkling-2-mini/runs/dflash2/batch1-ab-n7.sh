# A/B control/candidate/control on master f6d944f6d, shipped 64k layout: no drafter / DFlash2 Q8_0 n=7 -bs / no drafter
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/dflash2/env.sh
T='--reps 6 --pp 8000 --depths 0 --chat 0'
tools/serverrun.sh d2-ctl-a-64k $T || echo FAIL ctl-a
tools/serverrun.sh d2-n7-bs-q8-64k $T -- $(dfl 7) -bs || echo FAIL n7
tools/serverrun.sh d2-ctl-b-64k $T || echo FAIL ctl-b
