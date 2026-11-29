# sanity: does the drafter load beside the 64k core layout on master f6d944f6d, and does it accept tokens
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/dflash2/env.sh
INK_TEST='python3 -I tools/srvtest.py --label d2-sanity-n7-64k --reps 2 --pp "" --depths 0 --chat 0' \
  tools/serverrun.sh d2-sanity-n7-64k -- $(dfl 7) || echo "sanity run failed"
