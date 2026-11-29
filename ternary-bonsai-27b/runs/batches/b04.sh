# b04: PrismML "testing build" env knobs (prism-b12232, opt-in) under the MTP n=3 config, 32k f16.
# Card set for the 4090: LLAMA_MTP_PREFILL_LEAN=1 GGML_CUDA_GDN_L8P=1 GGML_CUDA_FWHT_MMQ=1 GGML_CUDA_FWHT_MMQ_GLU=1.
cd "$(dirname "$0")/../.."
T='python3 -I tools/srvtest.py --label $LABEL --reps 6 --max 256 --pp 8000,30000 --depths 0; python3 -I tools/srvtest.py --label $LABEL-think --think on --reps 6 --max 512 --depths 0; python3 -I tools/greedy.py --label $LABEL --out runs/greedy --max 200 --n 3 | cut -c1-160; tools/mem.sh $LABEL'
C="TB_CTX=32768 TB_KV=f16 TB_SPEC=mtp TB_DRAFT_N=3"
K="LLAMA_MTP_PREFILL_LEAN=1 GGML_CUDA_GDN_L8P=1 GGML_CUDA_FWHT_MMQ=1 GGML_CUDA_FWHT_MMQ_GLU=1"
date; tools/srv.sh b04-ctl-a $C -- bash -c "$T"
date; tools/srv.sh b04-knobs $C $K -- bash -c "$T"
date; tools/srv.sh b04-ctl-b $C -- bash -c "$T"
date; tools/srv.sh b04-fwht $C GGML_CUDA_FWHT_MMQ=1 GGML_CUDA_FWHT_MMQ_GLU=1 -- bash -c "$T"
date; tools/srv.sh b04-gdn $C GGML_CUDA_GDN_L8P=1 -- bash -c "$T"
date; tools/srv.sh b04-ctl-c $C -- bash -c "$T"
date
