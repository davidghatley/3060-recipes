# b02: llama-bench exploration (one lever per line, md output).
#  a) 3.0 bpw: the pp512 compute buffer failed in b01 at ub 512; try ub 128/256, and tg128 alone
#  b) 2.5 bpw threads for decode (-t 1/2/6; the card uses -t 1 -tb 16; the embedding is decoded on the CPU)
#  c) 2.5 bpw K/V types for decode at 16k depth (f16, bf16, q8_0, q4_0)
#  d) 2.5 bpw prefill 8k at ub 256/512/1024
set -u
cd "$(dirname "$0")/../.."
B=/mnt/scratch/llama.cpp/nari-2644f7de4/bin; W=/mnt/models/llm/qwen38-27b-nariq/nari-labs
export LD_LIBRARY_PATH=/mnt/scratch/envs/llama-build-cuda/lib
lb() { echo "## llama-bench $*"; timeout 900 $B/llama-bench -ngl 99 -fa 1 -o md "$@" 2>&1 | grep -E '^\| q|error|failed|alloc'; }
M3=$W/Qwen3.8-27B-NariQ-3.0bpw.gguf; M25=$W/Qwen3.8-27B-NariQ-2.5bpw.gguf
lb -m $M3 -p 0 -n 128 -r 3
lb -m $M3 -p 512 -n 0 -r 2 -ub 128,256
lb -m $M25 -p 0 -n 128 -r 3 -t 6
lb -m $M25 -p 0 -n 128 -r 3 -t 1
lb -m $M25 -p 0 -n 128 -r 3 -t 2
lb -m $M25 -p 0 -n 128 -r 3 -t 6
for kv in f16 bf16 q8_0 q4_0; do lb -m $M25 -p 0 -n 64 -d 16384 -r 2 -ctk $kv -ctv $kv; done
lb -m $M25 -p 8192 -n 0 -r 2 -ub 256,512,1024
nvidia-smi --query-gpu=temperature.gpu,clocks.sm --format=csv
