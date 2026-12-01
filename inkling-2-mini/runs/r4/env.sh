# shared settings for the round-4 batches (default build -> stock master f6d944f6d); sourced by the batch scripts
R=/home/davidhatley/Projects/3060-recipes/inkling-2-mini
export INK_PORT=8111 INK_LOGDIR=$R/runs/r4
export INK_BIN=${INK_BIN:-/mnt/scratch/llama.cpp/master-f6d944f6d/bin}
cd $R
# CPU idle % over 2 s (the speed runs record it; bench.sh's check)
idle() { local a b; read -r _ a1 a2 a3 a4 a5 a6 a7 _ < /proc/stat; sleep 2; read -r _ b1 b2 b3 b4 b5 b6 b7 _ < /proc/stat
  local tot=$(( (b1+b2+b3+b4+b5+b6+b7)-(a1+a2+a3+a4+a5+a6+a7) )); echo $(( 100*(b4-a4)/(tot>0?tot:1) )); }
# lever run: pp 8k x2 + code decode at 0 context x6.  usage: lever <label> [env assignments...]; LEVER_TEST overrides the test (@L@ = the run's label)
# A sampler records CPU idle every 5 s while the run lasts (the server's own load included, ~60% busy on 6 of 12 threads at
# decode, so the floor on a quiet host is ~45% idle); if any sample is below LEVER_MIN_IDLE (default 40) the run is retried
# under a new label suffix (-r2, -r3), and the voided label is listed in runs/r4/void.txt.
lever() { local base=$1; shift; local try l mn
  for try in 1 2 3; do l=$base; [ $try -gt 1 ] && l=$base-r$try
    for _ in $(seq 150); do [ "$(idle)" -ge 90 ] && break; sleep 10; done   # at most ~30 min inside the lock
    : > $INK_LOGDIR/idle-$l.txt; ( while true; do idle >> $INK_LOGDIR/idle-$l.txt; sleep 3; done ) & local smp=$!
    echo "== $l start $(date +%T)"
    local t=${LEVER_TEST:-python3 -I tools/srvtest.py --label @L@ --reps 6 --pp 8000 --depths 0}
    env "$@" INK_TEST="${t//@L@/$l}" tools/serverrun.sh $l || echo "FAIL $l"
    kill $smp 2>/dev/null; wait $smp 2>/dev/null
    mn=$(sort -n $INK_LOGDIR/idle-$l.txt | head -1); echo "== $l end $(date +%T) min-cpu-idle ${mn}%"
    [ "${mn:-0}" -ge "${LEVER_MIN_IDLE:-40}" ] && return 0
    echo "$l void: min cpu idle ${mn}% during the run" | tee -a $INK_LOGDIR/void.txt
  done; }
