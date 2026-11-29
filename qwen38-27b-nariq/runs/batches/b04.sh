# b04: the 0.8B draft model (Qwen3.5-0.8B Q8_0, own embedding/head) on 2.5 bpw, 16k f16, thinking off.
# Control = ngram-mod (b03 winner). Then one llama-fit-params probe for the window budget.
set -u
cd "$(dirname "$0")/../.."
t() { l=$1; shift; tools/srv.sh "$l" VARIANT=2.5 NQ_CTX=16384 NQ_KV=f16 "$@" -- bash -c \
  "python3 -I tools/srvtest.py --label $l --reps 6 --max 256 --depths 0 && python3 -I tools/srvtest.py --label $l --reps 0 --depths '' --edit 4 --max 512; tools/mem.sh $l"; }
t b04-ngram-a NQ_SPEC=ngram
t b04-draft-n4 NQ_SPEC=draft NQ_DRAFT_N=4
t b04-draft-n8 NQ_SPEC=draft NQ_DRAFT_N=8
t b04-draft-n4-p0 NQ_SPEC=draft NQ_DRAFT_N=4 NQ_DRAFT_PMIN=0
t b04-both-n4 NQ_SPEC=both NQ_DRAFT_N=4
t b04-ngram-b NQ_SPEC=ngram
B=/mnt/scratch/llama.cpp/nari-2644f7de4/bin; W=/mnt/models/llm/qwen38-27b-nariq/nari-labs
export LD_LIBRARY_PATH=/mnt/scratch/envs/llama-build-cuda/lib
timeout 120 $B/llama-fit-params -m $W/Qwen3.8-27B-NariQ-2.5bpw.gguf -ngl 99 -c 65536 -ctk q8_0 -ctv q8_0 -ub 256 -fa on --fit off 2>&1 | tail -25
