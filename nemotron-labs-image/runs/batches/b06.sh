# b06: cpu-share and load mode on cache 6000. control / share 0.8 / share 1.0 / load-mode none / control
export QUIET_LOAD=4.5
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 tools/run.sh c06-ctl-a speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 NL_MOE_CACHE_SHARE=0.8 tools/run.sh c06-share0.8 speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 NL_MOE_CACHE_SHARE=1.0 tools/run.sh c06-share1.0 speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 NL_LOAD_MODE=none tools/run.sh c06-loadnone speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 tools/run.sh c06-ctl-b speed || echo "FAILED rc=$?"
