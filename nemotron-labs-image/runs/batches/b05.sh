# b05: cache size rerun on a quiet host (b04's 4000/7000 ran under loadavg 16). control 6000 / 4000 / 5000 / 7000 / control
export QUIET_LOAD=4.5
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 tools/run.sh c05-ctl-a speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=4000 tools/run.sh c05-cache4000 speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=5000 tools/run.sh c05-cache5000 speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=7000 tools/run.sh c05-cache7000 speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 tools/run.sh c05-ctl-b speed || echo "FAILED rc=$?"
