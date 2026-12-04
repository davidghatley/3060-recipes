"""Tokens and wall-clock time to a finished answer, for a running llama-server (stdlib only).

    python3 -I tools/effort_ab.py --url http://127.0.0.1:8111 --label NAME --effort high --out runs

Caveling's claim is fewer reasoning tokens for the same answers, so this sends the same fixed questions (12 with one
checkable answer, plus the 8 tasks of scripts/codeeval.py) to the finetune and to its base at the same effort, sampler
and seed, and records per question: correct or not, reasoning tokens, total output tokens, wall seconds.
Sampler is the card's (temperature 1.0, top_p 1.0); every request is capped with max_tokens.
Writes <out>/effort-<label>.json and prints one summary line.
"""
import argparse, json, os, re, runpy, subprocess, sys, tempfile, time, urllib.request

MATH = [
    ("arith", "What is 17*23 + 19*31?", "980"),
    ("divisors", "How many positive divisors does 360 have?", "24"),
    ("modpow", "What is the remainder when 7^100 is divided by 13?", "9"),
    ("sum35", "What is the sum of all integers from 1 to 200 inclusive that are divisible by 3 or by 5?", "9368"),
    ("banana", "How many distinct arrangements are there of the letters of the word BANANA?", "60"),
    ("fact1000", "What is the smallest positive integer n such that n! is divisible by 1000?", "15"),
    ("dice8", "Two fair six-sided dice are rolled. What is the probability that the sum is 8? Give a reduced fraction a/b.", "5/36"),
    ("gcd", "What is the greatest common divisor of 1071 and 462?", "21"),
    ("squares", "How many squares of any size are there on a standard 8x8 chessboard?", "204"),
    ("binary", "Write the decimal number 2026 in binary.", "11111101010"),
    ("zeros", "How many trailing zeros does 100! have?", "24"),
    ("trains", "Two trains start 300 km apart and travel toward each other at 70 km/h and 80 km/h. After how many hours do they meet?", "2"),
]


def post(url, path, body, timeout=3600):
    req = urllib.request.Request(url + path, json.dumps(body).encode(), {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read())


def ntok(url, text):
    return len(post(url, "/tokenize", {"content": text})["tokens"]) if text else 0


def run_code(block, tests):
    with tempfile.TemporaryDirectory() as td:
        p = os.path.join(td, "t.py")
        open(p, "w").write(block + "\n\n" + tests + "\n")
        try:
            return subprocess.run([sys.executable, "-I", p], cwd=td, capture_output=True, text=True, timeout=10).returncode == 0
        except subprocess.TimeoutExpired:
            return False


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", required=True); ap.add_argument("--label", required=True); ap.add_argument("--out", required=True)
    ap.add_argument("--effort", default="high"); ap.add_argument("--max", type=int, default=8192)
    ap.add_argument("--seed", type=int, default=42); ap.add_argument("--only", default="", help="math or code")
    a = ap.parse_args()
    here = os.path.dirname(os.path.abspath(__file__))
    sys.argv = ["codeeval.py", "--help"]  # never reached: only the TASKS list is read, by parsing the source
    src = open(os.path.join(here, "..", "..", "scripts", "codeeval.py")).read()
    ns = {}
    exec(src[src.index("TASKS = ["):src.index("ap = argparse")], ns)
    items = []
    if a.only != "code":
        items += [("math", n, q + " Finish with a line of the form ANSWER: <value>.", ans) for n, q, ans in MATH]
    if a.only != "math":
        items += [("code", n, q + " Output only one Python code block.", t) for n, q, t in ns["TASKS"]]
    res = []
    for kind, name, prompt, key in items:
        body = {"messages": [{"role": "user", "content": prompt}], "max_tokens": a.max, "temperature": 1.0, "top_p": 1.0,
                "seed": a.seed, "cache_prompt": False, "chat_template_kwargs": {"reasoning_effort": a.effort}}
        t0 = time.time()
        d = post(a.url, "/v1/chat/completions", body)
        wall = time.time() - t0
        c = d["choices"][0]; m = c["message"]
        text = m.get("content") or ""; think = m.get("reasoning_content") or ""
        if kind == "math":
            got = re.findall(r"ANSWER:\s*\**\s*([^\s*]+)", text)
            ok = bool(got) and got[-1].strip().rstrip(".").replace("\\", "") == key
        else:
            blocks = re.findall(r"```(?:python|py)?\n(.*?)```", text, re.S)
            ok = bool(blocks) and run_code(blocks[-1], key)
        tm = d.get("timings", {})
        r = {"kind": kind, "task": name, "pass": ok, "finish": c.get("finish_reason"), "out_tokens": tm.get("predicted_n"),
             "reasoning_tokens": ntok(a.url, think), "answer_tokens": ntok(a.url, text),
             "decode_tps": round(tm.get("predicted_per_second", 0), 2), "wall_s": round(wall, 1), "answer_tail": text[-200:]}
        res.append(r)
        print(a.label, kind, name, "PASS" if ok else "FAIL", r["finish"], r["out_tokens"], r["reasoning_tokens"], r["wall_s"], flush=True)
    tot = lambda k: sum(r[k] or 0 for r in res)
    summary = {"label": a.label, "effort": a.effort, "seed": a.seed, "max_tokens": a.max, "n": len(res),
               "pass": sum(r["pass"] for r in res), "truncated": sum(r["finish"] == "length" for r in res),
               "out_tokens": tot("out_tokens"), "reasoning_tokens": tot("reasoning_tokens"), "wall_s": round(tot("wall_s"), 1)}
    json.dump({"summary": summary, "results": res}, open(os.path.join(a.out, f"effort-{a.label}.json"), "w"), indent=1)
    print(json.dumps(summary))


if __name__ == "__main__":
    main()
