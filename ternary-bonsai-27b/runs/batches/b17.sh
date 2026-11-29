# b17: long profile needles at ~50% and ~95% of 196,608 (each prompt is a cold prefill: near-window prefill rate).
cd "$(dirname "$0")/../.."
date; tools/srv.sh b17-long TB_PROFILE=long -- bash -c 'python3 -I tools/srvtest.py --label $LABEL --reps 0 --depths "" --needles 98304,186000; tools/mem.sh $LABEL'
date
