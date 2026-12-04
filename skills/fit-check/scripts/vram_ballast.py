#!/usr/bin/env python3
"""vram_ballast.py: hold N MiB of VRAM so a server can be tested as if the card were smaller or busier.

    python3 vram_ballast.py 1500        # hold about 1500 MiB until Ctrl-C or SIGTERM
    python3 vram_ballast.py 1500 --gpu 1

Uses the NVIDIA driver library directly (libcuda), so it needs no Python packages. The CUDA context itself
takes roughly 100-300 MiB on top of N; read the real total from nvidia-smi after it prints "holding".
"""
import ctypes, os, signal, sys

def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) != 1:
        sys.exit(__doc__)
    mib = int(args[0])
    gpu = int(sys.argv[sys.argv.index("--gpu") + 1]) if "--gpu" in sys.argv else 0
    cuda = ctypes.CDLL("libcuda.so.1")
    def ck(rc, what):
        if rc != 0:
            sys.exit(f"{what} failed (CUDA error {rc}); 2 means out of memory")
    ck(cuda.cuInit(0), "cuInit")
    dev = ctypes.c_int(); ck(cuda.cuDeviceGet(ctypes.byref(dev), gpu), "cuDeviceGet")
    ctx = ctypes.c_void_p(); ck(cuda.cuCtxCreate_v2(ctypes.byref(ctx), 0, dev), "cuCtxCreate")
    held = []
    for _ in range(mib // 256):                       # 256 MiB blocks, so a nearly full card still gets most of it
        p = ctypes.c_uint64(); ck(cuda.cuMemAlloc_v2(ctypes.byref(p), ctypes.c_size_t(256 << 20)), "cuMemAlloc"); held.append(p)
    if mib % 256:
        p = ctypes.c_uint64(); ck(cuda.cuMemAlloc_v2(ctypes.byref(p), ctypes.c_size_t((mib % 256) << 20)), "cuMemAlloc"); held.append(p)
    print(f"holding {mib} MiB on GPU {gpu}, pid {os.getpid()}", flush=True)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    try:
        signal.pause()
    except KeyboardInterrupt:
        pass

if __name__ == "__main__":
    main()
