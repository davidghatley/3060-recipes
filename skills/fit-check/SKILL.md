---
name: fit-check
description: Find out whether a local-model recipe fits a machine other than the one it was measured on, diagnose "out of memory", "RAM is full" and "it just crashes" reports, and add tested fallbacks to a recipe. Covers reading a machine's real VRAM and RAM budget, telling a VRAM failure at load from one on the first long prompt from a system-RAM kill, simulating a smaller machine (a RAM cap that counts page cache, a VRAM ballast), and writing the "what you need" and "if it does not fit" parts of a recipe. Use when someone reports OOM or a crash on a recipe, asks "will this run on 32 GB / 8 GB / my card", before publishing a recipe or a post that names a GPU size, and when a recipe's own default stops loading because something else is on the card.
---

# Fit check: will this recipe run on another machine?

A recipe is measured on one machine. "Runs on a 12 GB card" is read by people with 16 GB or 32 GB of system RAM,
a browser on the same card, or an older engine build. Most "it does not work" replies are one of four things, and
each has a different fix. This skill finds which one, tests the fix on your own machine, and writes it into the recipe.

## 1. State the whole requirement, not only the GPU

Every recipe and every post that names a GPU size also gives, from measurement:

| Need | How to measure it |
|---|---|
| VRAM the server itself takes, at load and at peak | per-process figure from `nvidia-smi --query-compute-apps`, read after load and again after the longest prompt |
| What else was on the card | card total minus the server (desktop, browser, other tools) |
| System RAM peak | the server's cgroup `memory.peak` (page cache included) and its `VmHWM` |
| Free disk | size of every file the launch line reads |
| Engine build | the commit, and the first release that contains the model's support |

Say "12 GB card and N GB of system RAM". A model with its experts in RAM needs the whole file in RAM or page
cache; that number is usually bigger than the VRAM one and it is the one people miss.

`scripts/budget.sh --vram MiB --ram MiB` prints a machine's current budget and whether those two numbers fit.

## 2. Classify the failure

Ask for the launch command, the server log and the exit code. Then `scripts/classify_log.py server.log --exit CODE`.

| Class | What you see | First things to try |
|---|---|---|
| VRAM at load | `cudaMalloc failed: out of memory` before the server listens | free the card, lower `-ub`, lower the on-card cache, quantize or shorten the KV cache, drop the drafter or projector |
| VRAM on a request | the same error after it listened, often on the first long prompt | leave spare room after load, lower `-ub`, shrink the on-card cache by the failed amount |
| System RAM | no error line, process killed (exit 137), or the machine freezes | keep weights memory-mapped, prompt cache off, smaller quant, close other programs |
| Old build | `unknown model architecture`, unknown flag | build the commit the recipe names |

The failed allocation's size in the log is an upper bound on how much was missing. The line just before it
usually names what was being allocated (weights, KV cache, compute buffers, drafter, projector).

A flag that frees VRAM does nothing for a RAM problem, and the reverse. Classify before advising.

## 3. Reproduce it on your own machine

Do not guess at a fallback. Make your machine look like theirs and run the recipe's own speed and needle tests.

**Less system RAM.** `scripts/ram_cap.sh 24G <launch command>` runs the server in a cgroup whose limit counts
page cache, with swap off. Set the cap to the target machine's RAM minus what its OS and desktop use. Under the
cap, memory-mapped weights are evicted and re-read, so the result is often "works, but slower" rather than a
crash: measure decode and prefill, and read the server's `memory.peak`.

Pass `--evict FILE` for every weight file. A file that is already in the page cache stays charged to whoever read
it first, so the cap never sees it and the run passes at full speed for the wrong reason. Check afterwards that
`memory.peak` reached the cap; if it is far below, the test did not test anything. (This happened here: a "14 GB"
run read 62 tok/s with a 3 GB peak; with eviction the same cap gave 21 tok/s and 67 tok/s prefill.) A real machine with swap or a slower
drive will be slower than the simulation; say that it is a simulation.

**Less VRAM.** `python3 scripts/vram_ballast.py 1500 &` holds 1500 MiB on the card (driver library only, no
packages). Use it to stand in for a desktop that takes more of the card, or for a smaller card. Stop it by PID.

Rules:
- One change per run, with the default profile as the control on both sides.
- A config that loads is not a config that works: send the longest prompt the recipe claims before calling it a fit.
- Go through the machine's GPU queue if it has one, and never stop a process you did not start.

## 4. Write the fallback ladder into the recipe

Add a short "What you need" block near the top of the README and an "If it does not fit" table lower down.
Each row is a tested rung: the condition, the switch, and what it costs.

```
| RAM left for the server | What happens (measured under a cap) |
|---|---|
| 26 GB | full speed: 63.1 tok/s decode, 433 prefill |
| 22 GB | 46.5 tok/s decode, 304 prefill |
| 18 GB | 19.2 tok/s decode, 224 prefill |
| 14 GB | 20.9 tok/s decode, 67 prefill |
```

That table is from the Qwen4-35B-A3B recipe (35B MoE, experts memory-mapped in RAM, 12 GB card). For VRAM rungs
give the switch and its cost, for example "under 10 GB of the card free: 48k window at ubatch 128, prefill 130
instead of 568 tok/s".

- Put each rung behind a named switch in the launcher, so a reply can be one line.
- A launcher can check the budget before starting and say which rung fits, instead of dying in the engine with
  an allocation error. Print the shortfall in MiB.
- Rungs you could not test are listed as untested suggestions, separately.
- Keep the order of the ladder: things that cost nothing first (free the card, prompt cache off), then speed
  (batch size, drafter), then capability (window, projector), then quality (smaller quant).

## 5. Reply to the report

Lead with what was wrong on your side if the requirement was not stated. Give the measured requirement, the one
rung that fits their machine, and what it costs. If no rung fits, say so plainly; it saves them an evening.

## Common mistakes

- Quoting the card's total used VRAM (desktop included) as the recipe's need, or the reverse.
- Testing only at load. Prompt processing allocates more.
- Calling `MemAvailable` "free RAM": it includes page cache that other programs are using.
- Recommending `--mlock` or `--no-mmap` on a machine that is short of RAM: both turn slow into killed.
- Publishing a default that only loads on an idle card.
