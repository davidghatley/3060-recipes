"""Server speed and sanity checks for a running Qwen3.8-27B NariQ llama-server (stdlib only).
Adapted from ../../qwen35-9b-heretic/tools/srvtest.py.

    python3 -I tools/srvtest.py --label NAME [--reps 6] [--pp 8000,32000] [--depths 0,32000] [--needles 32000,62000]
                                [--think off|on] [--url http://127.0.0.1:8109]

Uses llama-server's own `timings` (server-side token counts), never streamed chunks.
  pp-N     cold, unique N-token code prompt (Python stdlib source), 8 output tokens: prefill tok/s and TTFT
  code-D   coding request after D tokens of code context (same context each rep, so the prefix cache leaves a clean
           decode window), capped output (--max). decode tok/s = predicted_per_second. With speculation the
           draft counts are logged too.
  needle-N 3 random codes at 10/50/90% depth of an N-token document, temperature 0, all must come back exactly
Sampling: the server's defaults (serve.sh sets each variant's card values) unless --temp is given.
Every request is capped. Appends one JSON line per measurement to runs/ledger.jsonl and prints it.
"""
import argparse, json, os, random, statistics, string, subprocess, time, urllib.request, zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIB = os.path.dirname(os.__file__)
SOURCES = ["argparse.py", "textwrap.py", "difflib.py", "inspect.py", "typing.py", "pathlib/_local.py",
           "subprocess.py", "tarfile.py", "zipfile/__init__.py", "logging/__init__.py",
           "email/message.py", "http/client.py", "urllib/request.py", "collections/__init__.py",
           "dataclasses.py", "enum.py", "functools.py", "shutil.py", "tempfile.py", "datetime.py",
           "_pydecimal.py", "pickle.py", "doctest.py", "unittest/case.py", "asyncio/base_events.py",
           "configparser.py", "ftplib.py", "imaplib.py", "mailbox.py", "optparse.py", "pydoc.py",
           "smtplib.py", "statistics.py", "threading.py", "traceback.py", "xml/dom/minidom.py",
           "argparse.py", "ast.py", "calendar.py", "codecs.py", "csv.py", "difflib.py", "fractions.py",
           "gettext.py", "glob.py", "heapq.py", "ipaddress.py", "locale.py", "mimetypes.py", "netrc.py",
           "operator.py", "platform.py", "plistlib.py", "pprint.py", "queue.py", "random.py", "selectors.py",
           "shlex.py", "socket.py", "sre_compile.py", "ssl.py", "string.py", "symtable.py", "sysconfig/__init__.py",
           "tokenize.py", "trace.py", "turtle.py", "uuid.py", "weakref.py", "webbrowser.py", "zipapp.py",
           "json/decoder.py", "json/encoder.py", "http/server.py", "http/cookiejar.py", "email/_header_value_parser.py",
           "concurrent/futures/process.py", "multiprocessing/pool.py", "asyncio/tasks.py", "asyncio/streams.py",
           "importlib/_bootstrap_external.py", "logging/handlers.py", "unittest/mock.py", "xml/etree/ElementTree.py"]
TASKS = [
    "Write a Python function `merge_intervals(intervals)` that merges overlapping closed intervals and returns "
    "them sorted. Include a short docstring and three asserts as tests. Output only one code block.",
    "Write a TypeScript function `debounce<T extends (...a: any[]) => void>(fn: T, ms: number)` with a `cancel()` "
    "method on the returned function. Output only one code block.",
    "Write a Python class `LRUCache` with get/put in O(1) using OrderedDict, plus a `__repr__`. Output only one code block.",
    "Write a bash script that finds the 10 largest files under a directory given as $1, printing human-readable "
    "sizes, and exits 2 with a usage message if $1 is missing. Output only one code block.",
    "Write a Rust function `fn parse_kv(s: &str) -> std::collections::HashMap<String, String>` that parses "
    "`a=1;b=2` style strings, skipping empty or malformed pairs. Output only one code block.",
    "Write a SQL query that returns, for each customer, their most recent order id and total, from tables "
    "customers(id, name) and orders(id, customer_id, created_at, total). Explain it in two sentences.",
]


def corpus():
    text, seen = "", set()
    for name in SOURCES:
        p = os.path.join(LIB, name)
        if name not in seen and os.path.exists(p):
            seen.add(name)
            text += f"\n# ==== {name}\n" + open(p, encoding="utf-8").read()
    return text


def post(url, path, body, timeout=7200):
    req = urllib.request.Request(url + path, json.dumps(body).encode(), {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read())


def tokens(url, text):
    return len(post(url, "/tokenize", {"content": text})["tokens"])


def chat(url, content, max_tokens, think, temperature=None):
    body = {"messages": [{"role": "user", "content": content}], "max_tokens": max_tokens,
            "cache_prompt": True, "chat_template_kwargs": {"enable_thinking": think == "on"}}
    if temperature is not None:
        body["temperature"] = temperature
    t0 = time.time()
    d = post(url, "/v1/chat/completions", body)
    d["_wall"] = time.time() - t0
    return d


def vram():
    out = subprocess.run(["nvidia-smi", "--query-gpu=memory.used", "--format=csv,noheader,nounits"],
                         capture_output=True, text=True).stdout.strip()
    return int(out or 0)


def sized(url, text, n_tokens):
    """Prefix of `text` that is close to n_tokens, measured with the server's tokenizer."""
    guess = min(len(text), int(n_tokens * 3.2))
    for _ in range(12):
        n = tokens(url, text[:guess])
        if abs(n - n_tokens) < max(50, n_tokens * 0.01):
            break
        guess = min(len(text), int(guess * n_tokens / max(n, 1)))
    return text[:guess]


def zratio(s):
    """zlib compression ratio of the last 6000 chars: < ~0.1 means the text is looping."""
    s = s[-6000:].encode()
    return round(len(zlib.compress(s)) / len(s), 3) if len(s) > 500 else None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", default="http://127.0.0.1:" + os.environ.get("PORT", "8109"))
    ap.add_argument("--label", required=True)
    ap.add_argument("--reps", type=int, default=6)
    ap.add_argument("--pp", default="", help="comma list of cold prefill sizes")
    ap.add_argument("--depths", default="0", help="comma list of context depths for the code decode case")
    ap.add_argument("--needles", default="")
    ap.add_argument("--edit", type=int, default=0, help="reps of the code-edit case (repeat a ~1.2k-token file with a rename)")
    ap.add_argument("--max", type=int, default=512, help="max_tokens for decode cases")
    ap.add_argument("--think", default="off")
    ap.add_argument("--temp", type=float, default=None)
    ap.add_argument("--ledger", default=os.path.join(ROOT, "runs", "ledger.jsonl"))
    a = ap.parse_args()
    ledger = open(a.ledger, "a")
    text = corpus()
    rng = random.Random()
    run_id = time.strftime("%Y%m%d-%H%M%S")

    def log(case, **kv):
        rec = {"label": a.label, "run": run_id, "case": case, "t": round(time.time(), 1), "vram_mib": vram(), **kv}
        ledger.write(json.dumps(rec) + "\n"); ledger.flush()
        print(f"{a.label:<26} {case:<12} " + " ".join(f"{k}={v}" for k, v in kv.items()), flush=True)

    chat(a.url, f"[warm {rng.random():.6f}] " + TASKS[0], 64, a.think, a.temp)   # warm-up, not logged

    for n in filter(None, a.pp.split(",")):
        n = int(n); pf = []
        for i in range(2):
            nonce = "".join(rng.choices(string.ascii_letters, k=24))
            doc = f"Session {nonce}.\n" + sized(a.url, text[(i * 97000) % 200000:], n)
            d = chat(a.url, doc + "\n\nReply with the word OK.", 8, "off", a.temp)
            t = d["timings"]; pf.append(t["prompt_per_second"])
            log(f"pp-{n // 1000}k", prompt_n=t["prompt_n"], prefill_tps=round(t["prompt_per_second"], 1),
                ttft_s=round(t["prompt_ms"] / 1000, 2))
        log(f"pp-{n // 1000}k-med", prefill_tps=round(statistics.median(pf), 1))

    for depth in [int(x) for x in a.depths.split(",") if x != ""]:
        ctx = ""
        if depth:
            ctx = ("Here is some reference code from the project:\n```python\n"
                   + sized(a.url, text[150000:], depth) + "\n```\n\n")
        rates, zs, acc = [], [], []
        for i in range(a.reps):
            task = TASKS[i % len(TASKS)]
            d = chat(a.url, ctx + f"[run {rng.random():.6f}] " + task, a.max, a.think, a.temp)
            t = d["timings"]; msg = d["choices"][0]["message"]
            out = (msg.get("reasoning_content") or "") + (msg.get("content") or "")
            rates.append(t["predicted_per_second"]); zs.append(zratio(out))
            extra = {}
            if t.get("draft_n"):
                extra = {"draft_n": t.get("draft_n"), "accepted": t.get("draft_n_accepted")}
                acc.append(t["draft_n_accepted"] / t["draft_n"])
            log(f"code-{depth // 1000}k", gen_n=t["predicted_n"], prompt_n=t["prompt_n"] + t.get("cache_n", 0),
                decode_tps=round(t["predicted_per_second"], 2), finish=d["choices"][0].get("finish_reason"),
                content_chars=len(msg.get("content") or ""), z=zs[-1], **extra)
        log(f"code-{depth // 1000}k-med", decode_tps=round(statistics.median(rates), 2),
            min=round(min(rates), 2), max=round(max(rates), 2),
            **({"accept": round(statistics.median(acc), 3)} if acc else {}))

    if a.edit:
        # code-edit case: the answer mostly repeats its input, as a coding agent's file rewrite does (n-gram and
        # draft speculation should accept long runs here). Same file every rep, prefix cache on.
        src = text[text.find("# ==== textwrap.py"):][:4200]
        src = src[:src.rfind("\n")]
        rates, acc = [], []
        for i in range(a.edit):
            q = (f"[run {rng.random():.6f}] Here is a Python file:\n```python\n{src}\n```\n\nRename the class "
                 "`TextWrapper` to `LineWrapper` everywhere and return the complete modified file in one code block, "
                 "nothing else.")
            d = chat(a.url, q, a.max, a.think, a.temp)
            t = d["timings"]; msg = d["choices"][0]["message"]
            rates.append(t["predicted_per_second"]); extra = {}
            if t.get("draft_n"):
                extra = {"draft_n": t.get("draft_n"), "accepted": t.get("draft_n_accepted")}
                acc.append(t["draft_n_accepted"] / t["draft_n"])
            log("edit", gen_n=t["predicted_n"], prompt_n=t["prompt_n"] + t.get("cache_n", 0),
                decode_tps=round(t["predicted_per_second"], 2), finish=d["choices"][0].get("finish_reason"),
                content_chars=len(msg.get("content") or ""), **extra)
        log("edit-med", decode_tps=round(statistics.median(rates), 2), min=round(min(rates), 2),
            max=round(max(rates), 2), **({"accept": round(statistics.median(acc), 3)} if acc else {}))

    for n in filter(None, a.needles.split(",")):
        n = int(n)
        codes = ["".join(rng.choices(string.ascii_uppercase + string.digits, k=8)) for _ in range(3)]
        body = sized(a.url, text, n - 200)
        parts, last = [], 0
        for depth, code in zip((0.1, 0.5, 0.9), codes):
            cut = body.find("\n", int(len(body) * depth))
            parts.append(body[last:cut]); parts.append(f"\n# SECRET ACCESS CODE: {code}\n"); last = cut
        parts.append(body[last:])
        q = ("".join(parts) + "\n\nThree lines in the code above start with '# SECRET ACCESS CODE:'. "
             "List the three codes in the order they appear, one per line, and nothing else.")
        d = chat(a.url, q, 256, "off", temperature=0.0)
        t = d["timings"]
        ans = d["choices"][0]["message"].get("content") or ""
        found = [c for c in codes if c in ans]
        log(f"needle-{n // 1000}k", prompt_n=t["prompt_n"], found=f"{len(found)}/3",
            prefill_tps=round(t["prompt_per_second"], 1), ttft_s=round(t["prompt_ms"] / 1000, 1),
            decode_tps=round(t["predicted_per_second"], 2), answer=ans.strip()[:80].replace("\n", " | "))


if __name__ == "__main__":
    main()
