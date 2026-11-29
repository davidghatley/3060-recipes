# b10: KL divergence. Reference = 3.0 bpw file, f16 K/V, fork build (no BF16 on disk). 16 x 512 tokens, wiki + code.
set -u
cd "$(dirname "$0")/../.."
M=/mnt/models/llm/qwen38-27b-nariq/nari-labs
tools/kld.sh base
tools/kld.sh floor-30-f16 $M/Qwen3.8-27B-NariQ-3.0bpw.gguf
tools/kld.sh 25-f16 $M/Qwen3.8-27B-NariQ-2.5bpw.gguf
tools/kld.sh 30-q8 $M/Qwen3.8-27B-NariQ-3.0bpw.gguf /mnt/scratch/llama.cpp/nari-2644f7de4/bin -ctk q8_0 -ctv q8_0
tools/kld.sh 30-q4 $M/Qwen3.8-27B-NariQ-3.0bpw.gguf /mnt/scratch/llama.cpp/nari-2644f7de4/bin -ctk q4_0 -ctv q4_0
tools/kld.sh 30-bf16 $M/Qwen3.8-27B-NariQ-3.0bpw.gguf /mnt/scratch/llama.cpp/nari-2644f7de4/bin -ctk bf16 -ctv bf16
tools/kld.sh 25-q8 $M/Qwen3.8-27B-NariQ-2.5bpw.gguf /mnt/scratch/llama.cpp/nari-2644f7de4/bin -ctk q8_0 -ctv q8_0
tools/kld.sh 25-q4 $M/Qwen3.8-27B-NariQ-2.5bpw.gguf /mnt/scratch/llama.cpp/nari-2644f7de4/bin -ctk q4_0 -ctv q4_0
df -h /mnt/scratch | tail -1
