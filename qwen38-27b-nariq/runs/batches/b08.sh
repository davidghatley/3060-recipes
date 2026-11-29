# b08: window load probes, round 2 (sizes from b06's failures: 2.5 f16 32k leaves 0.92 GB free on the card).
set -u
cd "$(dirname "$0")/../.."
p() { l=$1; shift; tools/srv.sh "$l" "$@" -- bash -c "python3 -I tools/srvtest.py --label $l --reps 1 --max 32 --depths 0 | tail -1; tools/mem.sh $l | grep MEM" || echo "PROBE_FAIL $l"; grep -E 'out of memory|failed to allocate' runs/server-$l.log | head -2; }
p b08-25-ngram-q8-72k-ub512 VARIANT=2.5 NQ_SPEC=ngram NQ_KV=q8_0 NQ_CTX=73728 NQ_UBATCH=512
p b08-25-ngram-q8-80k-ub256 VARIANT=2.5 NQ_SPEC=ngram NQ_KV=q8_0 NQ_CTX=81920 NQ_UBATCH=256
p b08-25-ngram-q4-128k-ub256 VARIANT=2.5 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=131072 NQ_UBATCH=256
p b08-25-ngram-q4-144k-ub256 VARIANT=2.5 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=147456 NQ_UBATCH=256
p b08-25-ngram-q4-160k-ub256 VARIANT=2.5 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=163840 NQ_UBATCH=256
p b08-25-both-q8-32k-ub512 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_KV=q8_0 NQ_CTX=32768 NQ_UBATCH=512
p b08-25-both-q8-40k-ub256 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_KV=q8_0 NQ_CTX=40960 NQ_UBATCH=256
p b08-25-both-q4-64k-ub256 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_KV=q4_0 NQ_CTX=65536 NQ_UBATCH=256
p b08-25-both-q4-80k-ub256 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_KV=q4_0 NQ_CTX=81920 NQ_UBATCH=256
p b08-30-ngram-f16-8k-ub256 VARIANT=3.0 NQ_SPEC=ngram NQ_KV=f16 NQ_CTX=8192 NQ_UBATCH=256
p b08-30-ngram-q8-16k-ub256 VARIANT=3.0 NQ_SPEC=ngram NQ_KV=q8_0 NQ_CTX=16384 NQ_UBATCH=256
p b08-30-ngram-q8-24k-ub256 VARIANT=3.0 NQ_SPEC=ngram NQ_KV=q8_0 NQ_CTX=24576 NQ_UBATCH=256
p b08-30-ngram-q4-32k-ub256 VARIANT=3.0 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=32768 NQ_UBATCH=256
p b08-30-ngram-q4-48k-ub256 VARIANT=3.0 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=49152 NQ_UBATCH=256
p b08-30-ngram-q4-32k-ub128 VARIANT=3.0 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=32768 NQ_UBATCH=128
p b08-25-mm-ngram-q8-48k-ub256 VARIANT=2.5 NQ_MMPROJ=1 NQ_SPEC=ngram NQ_KV=q8_0 NQ_CTX=49152 NQ_UBATCH=256
p b08-25-mm-ngram-q4-96k-ub256 VARIANT=2.5 NQ_MMPROJ=1 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=98304 NQ_UBATCH=256
p b08-25-mm-both-q8-16k-ub256 VARIANT=2.5 NQ_MMPROJ=1 NQ_SPEC=both NQ_DRAFT_N=8 NQ_KV=q8_0 NQ_CTX=16384 NQ_UBATCH=256
p b08-30-mm-ngram-q4-8k-ub256 VARIANT=3.0 NQ_MMPROJ=1 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=8192 NQ_UBATCH=256
# the local Q4_K_M requant of the 0.8B draft (0.54 GB vs 0.82) with its K/V at q4_0
p b08-25-bothd4-q8-40k-ub256 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_DRAFT=/mnt/models/llm/qwen38-27b-nariq/local/Qwen3.5-0.8B-Q4_K_M-from-Q8_0-local.gguf NQ_KV_DRAFT=q4_0 NQ_KV=q8_0 NQ_CTX=40960 NQ_UBATCH=256
p b08-25-bothd4-q8-48k-ub256 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_DRAFT=/mnt/models/llm/qwen38-27b-nariq/local/Qwen3.5-0.8B-Q4_K_M-from-Q8_0-local.gguf NQ_KV_DRAFT=q4_0 NQ_KV=q8_0 NQ_CTX=49152 NQ_UBATCH=256
p b08-25-bothd4-q4-96k-ub256 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_DRAFT=/mnt/models/llm/qwen38-27b-nariq/local/Qwen3.5-0.8B-Q4_K_M-from-Q8_0-local.gguf NQ_KV_DRAFT=q4_0 NQ_KV=q4_0 NQ_CTX=98304 NQ_UBATCH=256
p b08-30-bothd4-q4-16k-ub256 VARIANT=3.0 NQ_SPEC=both NQ_DRAFT_N=8 NQ_DRAFT=/mnt/models/llm/qwen38-27b-nariq/local/Qwen3.5-0.8B-Q4_K_M-from-Q8_0-local.gguf NQ_KV_DRAFT=q4_0 NQ_KV=q4_0 NQ_CTX=16384 NQ_UBATCH=256
