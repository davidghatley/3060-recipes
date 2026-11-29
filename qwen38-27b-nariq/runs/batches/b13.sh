# b13: qualification of the 3.0 bpw default profile (ngram-mod, q4_0 K/V, 40k, ub 256), then 3.0 fast (draft, 8k).
set -u
cd "$(dirname "$0")/../.."
tools/srv.sh b13-30-default VARIANT=3.0 -- tools/measure.sh b13-30-default 40960 noeval
tools/srv.sh b13-30-fast VARIANT=3.0 NQ_PROFILE=fast -- tools/measure.sh b13-30-fast 8192 noeval
