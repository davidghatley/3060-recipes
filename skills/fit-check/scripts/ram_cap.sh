#!/usr/bin/env bash
# ram_cap.sh: run a command as if the machine had less RAM. No root needed (systemd user scope, cgroup v2).
#   ram_cap.sh 24G [--evict FILE]... <command...>
# The cap counts page cache, so memory-mapped weights are squeezed the way they are on a smaller machine.
# Swap is off inside the cap. If the command goes over, only it is killed (exit 137).
# --evict: drop FILE from the page cache first. Without it a warm weight file stays charged to whoever read it
#   earlier, the cap never sees it, and the test passes for the wrong reason. Give every file the launch line reads.
# Pick the cap as: target machine's RAM minus what its OS and desktop use (4-6 GB is typical).
# Afterwards check that it bound: the scope's memory.peak should be close to the cap.
set -euo pipefail
cap=${1:?cap, e.g. 24G}; shift
while [ "${1:-}" = --evict ]; do
  python3 -c 'import os,sys
fd=os.open(sys.argv[1],os.O_RDONLY); os.posix_fadvise(fd,0,0,os.POSIX_FADV_DONTNEED); os.close(fd)' "$(readlink -f "$2")"; shift 2
done
exec systemd-run --user --scope -q --unit="ramcap-$$-$(date +%s%N)" -p MemoryMax="$cap" -p MemorySwapMax=0 -- "$@"
