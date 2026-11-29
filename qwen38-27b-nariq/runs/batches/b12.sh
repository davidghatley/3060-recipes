# b12: qualification of the 2.5 bpw default profile (ngram-mod + Q4_K_M 0.8B draft n8, q4_0 K/V, 64k, ub 256).
set -u
cd "$(dirname "$0")/../.."
tools/srv.sh b12-25-default VARIANT=2.5 -- tools/measure.sh b12-25-default 65536 noeval
