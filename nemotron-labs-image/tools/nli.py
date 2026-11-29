#!/usr/bin/env python3
"""Nemotron-Labs-Image client: prompt -> token ids -> llama-server visual tokens -> NVIDIA L24SQ decoder -> PNG.

Run with `python -I` (the downloaded NVIDIA code is loaded from its own folder through transformers' remote-code
loader; this script is kept outside the download dir). Subcommands:

  tokenize  --sizes 1024x1024,512x512 [--prompts prompts/set.json] --out runs/prompt-ids.json
            needs the nemotron-image env (transformers); writes chat-templated ids per prompt@size
  gen       --ids runs/prompt-ids.json --key fox@1024x1024 --seed 42 --out runs/images/x [--port 8107]
            HTTP only (any python3): /completion with the card's sampling, saves <out>.tokens.json, validates the grid,
            appends a ledger row
  decode    --tokens a.tokens.json [b.tokens.json ...] [--device cuda|cpu] [--dtype bf16|fp32]
            needs the env (torch); one decoder load, then each image; PNG next to its tokens file

Sampling is the card's (NVIDIA README "Recommended generation settings", also AtomicChat generate.py):
temperature 0.9, top_p 1.0, top_k off, min_p 0, no penalties, n_predict 4352. Do not change without saying so.
"""
import argparse
import json
import os
import sys
import time
import urllib.request
from pathlib import Path

NV = Path(os.environ.get("NLI_NV_DIR", "/mnt/models/llm/nemotron-labs-image/nvidia/hf"))
R = Path(__file__).resolve().parent.parent
SYSTEM_PROMPT = (
    "Generate an image matching the requested resolution by detailing the color, quantity, text, shape, size, "
    "texture, spatial relationships of the objects and background."
)
# from unitron_extension_manifest.json (checked at runtime in `decode`)
IMG_START, IMG_END, VIS_ROW = 131072, 131073, 131074
VIS_LO, VIS_HI = 131075, 327635
SAMPLING = {"temperature": 0.9, "top_p": 1.0, "top_k": 0, "min_p": 0.0, "typical_p": 1.0,
            "repeat_penalty": 1.0, "frequency_penalty": 0.0, "presence_penalty": 0.0}


def ledger(row):
    path = Path(os.environ.get("NLI_LEDGER", R / "runs" / "ledger.jsonl"))
    row = {"t": int(time.time()), **row}
    with path.open("a") as f:
        f.write(json.dumps(row) + "\n")


def load_tokenizer():
    from transformers import AutoTokenizer
    return AutoTokenizer.from_pretrained(str(NV), trust_remote_code=True, local_files_only=True)


def cmd_tokenize(a):
    tok = load_tokenizer()
    prompts = json.loads(Path(a.prompts).read_text())
    out = json.loads(Path(a.out).read_text()) if Path(a.out).exists() else {}
    for size in a.sizes.split(","):
        w, h = map(int, size.lower().split("x"))
        for key, text in prompts.items():
            if key.startswith("_"):
                continue
            msgs = [{"role": "system", "content": SYSTEM_PROMPT},
                    {"role": "user", "content": f"Generate a {w}x{h} image.\n\n{text}"}]
            ids = tok.apply_chat_template(msgs, tokenize=True, add_generation_prompt=True,
                                          enable_thinking=False, return_tensors=None)
            if hasattr(ids, "keys"):
                ids = ids["input_ids"]
            out[f"{key}@{w}x{h}"] = {"prompt": text, "width": w, "height": h, "ids": [int(x) for x in ids]}
    Path(a.out).write_text(json.dumps(out, indent=1))
    print(f"wrote {len(out)} prompt id lists to {a.out}")


def check_grid(ids, w, h):
    """Return (codes, header_ids, problems)."""
    problems = []
    try:
        s = ids.index(IMG_START)
        e = ids.index(IMG_END, s + 1)
    except ValueError:
        return [], [], ["incomplete image block"]
    header, rows = [], []
    for t in ids[s + 1:e]:
        if t == VIS_ROW:
            rows.append([])
        elif rows:
            if not VIS_LO <= t < VIS_HI:
                problems.append(f"non-visual token {t} inside grid")
                continue
            rows[-1].append(t - VIS_LO)
        else:
            if VIS_LO <= t < VIS_HI:
                problems.append("visual token before first row marker")
            header.append(t)
    gh, gw = h // 16, w // 16
    if len(rows) != gh:
        problems.append(f"{len(rows)} rows, expected {gh}")
    bad = [len(r) for r in rows if len(r) != gw]
    if bad:
        problems.append(f"{len(bad)} rows with wrong length (first {bad[0]}), expected {gw}")
    codes = [c for r in rows for c in r]
    return codes, header, problems


def post(port, body, timeout):
    req = urllib.request.Request(f"http://127.0.0.1:{port}/completion", data=json.dumps(body).encode(),
                                 headers={"Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.load(r)


def gen_one(a, entry, key, seed, out):
    n_predict = a.n_predict or 4352
    body = {"prompt": entry["ids"], "n_predict": n_predict, "seed": seed, "stream": False,
            "return_tokens": True, "cache_prompt": False, **SAMPLING}
    if a.extra:
        body.update(json.loads(a.extra))
    t0 = time.perf_counter()
    res = post(a.port, body, a.timeout)
    wall = time.perf_counter() - t0
    ids = res.get("tokens") or []
    codes, header, problems = check_grid(ids, entry["width"], entry["height"])
    if a.n_predict and a.n_predict < 4352:
        problems = [p for p in problems if not p.startswith(("incomplete", "0 rows"))]  # capped speed sample
    tm = res.get("timings", {})
    row = {"label": a.label, "case": "gen", "key": key, "seed": seed, "n_prompt": len(entry["ids"]),
           "n_gen": tm.get("predicted_n"), "decode_tps": tm.get("predicted_per_second"),
           "prefill_tps": tm.get("prompt_per_second"), "ttft_ms": tm.get("prompt_ms"), "wall_s": round(wall, 3),
           "stop": res.get("stop_type"), "valid": not problems, "problems": problems[:3],
           "codes": len(codes), "unique_codes": len(set(codes)), "out": str(out) if out else None,
           "sampling": {k: body[k] for k in SAMPLING}, "n_predict": n_predict}
    if out:
        out.parent.mkdir(parents=True, exist_ok=True)
        Path(str(out) + ".tokens.json").write_text(json.dumps({
            "key": key, "prompt": entry["prompt"], "width": entry["width"], "height": entry["height"],
            "seed": seed, "label": a.label, "sampling": row["sampling"], "timings": tm,
            "wall_s": row["wall_s"], "token_ids": ids}))
    ledger(row)
    print(json.dumps({k: row[k] for k in ("label", "key", "seed", "n_gen", "decode_tps", "ttft_ms", "wall_s",
                                           "valid", "unique_codes")}), flush=True)
    return row


def cmd_gen(a):
    table = json.loads(Path(a.ids).read_text())
    for key in a.key.split(","):
        for seed in [int(s) for s in str(a.seed).split(",")]:
            out = None
            if a.out:
                out = Path(a.out) / f"{key.replace('@', '-')}-s{seed}"
            gen_one(a, table[key], key, seed, out)


def load_decoder(device, dtype):
    import torch
    from transformers import AutoModel
    dt = {"bf16": torch.bfloat16, "fp32": torch.float32, "fp16": torch.float16}[dtype]
    t0 = time.perf_counter()
    dec = AutoModel.from_pretrained(str(NV / "Nemotron-Labs-Image-Tokenizer"), trust_remote_code=True,
                                    local_files_only=True, dtype=dt).eval()
    dec.encoder = None   # only the decoder half is used: 761 MiB peak instead of 1,341 on the GPU (runs/ledger d01)
    dec = dec.to(device)
    if device.startswith("cuda"):
        torch.cuda.synchronize()
    return dec, time.perf_counter() - t0


def decode_file(dec, tok_path, device, label, tokenizer=None):
    import re
    import torch
    from PIL import Image
    d = json.loads(Path(tok_path).read_text())
    codes, header, problems = check_grid(d["token_ids"], d["width"], d["height"])
    if tokenizer is not None and not problems:
        text = tokenizer.decode(header, skip_special_tokens=False)
        m = re.search(r"height=(\d+)\s+width=(\d+)", text)
        if not m or tuple(map(int, m.groups())) != (d["height"], d["width"]):
            problems.append(f"size header {text!r}")
    if problems:
        print("INVALID", tok_path, problems)
        ledger({"label": label, "case": "decode", "tokens": str(tok_path), "valid": False, "problems": problems[:3]})
        return None
    grid = (d["height"] // 16, d["width"] // 16)
    idx = torch.tensor(codes, dtype=torch.long, device=device)
    if device.startswith("cuda"):
        torch.cuda.reset_peak_memory_stats()
        torch.cuda.synchronize()
    t0 = time.perf_counter()
    with torch.inference_mode():
        px = dec.pack_decode(indices_list=[idx], grid_sizes=[grid])[0]
    if device.startswith("cuda"):
        torch.cuda.synchronize()
    el = time.perf_counter() - t0
    finite = bool(torch.isfinite(px).all().item())
    pix = ((px.float().clamp(-1, 1) + 1) / 2 * 255).round().to(torch.uint8).permute(1, 2, 0).cpu().numpy()
    png = Path(str(tok_path).replace(".tokens.json", ".png"))
    Image.fromarray(pix).save(png, format="PNG")
    meta = png.with_suffix(".txt")
    meta.write_text(f"prompt: {d['prompt']}\nsize: {d['width']}x{d['height']}\nseed: {d['seed']}\n"
                    f"run: {d.get('label')}\nsampling: {json.dumps(d.get('sampling'))}\n")
    row = {"label": label, "case": "decode", "tokens": str(tok_path), "png": str(png), "device": device,
           "decode_s": round(el, 4), "finite": finite, "valid": finite}
    if device.startswith("cuda"):
        row["torch_peak_mib"] = round(torch.cuda.max_memory_allocated() / 2**20)
        row["torch_reserved_mib"] = round(torch.cuda.max_memory_reserved() / 2**20)
    ledger(row)
    print(json.dumps(row), flush=True)
    return row


def cmd_decode(a):
    dec, load_s = load_decoder(a.device, a.dtype)
    tok = load_tokenizer()
    import torch
    first = {"label": a.label, "case": "decoder-load", "device": a.device, "dtype": a.dtype, "load_s": round(load_s, 2)}
    if a.device.startswith("cuda"):
        first["weights_mib"] = round(torch.cuda.memory_allocated() / 2**20)
    ledger(first)
    print(json.dumps(first), flush=True)
    for p in a.tokens:
        decode_file(dec, p, a.device, a.label, tok)


def main():
    p = argparse.ArgumentParser()
    sp = p.add_subparsers(dest="cmd", required=True)
    t = sp.add_parser("tokenize")
    t.add_argument("--prompts", default=str(R / "prompts" / "set.json"))
    t.add_argument("--sizes", required=True)
    t.add_argument("--out", required=True)
    g = sp.add_parser("gen")
    g.add_argument("--ids", default=str(R / "runs" / "prompt-ids.json"))
    g.add_argument("--key", required=True)
    g.add_argument("--seed", default="42")
    g.add_argument("--out")
    g.add_argument("--n-predict", type=int, default=0, help="cap for speed samples (0 = 4352, a full image)")
    g.add_argument("--extra", help="JSON merged into the request body (labelled lever)")
    g.add_argument("--port", type=int, default=int(os.environ.get("PORT", 8107)))
    g.add_argument("--timeout", type=int, default=1800)
    g.add_argument("--label", default=os.environ.get("LABEL", "adhoc"))
    d = sp.add_parser("decode")
    d.add_argument("--tokens", nargs="+", required=True)
    d.add_argument("--device", default="cuda")
    d.add_argument("--dtype", default="bf16")
    d.add_argument("--label", default=os.environ.get("LABEL", "adhoc"))
    a = p.parse_args()
    {"tokenize": cmd_tokenize, "gen": cmd_gen, "decode": cmd_decode}[a.cmd](a)


if __name__ == "__main__":
    main()
