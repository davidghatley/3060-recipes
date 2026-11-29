# b09: qualification images with the tuned default (serve.sh, no overrides) + parallel slots
export QUIET_LOAD=4.5
KEYS=fox@1024x1024,sign@1024x1024,poster@1024x1024,apples@1024x1024,stack@1024x1024,portrait@1024x1024,headphones@1024x1024,kite@1024x1024 SEEDS=42 tools/run.sh q09-tuned img || echo "FAILED rc=$?"
KEYS=fox@1024x1024 SEEDS=42 tools/run.sh q09-tuned-repeat img || echo "FAILED rc=$?"
KEYS=fox@1248x832,poster@1248x832 SEEDS=42 tools/run.sh q09-tuned-1248 img || echo "FAILED rc=$?"
NL_NP=2 NL_CONTEXT=12288 NP=2 tools/run.sh c09-np2 par || echo "FAILED rc=$?"
NL_NP=4 NL_CONTEXT=24576 NP=4 tools/run.sh c09-np4 par || echo "FAILED rc=$?"
tools/run.sh c09-ctl speed || echo "FAILED rc=$?"
tools/py.sh tools/nli.py decode --device cuda --label q09-decode --tokens runs/images/q09-tuned*/*.tokens.json || echo "FAILED decode rc=$?"
