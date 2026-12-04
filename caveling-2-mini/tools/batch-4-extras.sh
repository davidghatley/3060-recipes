# DSpark drafter (speed at ub 128, as the base recipe's drafter profile) and image input.
CAV_SPEC=dspark tools/run.sh cav-dspark-n2 speed || echo "FAILED dspark n2"
CAV_SPEC=dspark CAV_DRAFT_N=3 tools/run.sh cav-dspark-n3 speed || echo "FAILED dspark n3"
CAV_MMPROJ=1 MMPROJ_SMOKE=1 tools/run.sh cav-image-ub512 smoke || echo "FAILED image"
