# b03: speculation and sampling levers on 2.5 bpw, 16k f16 K/V, thinking off. control / candidates / control.
# Each: 6 x 256-token code answers (srvtest code-0k) + 4 x 512-token code-edit answers (repeat-heavy).
set -u
cd "$(dirname "$0")/../.."
D=/mnt/models/llm/qwen3.5-4b-3d-coder/draft/Qwen3.5-0.8B-Q8_0.gguf
DF=/mnt/models/llm/kintsugi-27b/dflash-Qwen3.8-27B-Q4_0.gguf
t() { l=$1; shift; tools/srv.sh "$l" VARIANT=2.5 NQ_CTX=16384 NQ_KV=f16 "$@" -- bash -c \
  "python3 -I tools/srvtest.py --label $l --reps 6 --max 256 --depths 0 && python3 -I tools/srvtest.py --label $l --reps 0 --depths '' --edit 4 --max 512; tools/mem.sh $l"; }
t b03-ctl-a
t b03-ngram-mod "NQ_EXTRA=--spec-type ngram-mod"
t b03-draft08-n4 NQ_DRAFT=$D NQ_DRAFT_N=4
t b03-draft08-n8 NQ_DRAFT=$D NQ_DRAFT_N=8
t b03-bs "NQ_EXTRA=-bs"
t b03-ctl-b
# expected to be refused by the fork (drafter shares the target's trellis-coded embedding/head): one load attempt
tools/srv.sh b03-dflash VARIANT=2.5 NQ_CTX=8192 NQ_KV=f16 "NQ_EXTRA=-md $DF --spec-type draft-dflash -ngld 99" -- bash -c "python3 -I tools/srvtest.py --label b03-dflash --reps 2 --max 128 --depths 0" || echo "dflash: did not start"
grep -iE 'trellis|dflash|error|failed' runs/server-b03-dflash.log | head -8
