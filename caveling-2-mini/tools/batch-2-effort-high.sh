# Tokens and seconds to a finished answer at effort high: Caveling vs base Inkling with the same NVFP4 experts, same layout.
export INK_OT=$(sed -n 1p runs/fit.txt); ub=$(sed -n 2p runs/fit.txt)
VARIANT=attnq8 CAV_UBATCH=$ub EFFORT=high tools/run.sh cav-high effort
VARIANT=base CAV_UBATCH=$ub EFFORT=high tools/run.sh base-high effort
