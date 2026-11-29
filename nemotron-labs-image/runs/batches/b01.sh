# b01: stock baselines. s00 = AtomicChat's line as written (-ngl 99 -c 6144 -np 1); s01 = no -ngl (llama.cpp --fit picks)
NL_PROFILE=stock tools/run.sh s00-card-line speed || echo "s00 FAILED rc=$?"
NL_PROFILE=stock NL_STOCK_NGL=none tools/run.sh s01-fit speed || echo "s01 FAILED rc=$?"
