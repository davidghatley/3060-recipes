#!/usr/bin/env python3
"""Rosetta's own decompilation test against a local llama-server: Ghidra pseudo-C in, C out, compiled and run.

    decompile.py gen      --src ROSETTA_REPO --dataset eval_humaneval_track_b.jsonl --n 32 --effort 0.35 --out gen.jsonl
    decompile.py score    --src ROSETTA_REPO --dataset ... --gen gen.jsonl --out scored.jsonl
    decompile.py selftest --src ROSETTA_REPO --dataset ... --n 32 --out selftest.json   (no model: scores the reference C and raw Ghidra)

`gen` needs the server (PORT, default 8113) and no compiler; `score` needs clang and bubblewrap and no server, so the GPU is
held only while tokens are generated. Both are resumable: rows already in --out are skipped.

What is Rosetta's and what is this file's:
- the prompt (train/prompts.py through eval/eval_suite.py's _build_row_cleanup_messages), the answer extraction, the
  sandboxed compile-and-run against the benchmark's shipped tests and the differential fuzz check
  (eval_suite._eval_one_row_worker, verifier/) are Rosetta's code at the pinned commit, imported unchanged. eval_suite
  imports the Tinker client at module level; it is replaced by empty stand-ins here because nothing is sampled from Tinker.
- sampling is this file: the server's own chat template renders the prompt (/apply-template with the reasoning effort),
  /completion generates at temperature 0, and "budget forcing" is redone the way eval_suite does it: if the token limit is
  hit before the answer starts, the thinking is closed with Rosetta's sentence and the model gets 1,600 more tokens.
The flags match the README's Track B command: no signature, parameter registers and disassembly in the prompt.
"""
import statistics
import argparse, json, os, sys, time, types, urllib.request
from pathlib import Path

TOK_TEXT, TOK_THINK, TOK_END_MSG, TOK_END_SAMPLING = 200004, 200008, 200010, 200006
CLOSE_THINK = "\nI have traced the complete logic. Final clean C function:\n"      # eval_suite.py, budget forcing


def load_rosetta(src):
    for name in ("tinker", "tinker.types", "tinker_cookbook", "tinker_cookbook.renderers", "tinker_cookbook.renderers.tml_v0",
                 "tinker_cookbook.tokenizer_utils"):
        sys.modules[name] = types.ModuleType(name)
    sys.modules["tinker"].types = sys.modules["tinker.types"]
    sys.modules["tinker_cookbook"].renderers = sys.modules["tinker_cookbook.renderers"]
    sys.modules["tinker_cookbook.renderers.tml_v0"].TmlV0Renderer = object
    sys.modules["tinker_cookbook.tokenizer_utils"].get_tokenizer = None
    sys.path.insert(0, str(src))
    from eval import eval_suite
    return eval_suite


def pick(rows, n, offset=0):
    """n rows evenly spaced over the file (deterministic), starting at `offset`."""
    if n <= 0 or n >= len(rows): return rows
    return [rows[(offset + (i * len(rows)) // n) % len(rows)] for i in range(n)]


def post(port, path, body, timeout=3600):
    req = urllib.request.Request(f"http://127.0.0.1:{port}{path}", json.dumps(body).encode(), {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.load(r)


def done_ids(path):
    if not Path(path).exists(): return set()
    return {json.loads(l)["task_id"] for l in open(path) if l.strip()}


def gen(a, es, rows):
    import threading
    from concurrent.futures import ThreadPoolExecutor
    port = a.port
    have = done_ids(a.out)
    close = post(port, "/tokenize", {"content": CLOSE_THINK, "add_special": False})["tokens"] + [TOK_TEXT]
    out = open(a.out, "a"); lock = threading.Lock()
    todo = [(i, r) for i, r in enumerate(rows) if r["task_id"] not in have]
    if a.max_new and len(todo) > a.max_new:
        print(f"{len(todo)} rows left, doing {a.max_new} (--max-new); run again to continue", flush=True); todo = todo[:a.max_new]

    def one(job):
        i, row = job
        msgs = es._build_row_cleanup_messages(row, no_signature=True, include_param_regs=True, include_asm=True, drop_rodata=False)
        prompt = post(port, "/apply-template", {"messages": msgs, "chat_template_kwargs": {"reasoning_effort": a.effort}})["prompt"]
        t0 = time.time()
        r = post(port, "/completion", {"prompt": prompt, "n_predict": a.max_tokens, "temperature": 0, "return_tokens": True,
                                       "cache_prompt": False})
        toks = r["tokens"]; n_tok = r["tokens_predicted"]; forced = 0; r2 = None
        if TOK_TEXT in toks:
            cut = len(toks) - 1 - toks[::-1].index(TOK_TEXT)
            ans = [t for t in toks[cut + 1:] if t not in (TOK_END_MSG, TOK_END_SAMPLING)]
            text = post(port, "/detokenize", {"tokens": ans})["content"]
            n_think = cut
        else:
            n_think = len(toks); text = ""
            if len(toks) >= 32:                                           # budget forcing, as eval_suite does it
                clean = list(toks)
                while clean and clean[-1] in (TOK_END_SAMPLING, TOK_END_MSG): clean.pop()
                forced = 1
                r2 = post(port, "/completion", {"prompt": [prompt] + clean + close, "n_predict": 1600, "temperature": 0,
                                                "return_tokens": True, "cache_prompt": True})
                text = r2["content"]; n_tok += r2["tokens_predicted"]
        tm = r.get("timings", {})
        rec = {"task_id": row["task_id"], "opt": row.get("opt") or row.get("opt_level") or "", "effort": a.effort,
               "prompt_tokens": r.get("tokens_evaluated"), "tokens": n_tok, "thinking_tokens": n_think, "budget_forced": forced,
               "stop_type": r.get("stop_type"), "stop_type_forced": (r2 or {}).get("stop_type"),
               "decode_tps": tm.get("predicted_per_second"), "prefill_tps": tm.get("prompt_per_second"),
               "wall_s": round(time.time() - t0, 1), "parallel": a.parallel, "last_tokens": toks[-4:], "text": text}
        with lock:
            out.write(json.dumps(rec) + "\n"); out.flush()
            print(f"[{i + 1}/{len(rows)}] {row['task_id']} {rec['opt']}  prompt {rec['prompt_tokens']}  out {n_tok} (think {n_think}"
                  f"{', forced' if forced else ''})  {rec['decode_tps'] and round(rec['decode_tps'], 1)} tok/s  {rec['wall_s']}s", flush=True)
        return n_tok

    t0 = time.time()
    with ThreadPoolExecutor(max(1, a.parallel)) as ex:
        total = sum(ex.map(one, todo))
    dt = time.time() - t0
    if todo:
        print(json.dumps({"case": "decompile-gen", "rows": len(todo), "parallel": a.parallel, "effort": a.effort, "output_tokens": total,
                          "wall_s": round(dt, 1), "tokens_per_s_overall": round(total / dt, 2),
                          "functions_per_hour": round(3600 * len(todo) / dt, 1)}), flush=True)


def summary(es, recs, name):
    s = es.summarize_results(recs, name)
    keep = ("n_total", "n_shipped", "ship_re_com_pct", "ship_re_exe_pct", "n_fuzz", "fuzz_build_pct", "fuzz_matched_pct", "by_opt")
    return {k: s[k] for k in keep}


def score(a, es, rows):
    by_id = {r["task_id"]: r for r in rows}
    gens = [json.loads(l) for l in open(a.gen) if l.strip()]
    have = done_ids(a.out)
    out = open(a.out, "a")
    for g in gens:
        if g["task_id"] in have or g["task_id"] not in by_id: continue
        rec = es._eval_one_row_worker(by_id[g["task_id"]], [g["text"]])
        rec.update({k: g.get(k) for k in ("tokens", "thinking_tokens", "budget_forced", "decode_tps", "wall_s", "effort", "parallel")})
        out.write(json.dumps(rec) + "\n"); out.flush()
        x = rec["greedy"]
        print(f"{rec['task_id']} {rec['opt']}  tests {'pass' if x['ship_passed'] else 'FAIL'}  fuzz "
              f"{'match' if x['fuzz_all_match'] else ('diff' if x['fuzz_applicable'] else 'n/a')}  {g['tokens']} tok", flush=True)
    out.close()
    recs = [json.loads(l) for l in open(a.out) if l.strip()]
    s = summary(es, recs, Path(a.dataset).stem)
    tk = sorted(r["tokens"] for r in recs)
    s.update(mean_tokens=round(sum(tk) / len(tk), 1), median_tokens=statistics.median(tk), budget_forced=sum(r["budget_forced"] for r in recs),
             total_wall_s=round(sum(r["wall_s"] for r in recs), 1), effort=recs[0]["effort"],
             tests_passed=sum(r["greedy"]["ship_passed"] for r in recs), fuzz_matched=sum(r["greedy"]["fuzz_all_match"] for r in recs))
    Path(a.out).with_suffix(".summary.json").write_text(json.dumps(s, indent=1) + "\n")
    print(json.dumps(s))


def selftest(a, es, rows):
    """The verifier on this machine: the benchmark's reference C must pass, raw Ghidra output mostly must not."""
    res = {}
    for name, key, raw in (("reference_c", "ref_code", False), ("raw_ghidra", "ghidra_pseudo", True)):
        recs = [es._eval_one_row_worker(r, [r[key]], is_raw_ghidra=raw) for r in rows]
        res[name] = summary(es, recs, Path(a.dataset).stem)
        res[name]["failed"] = [r["task_id"] for r in recs if not r["greedy"]["ship_passed"]][:40]
        print(name, json.dumps({k: v for k, v in res[name].items() if k not in ("by_opt", "failed")}), flush=True)
    Path(a.out).write_text(json.dumps(res, indent=1) + "\n")


ap = argparse.ArgumentParser()
ap.add_argument("mode", choices=["gen", "score", "selftest"])
ap.add_argument("--src", required=True, help="checkout of HACKE-RC/rosetta at the commit named in RESULTS.md")
ap.add_argument("--dataset", required=True); ap.add_argument("--out", required=True)
ap.add_argument("--gen", default=""); ap.add_argument("--n", type=int, default=32); ap.add_argument("--offset", type=int, default=0)
ap.add_argument("--effort", type=float, default=0.35); ap.add_argument("--max-tokens", type=int, default=10240)
ap.add_argument("--max-new", type=int, default=0, help="gen: stop after this many new rows (keeps one GPU turn short)")
ap.add_argument("--parallel", type=int, default=1, help="gen: requests in flight (the server needs as many slots, -np)")
ap.add_argument("--port", type=int, default=int(os.environ.get("PORT", 8113)))
a = ap.parse_args()
es = load_rosetta(Path(a.src).resolve())
rows = pick([json.loads(l) for l in open(a.dataset) if l.strip()], a.n, a.offset)
Path(a.out).parent.mkdir(parents=True, exist_ok=True)
{"gen": gen, "score": score, "selftest": selftest}[a.mode](a, es, rows)
