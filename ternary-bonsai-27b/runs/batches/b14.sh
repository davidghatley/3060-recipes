# b14: default profile quality: codeeval (8 tasks, temp 0, thinking on at effort medium, 8000 cap), greedy prompts,
# long answer; then the same codeeval on the uncensored variant with the grafted MTP head.
cd "$(dirname "$0")/../.."
E='python3 -I ../scripts/codeeval.py --url http://127.0.0.1:$PORT --out runs --label $LABEL --max 8000 --effort medium | tail -9; python3 -I tools/greedy.py --label $LABEL --out runs/greedy --max 300 | cut -c1-120; tools/mem.sh $LABEL'
date; tools/srv.sh b14-default -- bash -c "$E"
date; tools/srv.sh b14-uncmtp VARIANT=uncensored-mtp -- bash -c "$E"
date
