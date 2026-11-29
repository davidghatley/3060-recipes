# b11: Q4_K_M (local requant) vs Q8_0 draft, both n8 p 0.75, 2.5 bpw, main K/V q8_0 32k. Control = Q8_0 draft, first and last.
set -u
cd "$(dirname "$0")/../.."
D4=/mnt/models/llm/qwen38-27b-nariq/local/Qwen3.5-0.8B-Q4_K_M-from-Q8_0-local.gguf
t() { l=$1; shift; tools/srv.sh "$l" VARIANT=2.5 NQ_CTX=32768 NQ_KV=q8_0 NQ_UBATCH=256 NQ_SPEC=both NQ_DRAFT_N=8 "$@" -- bash -c \
  "python3 -I tools/srvtest.py --label $l --reps 6 --max 256 --depths 0 && python3 -I tools/srvtest.py --label $l --reps 0 --depths '' --edit 4 --max 512 && python3 -I tools/srvtest.py --label $l-think --think on --reps 6 --max 512 --depths 0; tools/mem.sh $l"; }
t b11-d8-a
t b11-d4-kvq4 NQ_DRAFT=$D4 NQ_KV_DRAFT=q4_0
t b11-d4-kvq8 NQ_DRAFT=$D4
t b11-d8-kvq4main NQ_KV=q4_0
t b11-d8-b
