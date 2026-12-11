"""Compare two GGUFs tensor by tensor: names, shapes and types must match.  python3 -I tools/check_types.py --gguf-py DIR A.gguf B.gguf"""
import argparse, sys
ap = argparse.ArgumentParser(); ap.add_argument("a"); ap.add_argument("b"); ap.add_argument("--gguf-py", required=True)
x = ap.parse_args(); sys.path.insert(0, x.gguf_py)
from gguf import GGUFReader
A = {t.name: (tuple(int(s) for s in t.shape), t.tensor_type.name, int(t.n_bytes)) for t in GGUFReader(x.a).tensors}
B = {t.name: (tuple(int(s) for s in t.shape), t.tensor_type.name, int(t.n_bytes)) for t in GGUFReader(x.b).tensors}
bad = [(n, A.get(n), B.get(n)) for n in sorted(set(A) | set(B)) if A.get(n) != B.get(n)]
for row in bad[:20]: print("DIFF", *row)
print(f"{len(A)} / {len(B)} tensors, {len(bad)} differ in shape, type or size")
sys.exit(1 if bad else 0)
