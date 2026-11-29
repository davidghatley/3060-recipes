# b00: smoke test while the PTQ1_0 file downloads: Q2_0-mtp on stock master and on the fork, 32k f16, no spec.
# Greedy 3 prompts x200 (read the answers), 2 decodes, memory.
cd "$(dirname "$0")/../.."
T='python3 -I tools/greedy.py --label $LABEL --out runs/greedy --max 200 --n 3 | cut -c1-200; python3 -I tools/srvtest.py --label $LABEL --reps 2 --max 128 --depths 0; tools/mem.sh $LABEL'
C="TB_CTX=32768 TB_KV=f16 TB_SPEC=none"
date; tools/srv.sh b00-q2-master VARIANT=q2 $C -- bash -c "$T"
date; tools/srv.sh b00-q2-fork VARIANT=q2 TB_BIN=/mnt/scratch/llama.cpp/prism-b12232-f70247610/bin $C -- bash -c "$T"
date
