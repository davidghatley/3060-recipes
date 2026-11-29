# b04: f16 KV + cache 5000 (03) vs q8_0 KV + cache 5900 (04), 6 answers after ~128k tokens of context (no needles)
DEPTH=128000 NEEDLES= RA_MOE_CACHE_MIB=5000 tools/run.sh d03-f16-128k deep || echo "d03 FAILED"
DEPTH=128000 NEEDLES= RA_KV=q8_0 RA_MOE_CACHE_MIB=5900 tools/run.sh d04-q8-128k deep || echo "d04 FAILED"
