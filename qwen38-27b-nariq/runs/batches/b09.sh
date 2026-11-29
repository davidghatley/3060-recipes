# b09: window load probes, round 3 (bracketing b08), plus mmproj on the CPU. Target: vram_now <= ~11.7 GB.
set -u
cd "$(dirname "$0")/../.."
p() { l=$1; shift; tools/srv.sh "$l" "$@" -- bash -c "python3 -I tools/srvtest.py --label $l --reps 1 --max 32 --depths 0 | tail -1; tools/mem.sh $l | grep MEM" || echo "PROBE_FAIL $l"; grep -E 'out of memory|failed to allocate' runs/server-$l.log | head -2; }
D4=/mnt/models/llm/qwen38-27b-nariq/local/Qwen3.5-0.8B-Q4_K_M-from-Q8_0-local.gguf
p b09-25-ngram-q8-48k-ub256 VARIANT=2.5 NQ_SPEC=ngram NQ_KV=q8_0 NQ_CTX=49152 NQ_UBATCH=256
p b09-25-ngram-q8-56k-ub256 VARIANT=2.5 NQ_SPEC=ngram NQ_KV=q8_0 NQ_CTX=57344 NQ_UBATCH=256
p b09-25-ngram-q8-64k-ub256 VARIANT=2.5 NQ_SPEC=ngram NQ_KV=q8_0 NQ_CTX=65536 NQ_UBATCH=256
p b09-25-ngram-q4-96k-ub256 VARIANT=2.5 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=98304 NQ_UBATCH=256
p b09-25-ngram-q4-112k-ub256 VARIANT=2.5 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=114688 NQ_UBATCH=256
p b09-25-ngram-q4-128k-ub128 VARIANT=2.5 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=131072 NQ_UBATCH=128
p b09-25-both-q8-32k-ub256 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_KV=q8_0 NQ_CTX=32768 NQ_UBATCH=256
p b09-25-both-q4-48k-ub256 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_KV=q4_0 NQ_CTX=49152 NQ_UBATCH=256
p b09-25-bothd4-q8-32k-ub256 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_DRAFT=$D4 NQ_KV_DRAFT=q4_0 NQ_KV=q8_0 NQ_CTX=32768 NQ_UBATCH=256
p b09-25-bothd4-q4-64k-ub256 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_DRAFT=$D4 NQ_KV_DRAFT=q4_0 NQ_KV=q4_0 NQ_CTX=65536 NQ_UBATCH=256
p b09-30-ngram-f16-12k-ub256 VARIANT=3.0 NQ_SPEC=ngram NQ_KV=f16 NQ_CTX=12288 NQ_UBATCH=256
p b09-30-ngram-q8-20k-ub256 VARIANT=3.0 NQ_SPEC=ngram NQ_KV=q8_0 NQ_CTX=20480 NQ_UBATCH=256
p b09-30-ngram-q4-40k-ub256 VARIANT=3.0 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=40960 NQ_UBATCH=256
p b09-30-bothd4-q4-8k-ub256 VARIANT=3.0 NQ_SPEC=both NQ_DRAFT_N=8 NQ_DRAFT=$D4 NQ_KV_DRAFT=q4_0 NQ_KV=q4_0 NQ_CTX=8192 NQ_UBATCH=256
p b09-25-mm-ngram-q8-16k-ub256 VARIANT=2.5 NQ_MMPROJ=1 NQ_SPEC=ngram NQ_KV=q8_0 NQ_CTX=16384 NQ_UBATCH=256
p b09-25-mm-ngram-q4-32k-ub256 VARIANT=2.5 NQ_MMPROJ=1 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=32768 NQ_UBATCH=256
p b09-25-mmcpu-ngram-q8-48k-ub256 VARIANT=2.5 NQ_MMPROJ=cpu NQ_SPEC=ngram NQ_KV=q8_0 NQ_CTX=49152 NQ_UBATCH=256
p b09-30-mmcpu-ngram-q4-32k-ub256 VARIANT=3.0 NQ_MMPROJ=cpu NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=32768 NQ_UBATCH=256
