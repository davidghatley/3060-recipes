#!/usr/bin/env bash
# Drop weight files from the page cache, so the next server start is charged for reading them (a true RAM peak, and a
# memory cap that really binds). Default: the merged Rosetta file.   tools/evict.sh [FILE...]
set -euo pipefail
[ $# -gt 0 ] || set -- /mnt/models/llm/rosetta/local/Rosetta-IQ4_NL.gguf
for f in "$@"; do
  python3 -I -c 'import os,sys
fd=os.open(sys.argv[1],os.O_RDONLY); os.posix_fadvise(fd,0,0,os.POSIX_FADV_DONTNEED); os.close(fd)' "$(readlink -f "$f")"
done
