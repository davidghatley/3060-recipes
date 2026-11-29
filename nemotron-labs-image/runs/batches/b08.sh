# b08: on top of cache 6000 + -bs. control / cache 7000 / -t 5 / -t 8 / control
export QUIET_LOAD=4.5
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 NL_BS=1 tools/run.sh c08-ctl-a speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=7000 NL_BS=1 tools/run.sh c08-cache7000 speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 NL_BS=1 NL_THREADS=5 tools/run.sh c08-t5 speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 NL_BS=1 NL_THREADS=8 tools/run.sh c08-t8 speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 NL_BS=1 tools/run.sh c08-ctl-b speed || echo "FAILED rc=$?"
