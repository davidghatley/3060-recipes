# b01: first light. llama-bench decode/prefill on both files, then the cost of a k-token forward (k = 1..16, the
# verify-cost probe for speculation), then one server smoke test with greedy prompts (2.5 bpw, 16k f16).
set -u
cd "$(dirname "$0")/../.."
B=/mnt/scratch/llama.cpp/nari-2644f7de4/bin; W=/mnt/models/llm/qwen38-27b-nariq/nari-labs
export LD_LIBRARY_PATH=/mnt/scratch/envs/llama-build-cuda/lib
nvidia-smi --query-gpu=name,driver_version,clocks.max.sm,clocks.max.mem,power.limit,temperature.gpu --format=csv
for v in 2.5 3.0; do
  echo "== bench $v"
  timeout 600 $B/llama-bench -m $W/Qwen3.8-27B-NariQ-${v}bpw.gguf -ngl 99 -fa 1 -t 6 -p 512 -n 128 -r 3 -o md 2>&1 | grep -E '^\||error|failed'
  timeout 600 $B/llama-bench -m $W/Qwen3.8-27B-NariQ-${v}bpw.gguf -ngl 99 -fa 1 -t 6 -p 1,2,3,4,5,8,16 -n 0 -r 5 -o md 2>&1 | grep -E '^\||error|failed'
done
tools/srv.sh b01-smoke VARIANT=2.5 NQ_CTX=16384 NQ_KV=f16 -- bash -c 'python3 -I tools/greedy.py --label b01-smoke --n 4 --max 200; tools/mem.sh b01-smoke'
