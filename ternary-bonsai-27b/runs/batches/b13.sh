# b13: default profile (96k q8_0 + MTP n=3): prefill 8k/32k/90k, decode at 0 and 90k, think-on decode, needles 49k/93k.
cd "$(dirname "$0")/../.."
date; tools/srv.sh b13-default -- tools/measure.sh b13-default 98304 noeval
date
