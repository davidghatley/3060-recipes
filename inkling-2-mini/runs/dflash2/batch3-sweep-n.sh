# draft-n sweep at 64k, Q8_0 drafter, draft ubatch 16, -bs; controls (no drafter) at both ends. 6 code + 6 chat answers each
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/dflash2/env.sh
T='--reps 6 --pp "" --depths 0 --chat 0'
run() { local l=$1; shift; INK_TEST="python3 -I tools/srvtest.py --label $l $T" tools/serverrun.sh $l -- "$@" || echo "FAIL $l"; }
run d2-ctl-1-64k
run d2-n2-bs-q8-64k $(dfl 2) -bs --spec-draft-n-ubatch 16
run d2-n3-bs-q8-64k $(dfl 3) -bs --spec-draft-n-ubatch 16
run d2-n4-bs-q8-64k $(dfl 4) -bs --spec-draft-n-ubatch 16
run d2-n5-bs-q8-64k $(dfl 5) -bs --spec-draft-n-ubatch 16
run d2-ctl-2-64k
