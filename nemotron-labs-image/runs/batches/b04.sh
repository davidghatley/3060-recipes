# b04: MoE cache size. control (cpu-moe + cache 6000) / 4000 / 7000 / 7500 / control
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 tools/run.sh c04-ctl-a speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=4000 tools/run.sh c04-cache4000 speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=7000 tools/run.sh c04-cache7000 speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=7500 tools/run.sh c04-cache7500 speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 tools/run.sh c04-ctl-b speed || echo "FAILED rc=$?"
