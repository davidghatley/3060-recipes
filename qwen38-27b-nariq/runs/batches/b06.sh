# b06: window load probes. Each config: start, one short request (warm-up + 1 x 32-token code answer), VRAM, stop.
# Loading reserves the worst-case compute graph, so a config that loads and answers is a window candidate; the
# chosen ones then get the deep-decode and needle gates (b07+).
set -u
cd "$(dirname "$0")/../.."
p() { l=$1; shift; tools/srv.sh "$l" "$@" -- bash -c "python3 -I tools/srvtest.py --label $l --reps 1 --max 32 --depths 0 | tail -1; tools/mem.sh $l | grep MEM" || echo "PROBE_FAIL $l"; grep -E 'out of memory|failed to allocate' runs/server-$l.log | head -2; }
p b06-25-both-q8-48k-ub512 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_KV=q8_0 NQ_CTX=49152 NQ_UBATCH=512
p b06-25-both-q8-64k-ub512 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_KV=q8_0 NQ_CTX=65536 NQ_UBATCH=512
p b06-25-both-q8-64k-ub256 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_KV=q8_0 NQ_CTX=65536 NQ_UBATCH=256
p b06-25-both-q4-128k-ub256 VARIANT=2.5 NQ_SPEC=both NQ_DRAFT_N=8 NQ_KV=q4_0 NQ_CTX=131072 NQ_UBATCH=256
p b06-25-ngram-q8-96k-ub256 VARIANT=2.5 NQ_SPEC=ngram NQ_KV=q8_0 NQ_CTX=98304 NQ_UBATCH=256
p b06-25-ngram-q4-196k-ub256 VARIANT=2.5 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=196608 NQ_UBATCH=256
p b06-25-ngram-f16-32k-ub512 VARIANT=2.5 NQ_SPEC=ngram NQ_KV=f16 NQ_CTX=32768 NQ_UBATCH=512
p b06-30-ngram-f16-16k-ub256 VARIANT=3.0 NQ_SPEC=ngram NQ_KV=f16 NQ_CTX=16384 NQ_UBATCH=256
p b06-30-ngram-q8-32k-ub256 VARIANT=3.0 NQ_SPEC=ngram NQ_KV=q8_0 NQ_CTX=32768 NQ_UBATCH=256
p b06-30-ngram-q4-64k-ub256 VARIANT=3.0 NQ_SPEC=ngram NQ_KV=q4_0 NQ_CTX=65536 NQ_UBATCH=256
p b06-30-both-q4-32k-ub256 VARIANT=3.0 NQ_SPEC=both NQ_DRAFT_N=8 NQ_KV=q4_0 NQ_CTX=32768 NQ_UBATCH=256
p b06-30-both-q8-16k-ub256 VARIANT=3.0 NQ_SPEC=both NQ_DRAFT_N=8 NQ_KV=q8_0 NQ_CTX=16384 NQ_UBATCH=256
