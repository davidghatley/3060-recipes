# b05: KLD against the base PTQ1_0-mtp file on prism-b12232 (16 x 512-token chunks, wiki + code), all on GPU.
# No higher-precision reference exists on disk: these are differences from the default file/engine, not error vs FP16.
cd "$(dirname "$0")/../.."
date; tools/kld.sh base
date; tools/kld.sh q2-fork /mnt/models/llm/ternary-bonsai-27b/prism-ml/Ternary-Bonsai-2.5-27B-Q2_0-mtp.gguf
date; tools/kld.sh q2-master /mnt/models/llm/ternary-bonsai-27b/prism-ml/Ternary-Bonsai-2.5-27B-Q2_0-mtp.gguf /mnt/scratch/llama.cpp/master-225a5345b/bin
date; tools/kld.sh ptq-b12128 /mnt/models/llm/ternary-bonsai-27b/prism-ml/Ternary-Bonsai-2.5-27B-PTQ1_0-mtp.gguf /mnt/scratch/llama.cpp/prism-b12128-d7b289683/bin
date; tools/kld.sh kv-q8 /mnt/models/llm/ternary-bonsai-27b/prism-ml/Ternary-Bonsai-2.5-27B-PTQ1_0-mtp.gguf /mnt/scratch/llama.cpp/prism-b12232-f70247610/bin -ctk q8_0 -ctv q8_0
date; tools/kld.sh kv-q4 /mnt/models/llm/ternary-bonsai-27b/prism-ml/Ternary-Bonsai-2.5-27B-PTQ1_0-mtp.gguf /mnt/scratch/llama.cpp/prism-b12232-f70247610/bin -ctk q4_0 -ctv q4_0
date; tools/kld.sh uncensored /mnt/models/llm/ternary-bonsai-27b/atomicchat/Ternary-Bonsai-2.5-27B-Uncensored-PTQ1_0.gguf
date; tools/kld.sh lora /mnt/models/llm/ternary-bonsai-27b/prism-ml/Ternary-Bonsai-2.5-27B-PTQ1_0-mtp.gguf /mnt/scratch/llama.cpp/prism-b12232-f70247610/bin --lora-scaled /mnt/models/llm/ternary-bonsai-27b/atomicchat/Ternary-Bonsai-2.5-27B-Uncensored-LoRA.gguf:1.25
date
