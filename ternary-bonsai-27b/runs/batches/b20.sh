# b20: load probes for the serve.sh fallbacks not yet measured: q2 full (131k q4_0, no MTP), long + mmproj (131k q4_0 + MTP),
# uncensored-mtp default + mmproj (64k). One image test or decode each.
cd "$(dirname "$0")/../.."
T='python3 -I tools/srvtest.py --label $LABEL --reps 3 --max 128 --depths 2000; tools/mem.sh $LABEL'
I='python3 -I tools/image_test.py --label $LABEL | grep -E "found|answer"; tools/mem.sh $LABEL'
date; tools/srv.sh b20-q2-full VARIANT=q2 TB_PROFILE=full -- bash -c "$T"
date; tools/srv.sh b20-long-mmproj TB_PROFILE=long TB_MMPROJ=1 -- bash -c "$I"
date; tools/srv.sh b20-uncmtp-mmproj VARIANT=uncensored-mtp TB_MMPROJ=1 -- bash -c "$I"
date
