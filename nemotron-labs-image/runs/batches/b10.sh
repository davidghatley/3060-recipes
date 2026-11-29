# b10: stock --fit (config 01) at the same seed, for tuned-vs-stock image identity
export QUIET_LOAD=4.5
NL_PROFILE=stock NL_STOCK_NGL=none KEYS=fox@1024x1024,sign@1024x1024,portrait@1024x1024 SEEDS=42 tools/run.sh q10-stock img || echo "FAILED rc=$?"
tools/py.sh tools/nli.py decode --device cuda --label q10-decode --tokens runs/images/q10-stock/*.tokens.json || echo "FAILED decode rc=$?"
