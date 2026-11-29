#!/usr/bin/env python3
"""Time NVIDIA's L24SQ decoder without the generator: encode a reference PNG to codes, then decode it REPS times.
   python -I tools/decoder_bench.py --image ref.png --device cpu|cuda [--dtype bf16|fp32] [--drop-encoder] --label L
Records load time, encode time, decode median, peak VRAM (torch) and PSNR of the reconstruction to runs/ledger.jsonl,
saves the reconstruction next to --out."""
import argparse, json, os, statistics, sys, time
from pathlib import Path

NV = Path(os.environ.get("NLI_NV_DIR", "/mnt/models/llm/nemotron-labs-image/nvidia/hf"))
R = Path(__file__).resolve().parent.parent

p = argparse.ArgumentParser()
p.add_argument("--image", required=True)
p.add_argument("--device", default="cpu")
p.add_argument("--dtype", default="bf16")
p.add_argument("--reps", type=int, default=3)
p.add_argument("--threads", type=int, default=0)
p.add_argument("--drop-encoder", action="store_true", help="encode on CPU first, then keep only the decoder half on the device")
p.add_argument("--out")
p.add_argument("--label", default="adhoc")
a = p.parse_args()

import numpy as np
import torch
from PIL import Image
from transformers import AutoModel

if a.threads:
    torch.set_num_threads(a.threads)
dt = {"bf16": torch.bfloat16, "fp32": torch.float32, "fp16": torch.float16}[a.dtype]
sync = (lambda: torch.cuda.synchronize()) if a.device.startswith("cuda") else (lambda: None)
t0 = time.perf_counter()
m = AutoModel.from_pretrained(str(NV / "Nemotron-Labs-Image-Tokenizer"), trust_remote_code=True,
                              local_files_only=True, dtype=dt).eval()
img = Image.open(a.image).convert("RGB")
x = torch.from_numpy(np.asarray(img).copy()).permute(2, 0, 1).float() / 255.0
x = m.preprocess_image(x).unsqueeze(0)
row = {"label": a.label, "case": "decoder-bench", "device": a.device, "dtype": a.dtype, "image": a.image,
       "size": list(img.size), "threads": torch.get_num_threads()}
if a.drop_encoder:
    te = time.perf_counter()
    with torch.inference_mode():
        enc = m.encode(x.to(dt))
    row["encode_s_cpu"] = round(time.perf_counter() - te, 3)
    m.encoder = None
    m = m.to(a.device)
else:
    m = m.to(a.device)
    sync()
    row["load_s"] = round(time.perf_counter() - t0, 2)
    te = time.perf_counter()
    with torch.inference_mode():
        enc = m.encode(x.to(a.device, dt))
    sync()
    row["encode_s"] = round(time.perf_counter() - te, 3)
sync()
row.setdefault("load_s", round(time.perf_counter() - t0, 2))
if a.device.startswith("cuda"):
    row["weights_mib"] = round(torch.cuda.memory_allocated() / 2**20)
    torch.cuda.reset_peak_memory_stats()
idx = enc["indices"].to(a.device)
grid = enc["grid_size"]
times = []
for _ in range(a.reps):
    sync(); t = time.perf_counter()
    with torch.inference_mode():
        out = m.pack_decode(indices_list=[idx[0]], grid_sizes=[grid])[0]
    sync(); times.append(time.perf_counter() - t)
row["decode_s"] = [round(v, 3) for v in times]
row["decode_s_median"] = round(statistics.median(times), 3)
if a.device.startswith("cuda"):
    row["torch_peak_mib"] = round(torch.cuda.max_memory_allocated() / 2**20)
    row["torch_reserved_mib"] = round(torch.cuda.max_memory_reserved() / 2**20)
rec = ((out.float().clamp(-1, 1) + 1) / 2).cpu()
ref = x[0, :, : rec.shape[1], : rec.shape[2]].float().clamp(-1, 1)
ref = (ref + 1) / 2
mse = float(((rec - ref) ** 2).mean())
row["psnr_db"] = round(10 * np.log10(1.0 / mse), 2) if mse > 0 else 99.0
if a.out:
    Image.fromarray((rec * 255).round().to(torch.uint8).permute(1, 2, 0).numpy()).save(a.out)
    row["out"] = a.out
with (R / "runs" / "ledger.jsonl").open("a") as f:
    f.write(json.dumps({"t": int(time.time()), **row}) + "\n")
print(json.dumps(row))
