# b17: codeeval (8 tasks, temp 0, thinking on at effort medium, 8000-token cap) + greedy prompts, 3.0 default.
set -u
cd "$(dirname "$0")/../.."
tools/srv.sh b17-30-default VARIANT=3.0 -- bash -c \
  "python3 -I ../scripts/codeeval.py --url http://127.0.0.1:8109 --out runs --label b17-30-default --max 8000 --effort medium | tail -9; python3 -I tools/greedy.py --label b17-30-default --out runs/greedy --max 300 | cut -c1-160; tools/mem.sh b17-30-default"
