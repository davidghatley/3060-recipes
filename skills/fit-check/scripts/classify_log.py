#!/usr/bin/env python3
"""classify_log.py: say what kind of "it does not fit" a llama.cpp server log shows, and what to try first.

    python3 classify_log.py server.log [--exit CODE]

Classes:
  vram-load      the card ran out while loading (weights, KV cache, compute buffers, drafter, projector)
  vram-request   it loaded, then ran out on a request (usually the first long prompt)
  ram-kill       no error in the log and the process was killed (exit 137 / SIGKILL): system RAM ran out
  ram-alloc      a CPU-side allocation or mmap failed
  old-build      the engine does not know the architecture or a flag
  no-fault       none of the above found
"""
import re, sys

LISTEN = re.compile(r"listening on|server is listening|all slots are idle")
VRAM = re.compile(r"cudaMalloc failed|CUDA error: out of memory|failed to allocate CUDA\d+ buffer|"
                  r"failed to allocate (?:compute|Vulkan|Metal)|ErrorOutOfDeviceMemory|unable to allocate CUDA\d+ buffer", re.I)
SIZE = re.compile(r"allocating ([\d.]+) MiB on device|buffer of size (\d+)")
RAM = re.compile(r"failed to allocate CPU buffer|unable to allocate CPU buffer|std::bad_alloc|mmap failed|Cannot allocate memory|"
                 r"failed to mlock|posix_memalign", re.I)
OLD = re.compile(r"unknown model architecture|unknown architecture|invalid argument: --|error: unknown argument|"
                 r"key not found in model|unknown (?:pre-)?tokenizer", re.I)
WHAT = [("drafter", re.compile(r"draft|spec", re.I)), ("image projector", re.compile(r"mmproj|clip|mtmd", re.I)),
        ("compute buffers", re.compile(r"graph_reserve|compute buffer|sched_reserve", re.I)),
        ("KV cache", re.compile(r"kv_cache|kv cache|llama_kv", re.I)), ("weights", re.compile(r"load_tensors|model_load|load_all_data", re.I))]

ADVICE = {
 "vram-load": ["see what else holds the card (nvidia-smi); a desktop and a browser can take 1-2 GB",
               "lower the batch (-ub) - compute buffers scale with it",
               "lower the on-card cache or the number of layers/experts on the card",
               "quantize the KV cache (-ctk/-ctv q8_0) or shorten the window (-c)",
               "drop the drafter or the image projector, or shrink the drafter's batch"],
 "vram-request": ["a config that loads can still run out on the first long prompt: leave ~150 MiB spare after load",
                  "lower -ub (prompt processing allocates per batch)", "lower the on-card cache by the amount it was short",
                  "drop the drafter for long prompts"],
 "ram-kill": ["compare the recipe's measured RAM peak with this machine's available RAM",
              "keep weights memory-mapped (no --mlock, no --no-mmap) so the OS can drop pages instead of killing",
              "turn the server's prompt cache off (--cache-ram 0)", "use a smaller quant; close the browser",
              "put more of the model on the card if VRAM has room"],
 "ram-alloc": ["same as ram-kill; also check `ulimit -v` and any container or cgroup memory limit"],
 "old-build": ["build the engine at the commit the recipe names; a release from before the model's support landed cannot load it"],
 "no-fault": ["no out-of-memory line found: check the exit code, `dmesg | grep -i oom`, and whether the server was still loading"],
}

def main():
    if len(sys.argv) < 2: sys.exit(__doc__)
    code = int(sys.argv[sys.argv.index("--exit") + 1]) if "--exit" in sys.argv else None
    lines = open(sys.argv[1], errors="replace").read().splitlines()
    listened = None; hit = None; cls = "no-fault"
    for i, l in enumerate(lines):
        if listened is None and LISTEN.search(l): listened = i
        if VRAM.search(l): hit, cls = i, ("vram-request" if listened is not None else "vram-load"); break
        if RAM.search(l): hit, cls = i, "ram-alloc"; break
        if OLD.search(l): hit, cls = i, "old-build"; break
    if cls == "no-fault" and code in (137, -9, 9): cls = "ram-kill"
    print(f"class: {cls}")
    if hit is not None:
        ctx = "\n".join(lines[max(0, hit - 6): hit + 3])
        m = SIZE.search(ctx)
        if m: print("failed allocation: %.0f MiB (the shortfall is at most this)" % (float(m.group(1)) if m.group(1) else int(m.group(2)) / 1048576))
        for name, rx in WHAT:
            if rx.search(ctx): print(f"while allocating: {name}"); break
        print(f"line {hit + 1}: {lines[hit].strip()[:200]}")
    print("try, in this order:")
    for a in ADVICE[cls]: print(f"  - {a}")
    sys.exit(0 if cls == "no-fault" else 1)

if __name__ == "__main__":
    main()
