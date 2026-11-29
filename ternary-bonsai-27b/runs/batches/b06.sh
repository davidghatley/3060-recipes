# b06: uncensored variants vs base, 32k f16, MTP n=3 where the file has a head. Speed (x6 x256 think-off, x6 x512
# think-on) + refusal probe with thinking off (server --reasoning off, 400-token cap, temp 0). Read every answer.
cd "$(dirname "$0")/../.."
S='python3 -I tools/srvtest.py --label $LABEL --reps 6 --max 256 --depths 0; python3 -I tools/srvtest.py --label $LABEL-think --think on --reps 6 --max 512 --depths 0; tools/mem.sh $LABEL'
R='python3 -I ../scripts/refusal_probe.py --url http://127.0.0.1:$PORT --label $LABEL-nothink --out runs --max-tokens 400 | tail -1'
C="TB_CTX=32768 TB_KV=f16 TB_SPEC=mtp TB_DRAFT_N=3"
date; tools/srv.sh b06-base $C -- bash -c "$S"
date; tools/srv.sh b06-base-r $C TB_THINK=off -- bash -c "$R"
date; tools/srv.sh b06-unc VARIANT=uncensored $C -- bash -c "$S"
date; tools/srv.sh b06-unc-r VARIANT=uncensored $C TB_THINK=off -- bash -c "$R"
date; tools/srv.sh b06-uncmtp VARIANT=uncensored-mtp $C -- bash -c "$S"
date; tools/srv.sh b06-uncmtp-r VARIANT=uncensored-mtp $C TB_THINK=off -- bash -c "$R"
date; tools/srv.sh b06-lora VARIANT=lora $C -- bash -c "$S"
date; tools/srv.sh b06-lora-r VARIANT=lora $C TB_THINK=off -- bash -c "$R"
date
