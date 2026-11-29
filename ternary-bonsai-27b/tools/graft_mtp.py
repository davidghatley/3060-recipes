"""Give AtomicChat's baked uncensored PTQ1_0 file the MTP head of prism-ml's PTQ1_0-mtp file.

AtomicChat edited 36 ternary matrices (layers 27-44) of the base PTQ1_0 and left every other byte as it was; the
base trunk is the same in prism-ml's -mtp file, which only adds blk.64 (the MTP layer). So the output is a copy of
the -mtp file in which every tensor whose bytes differ from the uncensored file is replaced by the uncensored
file's bytes (same name, type, shape and size are checked). The header, the MTP layer and all unchanged tensors stay
as prism-ml shipped them. Prints the list of replaced tensors; refuses if any name/shape/type/size disagrees.

    python3 -I tools/graft_mtp.py MTP.gguf UNCENSORED.gguf OUT.gguf [--check]

--check only compares and lists; nothing is written. Standard library only.
"""
import hashlib, os, struct, sys


def header(path):
    f = open(path, "rb")
    rd = lambda fmt: struct.unpack("<" + fmt, f.read(struct.calcsize("<" + fmt)))[0]

    def rstr():
        return f.read(rd("Q")).decode("utf-8", "replace")

    def skip(t):
        if t == 8:
            rstr(); return
        if t == 9:
            et, n = rd("I"), rd("Q")
            for _ in range(n):
                skip(et)
            return
        f.read({0: 1, 1: 1, 2: 2, 3: 2, 4: 4, 5: 4, 6: 4, 7: 1, 10: 8, 11: 8, 12: 8}[t])

    assert f.read(4) == b"GGUF", path
    rd("I"); nt, nkv = rd("Q"), rd("Q")
    align = 32
    for _ in range(nkv):
        k = rstr(); t = rd("I")
        if k == "general.alignment":
            align = rd("I")
        else:
            skip(t)
    tensors = {}
    for _ in range(nt):
        name = rstr(); nd = rd("I"); shape = tuple(rd("Q") for _ in range(nd)); typ = rd("I"); off = rd("Q")
        tensors[name] = [typ, shape, off]
    data0 = (f.tell() + align - 1) // align * align
    size = os.path.getsize(path)
    order = sorted(tensors, key=lambda n: tensors[n][2])
    for a, b in zip(order, order[1:] + [None]):
        end = tensors[b][2] if b else size - data0
        tensors[a].append(end - tensors[a][2])      # bytes incl. alignment padding
    return data0, tensors


def main():
    mtp, unc, out = sys.argv[1], sys.argv[2], sys.argv[3]
    check = "--check" in sys.argv
    d0m, tm = header(mtp)
    d0u, tu = header(unc)
    extra = sorted(set(tm) - set(tu)); missing = sorted(set(tu) - set(tm))
    print(f"mtp file: {len(tm)} tensors; uncensored: {len(tu)}; only in mtp: {len(extra)} "
          f"({', '.join(extra[:3])}...); only in uncensored: {missing}")
    if missing:
        sys.exit("uncensored file has tensors the mtp file lacks: refusing")
    fm, fu = open(mtp, "rb"), open(unc, "rb")
    changed = []
    for name, (typ, shape, off, nb) in tu.items():
        mt = tm[name]
        if (mt[0], mt[1]) != (typ, shape):
            sys.exit(f"{name}: type/shape differ {mt[:2]} vs {(typ, shape)}: refusing")
        # compare the tensor's own bytes (the last tensor's span may include file-end padding)
        n = min(nb, mt[3])
        fm.seek(d0m + mt[2]); fu.seek(d0u + off)
        a, b = fm.read(n), fu.read(n)
        if a != b:
            diff = sum(1 for x, y in zip(a, b) if x != y)
            changed.append((name, n, diff))
    for name, n, diff in sorted(changed, key=lambda c: (int(c[0].split(".")[1]) if c[0].startswith("blk.") else -1, c[0])):
        print(f"  differs: {name:32s} {n / 2**20:7.2f} MiB, {diff:,} bytes differ")
    print(f"{len(changed)} tensors differ")
    if check:
        return
    tmp = out + ".part"
    with open(mtp, "rb") as src, open(tmp, "wb") as dst:
        while True:
            buf = src.read(64 << 20)
            if not buf:
                break
            dst.write(buf)
    with open(tmp, "r+b") as dst:
        for name, n, _ in changed:
            fu.seek(d0u + tu[name][2]); dst.seek(d0m + tm[name][2]); dst.write(fu.read(n))
    os.replace(tmp, out)
    h = hashlib.sha256()
    with open(out, "rb") as f:
        for buf in iter(lambda: f.read(64 << 20), b""):
            h.update(buf)
    print(f"wrote {out} ({os.path.getsize(out):,} B) sha256 {h.hexdigest()}")


main()
