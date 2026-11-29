# probabilistic draft sampling (rejection sampling against the target's temp 1.0) vs greedy drafts, and -bs on/off; controls at both ends
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/dflash2/env.sh
T='--reps 6 --pp "" --depths 0 --chat 0'
run() { local l=$1; shift; INK_TEST="python3 -I tools/srvtest.py --label $l $T" tools/serverrun.sh $l -- "$@" || echo "FAIL $l"; }
run d2-ctl-3-64k
run d2-n2-bs-prob-q8-64k $(dfl 2) -bs --spec-draft-n-ubatch 16 --spec-draft-sampling probabilistic
run d2-n3-bs-prob-q8-64k $(dfl 3) -bs --spec-draft-n-ubatch 16 --spec-draft-sampling probabilistic
run d2-n2-nobs-q8-64k $(dfl 2) --spec-draft-n-ubatch 16
run d2-n2-bs-q8-64k-rep $(dfl 2) -bs --spec-draft-n-ubatch 16
run d2-ctl-4-64k
