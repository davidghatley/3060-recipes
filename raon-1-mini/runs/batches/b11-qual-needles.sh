# b11: qualification on the default profile (08: q8_0 KV, DFlash2 n 3, cache 4900, 262k): needles at 131k / 249k
# (~50% / ~95% of the window, also gives prefill near the window), then codeeval with thinking off
tools/run.sh q08-needles needles || echo "q08-needles FAILED"
env CODE_EFFORT=none tools/run.sh q08-code-nothink code || echo "q08-code-nothink FAILED"
