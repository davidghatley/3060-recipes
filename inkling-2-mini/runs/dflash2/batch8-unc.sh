# inkling-2-mini-uncensored on master f6d944f6d: does the drafter fit and help. Variants through that recipe's serve.sh
# (it execs ../inkling-2-mini/serve.sh with INK_* overrides). Controls (no drafter) at both ends for atomicchat.
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/dflash2/env.sh
export INK_SERVE=/home/davidhatley/Projects/3060-recipes/inkling-2-mini-uncensored/serve.sh
T='--reps 6 --pp "" --depths 0 --chat 0'
run() { local l=$1; shift; INK_TEST="python3 -I tools/srvtest.py --label $l $T --ledger /home/davidhatley/Projects/3060-recipes/inkling-2-mini-uncensored/runs/ledger.jsonl" tools/serverrun.sh $l -- "$@" || echo "FAIL $l"; }
VARIANT=atomicchat run d2u-ac-ctl-1-64k
VARIANT=atomicchat INK_SPEC=dflash2 run d2u-ac-n2-64k
VARIANT=atomicchat INK_SPEC=dflash2 INK_CONTEXT=49152 run d2u-ac-n2-48k
VARIANT=atomicchat run d2u-ac-ctl-2-64k
