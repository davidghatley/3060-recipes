# b03: expert placement. control (stock --fit) / cpu-moe / n-cpu-moe 36 / cpu-moe + 6000 MiB MoE cache / control
NL_PROFILE=stock NL_STOCK_NGL=none tools/run.sh c03-ctl-a speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu tools/run.sh c03-cpumoe speed || echo "FAILED rc=$?"
NL_PLACEMENT=ncmoe NL_NCMOE=36 tools/run.sh c03-ncmoe36 speed || echo "FAILED rc=$?"
NL_PLACEMENT=cpu NL_MOE_CACHE_MIB=6000 tools/run.sh c03-cache6000 speed || echo "FAILED rc=$?"
NL_PROFILE=stock NL_STOCK_NGL=none tools/run.sh c03-ctl-b speed || echo "FAILED rc=$?"
