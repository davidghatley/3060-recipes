# fit at 64k with the drafter: smaller draft ubatch, then the Q4_K_M drafter; n=3 -bs, short test
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/dflash2/env.sh
DQ4=/mnt/models/llm/inkling-2-mini-dflash2/local/Inkling-2-Mini-DFlash2-Q4_K_M.gguf
T='--reps 3 --pp "" --depths 0 --chat 0'
INK_TEST="python3 -I tools/srvtest.py --label d2-fit-n3-bs-q8-dub16-64k $T" \
  tools/serverrun.sh d2-fit-n3-bs-q8-dub16-64k -- $(dfl 3) -bs --spec-draft-n-ubatch 16 || echo FAIL c1
INK_TEST="python3 -I tools/srvtest.py --label d2-fit-n3-bs-q4km-64k $T" \
  tools/serverrun.sh d2-fit-n3-bs-q4km-64k -- $(dfl 3 $DQ4) -bs || echo FAIL c2
