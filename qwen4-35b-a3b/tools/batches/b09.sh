# Less system RAM, second try: b08 was void (the weights were already in page cache charged to an earlier cgroup, so the
# caps never bound: memory.peak 3-9 GB against 26 GB RSS). Evict the weight files first so the capped scope pays for them.
M=$R_SKILL/ram_cap.sh; EV=""; for f in /mnt/models/llm/qwen4-35b-a3b/unsloth/*.gguf; do EV="$EV --evict $f"; done
$M 26G $EV tools/run.sh r26e-default speed -lv 4;  echo "exit r26e-default $?"
$M 22G $EV tools/run.sh r22e-default speed -lv 4;  echo "exit r22e-default $?"
$M 18G $EV tools/run.sh r18e-default speed -lv 4;  echo "exit r18e-default $?"
$M 14G $EV tools/run.sh r14e-default speed -lv 4;  echo "exit r14e-default $?"
$M 44G $EV tools/run.sh r44e-ctl speed -lv 4;  echo "exit r44e-ctl $?"
