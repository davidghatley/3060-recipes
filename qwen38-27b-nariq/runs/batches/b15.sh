# b15: 2.5 long part 2: needles at ~50% / ~95% and thinking-on decode.
set -u
cd "$(dirname "$0")/../.."
tools/srv.sh b15-25-long VARIANT=2.5 NQ_PROFILE=long -- bash -c \
  "python3 -I tools/srvtest.py --label b15-25-long --reps 0 --depths '' --needles 57344,108354 && python3 -I tools/srvtest.py --label b15-25-long-think --think on --reps 6 --max 512 --depths 0; tools/mem.sh b15-25-long"
