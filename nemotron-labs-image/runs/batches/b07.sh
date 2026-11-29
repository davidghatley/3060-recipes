# b07: backend sampling, threads, ubatch on cache 6000. control / -bs / -t 12 / -ub 256 / control
export QUIET_LOAD=4.5
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 tools/run.sh c07-ctl-a speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 NL_BS=1 tools/run.sh c07-bs speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 NL_THREADS=12 tools/run.sh c07-t12 speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 NL_UBATCH=256 tools/run.sh c07-ub256 speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 tools/run.sh c07-ctl-b speed || echo "FAILED rc=$?"
