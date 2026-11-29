"""Copy llama-bench results from a batch log into runs/ledger.jsonl (one row per md table line), so every
llama-bench number in PLAN.md / RESULTS.md has a ledger row. Re-running for the same batch replaces nothing: it
skips a batch that already has rows.
    python3 -I tools/bench2ledger.py runs/batches/b01.log [...]
Row: {"label": "<batch>-bench", "case": "lb-<test>", "cmd": "<the ## llama-bench line above>", "tps": .., "sd": ..}
"""
import json, os, re, sys
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
led = os.path.join(R, "runs", "ledger.jsonl")
have = {json.loads(l).get("label") for l in open(led) if l.strip()} if os.path.exists(led) else set()
out = open(led, "a")
for path in sys.argv[1:]:
    b = os.path.basename(path).split(".")[0]
    label = f"{b}-bench"
    if label in have:
        print("skip", label); continue
    cmd, n = "", 0
    for line in open(path):
        if line.startswith("## llama-bench") or line.startswith("== bench"):
            cmd = line[3:].strip()
        m = re.match(r"\|\s*qwen35.*\|\s*([^|]+?)\s*\|\s*([\d.]+) ± ([\d.]+) \|\s*$", line)
        if m:
            cols = [c.strip() for c in line.strip().strip("|").split("|")]
            rec = {"label": label, "case": "lb-" + m.group(1).replace(" ", ""), "cmd": cmd, "cols": cols,
                   "tps": float(m.group(2)), "sd": float(m.group(3))}
            out.write(json.dumps(rec) + "\n"); n += 1
    print(label, n, "rows")
