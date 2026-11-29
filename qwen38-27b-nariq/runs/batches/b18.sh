# b17: codeeval (8 tasks, temp 0, thinking on at effort medium, 8000-token cap) + greedy prompts, 2.5 default.
set -u
cd "$(dirname "$0")/../.."
tools/srv.sh b18-25-default VARIANT=2.5 -- bash -c \
  "python3 -I ../scripts/codeeval.py --url http://127.0.0.1:8109 --out runs --label b18-25-default --max 8000 --effort medium | tail -9; python3 -I tools/greedy.py --label b18-25-default --out runs/greedy --max 300 | cut -c1-160; tools/mem.sh b18-25-default"
