tools/run.sh m11-ctl-d speed -lv 4
env OMP_WAIT_POLICY=passive tools/run.sh m14-omp-passive speed -lv 4
tools/run.sh m11-ctl-e speed -lv 4
env GOMP_SPINCOUNT=0 tools/run.sh m15-gomp-spin0 speed -lv 4
tools/run.sh m11-ctl-f speed -lv 4
