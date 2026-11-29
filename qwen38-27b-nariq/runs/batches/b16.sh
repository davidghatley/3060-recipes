# b16: stock baselines. 'stock' = the fork's run.sh line (fit picks the layout, mmproj on, --fit-target 2560);
# 'card' = the model card's command (-ngl 99 -c 131072 --jinja, mmproj on). Decode d0 off/on and prefill 8k.
set -u
cd "$(dirname "$0")/../.."
s() { l=$1; shift; tools/srv.sh "$l" "$@" -- bash -c "python3 -I tools/srvtest.py --label $l --reps 6 --max 256 --pp 8000 --depths 0 && python3 -I tools/srvtest.py --label $l-think --think on --reps 6 --max 512 --depths 0; tools/mem.sh $l" || echo "SERVE_FAIL $l"; grep -E 'out of memory|failed to allocate|n_ctx *=|fitting|llama_params_fit|offloaded' runs/server-$l.log | head -8; }
s b16-30-stock VARIANT=3.0 NQ_PROFILE=stock
s b16-25-stock VARIANT=2.5 NQ_PROFILE=stock
s b16-30-card VARIANT=3.0 NQ_PROFILE=card
s b16-25-card VARIANT=2.5 NQ_PROFILE=card
