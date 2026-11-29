# b16b: stock baselines again without the 8k prefill (run.sh's fit chose a 4,096-token window: b16 got HTTP 400 on 8k).
# Decode d0 thinking off / on and a 3k prefill; the card's command is rerun only if b16 shows it loaded.
set -u
cd "$(dirname "$0")/../.."
s() { l=$1; shift; tools/srv.sh "$l" "$@" -- bash -c "python3 -I tools/srvtest.py --label $l --reps 6 --max 256 --pp 3000 --depths 0; python3 -I tools/srvtest.py --label $l-think --think on --reps 6 --max 512 --depths 0; tools/mem.sh $l" || echo "SERVE_FAIL $l"; }
s b16b-30-stock VARIANT=3.0 NQ_PROFILE=stock
s b16b-25-stock VARIANT=2.5 NQ_PROFILE=stock
# what fit decides for run.sh's start line (no -ngl given, so llama-fit-params can report it)
export LD_LIBRARY_PATH=/mnt/scratch/envs/llama-build-cuda/lib
for v in 3.0 2.5; do
  /mnt/scratch/llama.cpp/nari-2644f7de4/bin/llama-fit-params -m /mnt/models/llm/qwen38-27b-nariq/nari-labs/Qwen3.8-27B-NariQ-${v}bpw.gguf --fit-target 2560 > runs/fit-params-stock-$v.txt 2>&1 < /dev/null
  echo "== fit $v"; grep -vE 'print_info|llama_model_loader' runs/fit-params-stock-$v.txt | tail -6
done
