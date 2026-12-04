# Less system RAM, simulated with a cgroup cap that counts page cache (no swap). Default profile each time.
M=$HOME/anime-pipeline/tools/memcap
$M 26G tools/run.sh r26-default speed -lv 4;  echo "exit r26-default $?"
$M 22G tools/run.sh r22-default speed -lv 4;  echo "exit r22-default $?"
$M 22G tools/run.sh r22-cram0 speed -lv 4 --cache-ram 0;  echo "exit r22-cram0 $?"
$M 18G tools/run.sh r18-default speed -lv 4;  echo "exit r18-default $?"
$M 14G tools/run.sh r14-default speed -lv 4;  echo "exit r14-default $?"
tools/run.sh m11-ctl-g speed -lv 4;  echo "exit m11-ctl-g $?"
