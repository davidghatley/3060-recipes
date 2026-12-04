# The same at effort low, plus the temperature-0 code eval on Caveling.
export INK_OT=$(sed -n 1p runs/fit.txt); ub=$(sed -n 2p runs/fit.txt)
VARIANT=attnq8 CAV_UBATCH=$ub EFFORT=low tools/run.sh cav-low effort
VARIANT=base CAV_UBATCH=$ub EFFORT=low tools/run.sh base-low effort
VARIANT=attnq8 CAV_UBATCH=$ub tools/run.sh cav-code code
