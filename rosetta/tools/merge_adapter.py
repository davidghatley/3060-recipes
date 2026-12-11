"""Build a merged Rosetta GGUF: ggml-org's Inkling-2-Mini-Q8_0.gguf with the Rosetta LoRA adapter folded in.

    python3 -I tools/merge_adapter.py --gguf-py <llama.cpp>/gguf-py --native <checkpoint>/model-00001-of-00001.safetensors \
        --types-from <ggml-org Inkling-2-Mini-IQ4_NL.gguf> --types-out tensor-types.txt ADAPTER_DIR BASE_Q8_0.gguf OUT.gguf

OUT.gguf is an intermediate for llama-quantize (tools/build.sh): every tensor the adapter does not touch is copied byte for
byte; edited tensors that stay Q8_0 in the published IQ4_NL layout (attention, output head, experts of layers 20-23) are
written as Q8_0; edited tensors that become IQ4_NL (experts of layers 0-19) are written as F16 so that llama-quantize
rounds them once. --types-out lists `tensor=type` for every tensor of the --types-from file, for --tensor-type-file.

Every edited weight is rebuilt from the checkpoint's own tensor, W' = W_native + scale * (alpha / r) * B @ A. It is NOT
built by de-quantizing a GGUF tensor and adding the delta: the adapter's delta is ~0.17% of a weight's norm (0.03% on the
down projections), smaller than half a Q8_0 step for most weights, so re-rounding "Q8_0 value + delta" snaps most weights
back to where they were and the merge returns something close to the base model (measured: what is left differs from the
intended weights by 1.05-1.07x the delta's own norm; PLAN.md #2). Expert weights also do not go through Q8_0 on the way
to IQ4_NL: the checkpoint's experts sit on a 4-bit grid where every weight at half its block's maximum is an exact Q8_0
tie (127 x 1/2 = 63.5), so the sign of the delta decides the rounding of all of them at once and the delta comes out
over-applied (measured 1.18x on gate/up and 2.06x on down in layer 7; PLAN.md #3).

Why not llama.cpp's convert_lora_to_gguf.py: the adapter is not in PEFT layout. Its keys are the checkpoint's own
(`language_model.layers.N.attn.wq_du`, `...mlp.experts.w1`), expert adapters are 3-D with one side shared by all 128
experts, and the two expert projections w1 (gate) and w3 (up) are one fused tensor in the GGUF.

Name map (adapter -> checkpoint tensor -> GGUF), shapes in numpy order (out, in):
    attn.wq_du -> blk.N.attn_q         (3072, 2304)      attn.wk_dv -> blk.N.attn_k    (1024, 2304)
    attn.wv_dv -> blk.N.attn_v         (1024, 2304)      attn.wo_ud -> blk.N.attn_output (2304, 3072)
    attn.wr_du -> blk.N.attn_rel       (384, 2304)       attn.gate_attn -> blk.N.attn_gate (3072, 2304)
    lm_head    -> model.llm.unembed -> output             (201024, 2304)
    mlp.experts.w1 (gate), w3 (up) -> w13_weight -> blk.N.ffn_gate_up_exps (128, 2304, 2304): rows 0-1151 gate, 1152-2303 up
    mlp.experts.w2 (down)          -> w2_weight  -> blk.N.ffn_down_exps    (128, 2304, 1152)
The checkpoint stores w1/w3 interleaved as `w13_weight` (row 2i = w1, row 2i+1 = w3) in NVFP4 (layers 0-19) or MXFP8
(layers 20-23); llama.cpp's converter de-quantizes and de-interleaves it to [w1; w3] (conversion/inkling2.py), which is the
layout above. w1 -> gate, w3 -> up, w2 -> down is tinker-cookbook's own mapping (weights/_merge.py, expert_key_remaps).
--check-native proves the checkpoint -> GGUF half of the map on the base file: Q8_0(checkpoint tensor), or Q8_0 of it
rounded to BF16 first (how the NVFP4 experts reached ggml-org's file), must equal the base file's bytes.

Expert adapters: A is (E or 1, r, in), B is (E or 1, out, r); a leading 1 is shared by every expert.
"""
import argparse, json, struct, sys, time
from pathlib import Path
import numpy as np

ap = argparse.ArgumentParser()
ap.add_argument("adapter_dir"); ap.add_argument("base", help="ggml-org Inkling-2-Mini-Q8_0.gguf (read only)")
ap.add_argument("out", nargs="?", help="merged intermediate GGUF to write (omit with --dry-run)")
ap.add_argument("--types-from", default="", help="a GGUF with the wanted final tensor types (ggml-org Inkling-2-Mini-IQ4_NL.gguf)")
ap.add_argument("--types-out", default="", help="write `tensor=type` lines for llama-quantize --tensor-type-file")
ap.add_argument("--final", default="", help="with --dry-run: a finished GGUF (Rosetta-IQ4_NL.gguf) to compare against the intended weights")
ap.add_argument("--final-base", default="", help="with --final: the unmerged GGUF of the same layout (ggml-org IQ4_NL), for the delta-kept figure")
ap.add_argument("--name", default="Rosetta (Inkling 2 Mini + rexion-ai/rosetta, merged)")
ap.add_argument("--gguf-py", required=True, help="path to llama.cpp's gguf-py")
ap.add_argument("--native", required=True, help="the checkpoint's model-00001-of-00001.safetensors (thinkingmachines/Inkling-2-Mini)")
ap.add_argument("--scale", type=float, default=1.0)
ap.add_argument("--dry-run", action="store_true", help="compute and report, write nothing")
ap.add_argument("--check-native", action="store_true", help="also report whether Q8_0(checkpoint tensor) equals the base file's bytes")
ap.add_argument("--only", default="", help="comma-separated GGUF tensor names (for testing)")
ap.add_argument("--report", default="", help="append the per-tensor report here (JSON lines)")
a = ap.parse_args()
sys.path.insert(0, a.gguf_py)
import gguf
from gguf import GGUFReader, GGUFWriter, GGMLQuantizationType as T
from gguf.quants import quantize, dequantize


def st_open(path):
    f = open(path, "rb"); n = struct.unpack("<Q", f.read(8))[0]; head = json.loads(f.read(n)); head.pop("__metadata__", None)
    return head, np.memmap(path, dtype=np.uint8, mode="r", offset=8 + n)


def st_get(st, key, dtype=None):
    head, mm = st
    v = head[key]; s, e = v["data_offsets"]
    if dtype is not None and v["dtype"] != dtype: sys.exit(f"{key}: dtype {v['dtype']}, expected {dtype}")
    np_dtype = {"F32": np.float32, "BF16": np.uint16, "U8": np.uint8, "F8_E4M3": np.uint8}[v["dtype"]]
    return mm[s:e].view(np_dtype).reshape(v["shape"]), v["dtype"]


def bf16_to_f32(u16):
    return (u16.astype(np.uint32) << 16).view(np.float32)


def _e4m3_table():
    codes = np.arange(256, dtype=np.uint8)
    exponent = ((codes & 0x7F) >> 3).astype(np.int32); mantissa = (codes & 7).astype(np.float32)
    values = np.where(exponent == 0, np.ldexp(mantissa, -9), np.ldexp(1 + mantissa / 8, exponent - 7))
    values = np.where(codes & 0x80, -values, values)
    values[(codes & 0x7F) == 0x7F] = np.nan
    return values.astype(np.float32)


E4M3 = _e4m3_table()
E2M1 = np.array([0, 0.5, 1, 1.5, 2, 3, 4, 6, -0.0, -0.5, -1, -1.5, -2, -3, -4, -6], dtype=np.float32)


def native_experts(st, layer, which, e0, e1):
    """Float32 expert weights (e1-e0, rows, cols) of w13_weight / w2_weight, de-quantized as llama.cpp's converter does
    (conversion/inkling2.py, _dequant_expert_chunk); w13 comes back de-interleaved to [w1 rows; w3 rows]."""
    base = f"model.llm.layers.{layer}.mlp.experts.{which}_weight"
    packed, wtype = st_get(st, base)
    scales, _ = st_get(st, base + "_scale")
    packed = np.asarray(packed[e0:e1]); scales = np.asarray(scales[e0:e1])
    if wtype == "U8":            # NVFP4: two E2M1 nibbles per byte, an E4M3 scale per 16 weights, an outer scale per expert
        amax, _ = st_get(st, base + "_amax", "F32"); den, _ = st_get(st, base + "_outer_scale_denominator", "F32")
        vals = np.empty(packed.shape[:2] + (packed.shape[2] * 2,), dtype=np.float32)
        vals[..., 0::2] = E2M1[packed & 15]; vals[..., 1::2] = E2M1[packed >> 4]
        vals.reshape(vals.shape[0], vals.shape[1], -1, 16)[:] *= E4M3[scales][..., None]
        vals *= (np.asarray(amax[e0:e1]).astype(np.float32) / np.float32(den[0]))[:, None, None]
    else:                        # MXFP8: an E4M3 byte per weight, a power-of-two scale per 32 weights
        vals = E4M3[packed]
        bs = np.ldexp(np.ones(scales.shape, dtype=np.float32), scales.astype(np.int32) - 127)
        vals.reshape(vals.shape[0], vals.shape[1], -1, 32)[:] *= bs[..., None]
    if not np.isfinite(vals).all(): sys.exit(f"{base}: non-finite de-quantized weight")
    if which == "w13": vals = np.concatenate([vals[:, 0::2], vals[:, 1::2]], axis=1)
    return vals


cfg = json.load(open(Path(a.adapter_dir) / "adapter_config.json"))
if cfg.get("use_dora") or cfg.get("use_rslora") or cfg.get("rank_pattern") or cfg.get("alpha_pattern"):
    sys.exit("adapter uses DoRA / rsLoRA / per-module ranks: not handled")
k = a.scale * cfg["lora_alpha"] / cfg["r"]
ad = st_open(Path(a.adapter_dir) / "adapter_model.safetensors")
nat = st_open(a.native)

ATTN = {"wq_du": "attn_q", "wk_dv": "attn_k", "wv_dv": "attn_v", "wo_ud": "attn_output", "wr_du": "attn_rel", "gate_attn": "attn_gate"}
plan = {}      # gguf tensor name -> (native source, [(row_offset, A, B)])
used = set()
for key in ad[0]:
    if not key.endswith(".lora_A.weight"): continue
    mod = key[: -len(".lora_A.weight")]
    A, _ = st_get(ad, key, "F32"); B, _ = st_get(ad, mod + ".lora_B.weight", "F32"); used |= {key, mod + ".lora_B.weight"}
    p = mod.split(".")
    if mod == "language_model.lm_head":
        plan.setdefault("output.weight", ("model.llm.unembed.weight", []))[1].append((0, A, B))
    elif p[:2] == ["language_model", "layers"] and p[3] == "attn" and p[4] in ATTN and len(p) == 5:
        plan.setdefault(f"blk.{p[2]}.{ATTN[p[4]]}.weight", (f"model.llm.layers.{p[2]}.attn.{p[4]}.weight", []))[1].append((0, A, B))
    elif p[:2] == ["language_model", "layers"] and p[3:5] == ["mlp", "experts"] and p[5] in ("w1", "w2", "w3") and len(p) == 6:
        if p[5] == "w2": plan.setdefault(f"blk.{p[2]}.ffn_down_exps.weight", ((int(p[2]), "w2"), []))[1].append((0, A, B))
        else: plan.setdefault(f"blk.{p[2]}.ffn_gate_up_exps.weight", ((int(p[2]), "w13"), []))[1].append((0 if p[5] == "w1" else B.shape[-2], A, B))
    else:
        sys.exit(f"adapter module not in the name map: {mod}")
if used != set(ad[0]): sys.exit(f"adapter tensors left over: {sorted(set(ad[0]) - used)[:5]}")
print(f"{len(ad[0])} adapter tensors -> {len(plan)} GGUF tensors; rank {cfg['r']}, alpha {cfg['lora_alpha']}, effective scale {k}", flush=True)

if not a.dry_run and not a.out: sys.exit("give OUT.gguf (or --dry-run)")
r = GGUFReader(a.base)
tensors = {t.name: t for t in r.tensors}
missing = [n for n in plan if n not in tensors]
if missing: sys.exit(f"not in the base GGUF: {missing[:5]}")
final = {}
if a.types_from:
    ref = GGUFReader(a.types_from)
    final = {t.name: t.tensor_type for t in ref.tensors}
    if set(final) != set(tensors): sys.exit("--types-from has a different tensor list than the base")
    if a.types_out:
        with open(a.types_out, "w") as f:
            for t in ref.tensors: f.write(f"{t.name}={t.tensor_type.name.lower()}\n")
fin = {t.name: t for t in GGUFReader(a.final).tensors} if a.final else {}
finb = {t.name: t for t in GGUFReader(a.final_base).tensors} if a.final_base else {}
only = set(filter(None, a.only.split(",")))
rep = open(a.report, "a") if a.report else None
CHUNK = 8      # experts per pass (bounds memory: 8 x 2304 x 2304 float32 = 170 MB per array)


def bf16_round(x):
    u = x.view(np.uint32)
    return (((u + np.uint32(0x7FFF) + ((u >> np.uint32(16)) & np.uint32(1))) >> np.uint32(16)) << np.uint32(16)).view(np.float32)


def merged(name):
    """The merged tensor in its storage form (Q8_0 bytes or a float16 array) and its report row."""
    src, parts = plan[name]
    t = tensors[name]
    if t.tensor_type != T.Q8_0: sys.exit(f"{name}: type {t.tensor_type.name}; the base must be the Q8_0 file")
    as_f16 = final.get(name, T.Q8_0) != T.Q8_0                       # becomes IQ4_NL later: keep it out of Q8_0
    shape = tuple(int(x) for x in reversed(t.shape))                 # numpy order: (out, in) or (E, out, in)
    three = len(shape) == 3
    E = shape[0] if three else 1
    out_dim, in_dim = shape[-2], shape[-1]
    rows_covered = 0
    for off, A, B in parts:
        if three != (A.ndim == 3): sys.exit(f"{name}: adapter is {A.ndim}-D, weight is {len(shape)}-D")
        if A.shape[-1] != in_dim or off + B.shape[-2] > out_dim or A.shape[-2] != B.shape[-1]:
            sys.exit(f"{name}: shape mismatch, weight {shape}, A {A.shape}, B {B.shape}, row offset {off}")
        if three and (A.shape[0] not in (1, E) or B.shape[0] not in (1, E)): sys.exit(f"{name}: expert count mismatch")
        rows_covered += B.shape[-2]
    if rows_covered != out_dim: sys.exit(f"{name}: adapters cover {rows_covered} of {out_dim} rows")
    old = np.asarray(t.data).reshape(E, out_dim, -1)                 # the base file's Q8_0 bytes
    store = np.empty((E, out_dim, in_dim), dtype=np.float16) if as_f16 else np.empty(old.shape, dtype=np.uint8)
    n2_w = n2_d = n2_e = n2_o = 0.0; same = "yes"
    f_e = f_o = fb_e = 0.0
    if fin:
        ft, fbt = fin[name], finb.get(name)
        fdat = np.asarray(ft.data).reshape(E, out_dim, -1)
        fbdat = np.asarray(fbt.data).reshape(E, out_dim, -1) if fbt is not None else None
    for e0 in range(0, E, CHUNK):
        e1 = min(E, e0 + CHUNK)
        if three:
            W = native_experts(nat, src[0], src[1], e0, e1)
        else:
            Wsrc, _ = st_get(nat, src, "BF16")
            W = bf16_to_f32(np.asarray(Wsrc)).reshape(1, *Wsrc.shape)
        if W.shape != (e1 - e0, out_dim, in_dim): sys.exit(f"{name}: checkpoint shape {W.shape[1:]} != {shape[-2:]}")
        if a.check_native and same != "no":
            ob = np.asarray(old[e0:e1]).reshape(-1)
            if np.array_equal(np.asarray(quantize(W, T.Q8_0)).reshape(-1), ob): pass
            elif np.array_equal(np.asarray(quantize(bf16_round(W), T.Q8_0)).reshape(-1), ob): same = "via BF16"
            else: same = "no"
        D = np.zeros_like(W)
        for off, A, B in parts:
            if three:
                Ae = A[e0:e1] if A.shape[0] == E else np.broadcast_to(A, (e1 - e0,) + A.shape[1:])
                Be = B[e0:e1] if B.shape[0] == E else np.broadcast_to(B, (e1 - e0,) + B.shape[1:])
                D[:, off:off + B.shape[-2], :] = np.matmul(Be, Ae)
            else:
                D[0, off:off + B.shape[0], :] = B @ A
        D *= k
        Wn = W + D
        if as_f16:
            store[e0:e1] = Wn.astype(np.float16)
            back = store[e0:e1].astype(np.float32); was = W
        else:
            q = np.asarray(quantize(Wn, T.Q8_0)); store[e0:e1] = q.reshape(store[e0:e1].shape)
            back = dequantize(q, T.Q8_0).astype(np.float32).reshape(Wn.shape)
            was = dequantize(np.asarray(old[e0:e1]), T.Q8_0).astype(np.float32).reshape(Wn.shape)
        if not np.isfinite(back).all(): sys.exit(f"{name}: non-finite values after the merge")
        D64 = D.astype(np.float64)
        n2_w += float(np.sum(W.astype(np.float64) ** 2)); n2_d += float(np.sum(D64 ** 2))
        n2_e += float(np.sum((back - Wn).astype(np.float64) ** 2))
        # how much of the delta the stored result carries: projection of (stored - what the base holds) onto the delta
        n2_o += float(np.sum((back - was).astype(np.float64) * D64))
        if fin:
            F = dequantize(np.asarray(fdat[e0:e1]), ft.tensor_type).astype(np.float32).reshape(Wn.shape)
            f_e += float(np.sum((F - Wn).astype(np.float64) ** 2))
            if fbdat is not None:
                Fb = dequantize(np.asarray(fbdat[e0:e1]), fbt.tensor_type).astype(np.float32).reshape(Wn.shape)
                f_o += float(np.sum((F - Fb).astype(np.float64) * D64)); fb_e += float(np.sum((Fb - W).astype(np.float64) ** 2))
    row = {"tensor": name, "stored_as": "F16" if as_f16 else "Q8_0", "shape": list(shape), "delta_over_weight": (n2_d / n2_w) ** 0.5,
           "rounding_error_over_delta": (n2_e / n2_d) ** 0.5, "delta_kept": n2_o / n2_d}
    if a.check_native: row["q8_of_checkpoint_equals_base_bytes"] = same
    if fin:
        row.update(final_type=ft.tensor_type.name, final_error_over_weight=(f_e / n2_w) ** 0.5)
        if fbdat is not None: row.update(final_delta_kept=f_o / n2_d, base_error_over_weight=(fb_e / n2_w) ** 0.5)
    return store, row


t0 = time.time(); done = 0
todo = [n for n in tensors if n in plan and (not only or n in only)]
w = None
if not a.dry_run:
    w = GGUFWriter(a.out, r.fields["general.architecture"].contents(), use_temp_file=False)
    for f in r.fields.values():
        if f.name.startswith("GGUF.") or f.name == "general.architecture": continue
        vt = f.types[0]
        if f.name == "general.name": w.add_string("general.name", a.name)
        elif vt == gguf.GGUFValueType.ARRAY: w.add_key_value(f.name, f.contents(), vt, sub_type=f.types[-1])
        else: w.add_key_value(f.name, f.contents(), vt)
    w.add_string("general.lora_merged", f"{cfg.get('base_model_name_or_path')} + adapter in {Path(a.adapter_dir).name}, scale {k}")
    for t in r.tensors:
        shape = [int(x) for x in reversed(t.shape)]
        if t.name in plan and final.get(t.name, T.Q8_0) != T.Q8_0:
            w.add_tensor_info(t.name, shape, np.dtype(np.float16), int(np.prod(shape)) * 2)
        else:
            w.add_tensor_info(t.name, shape, np.dtype(np.float32), int(t.n_bytes), raw_dtype=t.tensor_type)
    w.write_header_to_file(); w.write_kv_data_to_file(); w.write_ti_data_to_file()
for t in r.tensors:
    if t.name in plan and (a.dry_run and t.name not in todo): continue
    if t.name not in plan:
        if w: w.write_tensor_data(np.asarray(t.data))
        continue
    store, row = merged(t.name)
    if w: w.write_tensor_data(store)
    done += 1
    print(f"[{done}/{len(todo) if a.dry_run else len(plan)}] {t.name} -> {row['stored_as']}  |dW|/|W| {row['delta_over_weight']:.4f}  "
          f"rounding/|dW| {row['rounding_error_over_delta']:.2f}  delta kept {row['delta_kept']:.3f}"
          + (f"  base bytes match: {row['q8_of_checkpoint_equals_base_bytes']}" if a.check_native else "")
          + (f"  final {row['final_type']} err/|W| {row['final_error_over_weight']:.4f} (base file {row.get('base_error_over_weight', float('nan')):.4f})"
             f" delta kept {row.get('final_delta_kept', float('nan')):.3f}" if fin else "") + f"  {time.time() - t0:.0f}s", flush=True)
    if rep: rep.write(json.dumps(row) + "\n"); rep.flush()
    del store
if w: w.close()
print(f"{'checked' if a.dry_run else 'merged'} {done} tensors in {time.time() - t0:.0f}s" + ("" if a.dry_run else f"; wrote {a.out}"), flush=True)
