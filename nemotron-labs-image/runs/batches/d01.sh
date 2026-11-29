# d01: NVIDIA L24SQ decoder on the 3060 (no generator running). 1024x1024 reference, 5 decodes each.
P=tools/py.sh; I=runs/decoder/atomicchat-Q4_K_M-seed42.png
$P tools/decoder_bench.py --image $I --device cuda --dtype bf16 --reps 5 --label d01-cuda-bf16 --out runs/decoder/recon-cuda-bf16.png
$P tools/decoder_bench.py --image $I --device cuda --dtype fp32 --reps 5 --label d01-cuda-fp32 --out runs/decoder/recon-cuda-fp32.png
$P tools/decoder_bench.py --image $I --device cuda --dtype bf16 --reps 5 --drop-encoder --label d01-cuda-bf16-decoderonly
$P tools/decoder_bench.py --image $I --device cpu --dtype bf16 --reps 3 --label d01-cpu-bf16 --out runs/decoder/recon-cpu-bf16.png
$P tools/decoder_bench.py --image $I --device cpu --dtype fp32 --reps 3 --label d01-cpu-fp32 --out runs/decoder/recon-cpu-fp32-quiet.png
