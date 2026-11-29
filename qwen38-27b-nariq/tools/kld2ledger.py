"""Append one ledger row per runs/kld/<label>-<text>.log (llama-perplexity --kl-divergence output) to runs/ledger.jsonl.
    python3 -I tools/kld2ledger.py <batch>     e.g. b10 (rows get label <batch>-kld-<label>)"""
import glob, json, os, re, sys
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
batch = sys.argv[1]
pat = {"mean_kld": r"Mean\s+KLD:\s+([-\d.]+)", "kld_99": r"99\.0%\s+KLD:\s+([-\d.]+)",
       "same_top_pct": r"Same top p:\s+([-\d.]+)", "ppl_q": r"Mean PPL\(Q\)\s+:\s+([-\d.]+)",
       "ppl_base": r"Mean PPL\(base\)\s+:\s+([-\d.]+)", "ppl_ratio": r"Mean PPL\(Q\)/PPL\(base\)\s+:\s+([-\d.]+)"}
rows = []
for f in sorted(glob.glob(os.path.join(R, "runs", "kld", "*.log"))):
    name = os.path.basename(f)[:-4]
    if name.startswith("base-"): continue
    label, text = name.rsplit("-", 1)
    s = open(f, errors="replace").read()
    d = {"label": f"{batch}-kld-{label}", "case": f"kld-{text}", "source": f"runs/kld/{name}.log"}
    for k, p in pat.items():
        m = re.search(p, s)
        if m: d[k] = float(m.group(1))
    if "mean_kld" in d: rows.append(d)
with open(os.path.join(R, "runs", "ledger.jsonl"), "a") as out:
    for d in rows: out.write(json.dumps(d) + "\n")
print(len(rows), "rows")
