#!/usr/bin/env python3
"""Per-label summary of runs/ledger.jsonl:  python3 -I tools/summ.py [label-substring ...]
Median / min / max decode tok/s of the gen rows (warm-up rows excluded), n, valid count, median wall s, TTFT,
plus the label's memory row and server startup (from runs/server-<label>.log 'ready' is in the batch log, not here)."""
import json, statistics, sys
from collections import defaultdict
from pathlib import Path

R = Path(__file__).resolve().parent.parent
rows = [json.loads(l) for l in (R / "runs" / "ledger.jsonl").open() if l.strip()]
want = sys.argv[1:]
gen, mem = defaultdict(list), {}
for r in rows:
    lab = r.get("label", "")
    if want and not any(w in lab for w in want):
        continue
    if r.get("case") == "gen" and not lab.endswith("-warm"):
        gen[lab].append(r)
    elif str(r.get("case", "")).startswith("mem-"):
        mem[lab] = r
for lab, g in gen.items():
    tps = [x["decode_tps"] for x in g if x.get("decode_tps")]
    m = mem.get(lab, {})
    print(f"{lab:28s} n={len(tps)} med={statistics.median(tps):6.2f} min={min(tps):6.2f} max={max(tps):6.2f} "
          f"valid={sum(1 for x in g if x.get('valid'))}/{len(g)} wall_med={statistics.median(x['wall_s'] for x in g):6.1f} "
          f"ttft_med={statistics.median(x['ttft_ms'] for x in g):6.0f}ms vram={m.get('server_vram_mib')} "
          f"rss={m.get('rss_hwm_mib')} cg={m.get('cgroup_peak_mib')}")
