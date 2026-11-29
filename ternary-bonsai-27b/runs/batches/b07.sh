# b07: refusal probe with thinking on (template default effort, 3000-token cap, temp 0): base vs baked uncensored.
cd "$(dirname "$0")/../.."
R='python3 -I ../scripts/refusal_probe.py --url http://127.0.0.1:$PORT --label $LABEL --out runs --max-tokens 3000 | tail -1'
C="TB_CTX=32768 TB_KV=f16 TB_SPEC=mtp TB_DRAFT_N=3"
date; tools/srv.sh b07-base-think $C -- bash -c "$R"
date; tools/srv.sh b07-unc-think VARIANT=uncensored $C -- bash -c "$R"
date
