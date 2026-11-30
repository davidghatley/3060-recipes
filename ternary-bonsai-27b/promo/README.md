# Ternary Bonsai 27B promo

A 28 s video (16:9 and 9:16, light and dark), three thread stills in both themes and the launch copy for the
`ternary-bonsai-27b` recipe. Same family as `../../maxwell-v1-flash/promo/` (poster plates, dh card close), built in
Remotion; the scaffolding (`kit.tsx`, `prep.py`, `xcount.py`, `render.sh`) is copied from there and adapted.

## Re-render

```sh
cd ternary-bonsai-27b/promo
./render.sh stills    # data + six stills + lint (seconds)
./render.sh frames    # one frame per plate, each theme and ratio, + lint
./render.sh video     # the four cuts with the music bed (several minutes each, CPU only)
./render.sh           # all of it
python3 -I tools/xcount.py out/post.md   # X-weighted count of each post
```

Rendering is CPU only (Chromium with SwiftShader, `--gl=swangle`, `nice -n 19`, 3 frames at a time, `CONC=` to
change), so it stays out of the way of a GPU job and of another promo render. `node_modules` links to
`../../flint/promo/node_modules` (Remotion 4.0.529). Set `TMPDIR` to a folder on `/mnt/scratch`; `/` is nearly full.

Outputs in `out/` (gitignored):
- `ternary-bonsai-27b-{results,flags}-{light,dark}.png` (1600×900), `ternary-bonsai-27b-poster-{light,dark}.png` (1080×1350)
- `ternary-bonsai-27b-video-{light,dark}-{16x9,9x16}.mp4` (60 fps, with music); silent masters in `out/video/silent/`
- `out/frames/`: review frames; `out/copy-filled.md`: `copy.md` with the numbers in; `out/post.md`: the final thread
  with counts, notes on each number's window and batch, alt text and the handle table

## Where the numbers come from

`../promo-data.json` holds the headline numbers from `../RESULTS.md`, `../README.md` and `../best-config.json`, each
naming its source. `tools/prep.py` reads that source and prints a PROBLEM for any mismatch, and the plates then say
`DRAFT` instead of `MEASURED`:

| Value | Checked against |
|---|---|
| decode / prefill, `[value, label, case]` | the `-med` rows of `../runs/ledger.jsonl` (`code-*-med`, `pp-*-med`; prefill near the window from the needle rows) |
| needles, TTFT at 92k and 248k | `../runs/ledger.jsonl` needle rows (`found`, `ttft_s`) |
| KLD (uncensored, LoRA, Q2_0) | `../runs/kld/summary.txt` (2 significant figures) |
| codeeval | `../runs/codeeval-b14-default.json`, `../runs/codeeval-b14-uncmtp.json` |
| refusal probe | `../runs/refusal-b06-*-r-nothink.json` (`counts.answered`) |
| file size, trunk, fork / master, 6× window, base read, graft, q4_0 lossy, not measured, VRAM | statements matched word for word in RESULTS.md / README.md |

Means of controls (the three b01 no-spec controls), speed-ups (1.9×, 1.4×), the MTP gain (+97%) and the window ratio
(6×) are computed in prep and compared with the rounded figures RESULTS.md / README.md state. Numbers round half up
in both the plates and the copy (`fmt` in `kit.tsx` rounds from the decimal string, so 93.55 prints 93.6 as RESULTS.md has it).

The headline is the PTQ1_0-mtp file on PrismML's fork, default profile (96k q8_0, MTP n=3, b13). The MTP lever
(+97%) and the uncensored variants were measured at 32k f16 (b01, b06), and every plate and post says so.

## Plates (`src/Plates.tsx`, timings in `src/timeline.json`)

01 the result (47.6 → 89.9, 1.9×; thinking on 47.4 → 65.7; 55.7 at 90k; prefill 572 / 503 / 387) · 02 MTP head
(no MTP vs n=3, thinking off and on, +97%) · 03 the window (card preset 16k, default 96k, long 192k, full 262k: decode
empty and deep, 6×) · 04 uncensored (baked 47.5, graft 93.5, LoRA 84.8, probe 20/20 against base 15/20, KLD) · 05
limits (Q2_0 on stock master, full 262k slow, TTFT, error vs BF16 not run) · 06 run it (serve commands, credits) · dh
card. `src/Stills.tsx` builds the stills from the same data.

Type: Hopscotch for titles and the name on the dh card, Stem 7 for numbers and labels, Tick 35 (32 px, words only)
for short descriptions, IBM Plex Mono for flags and commands. Palette from secret-sauce `tokens.json`
(`tools/sauce_palette.py`). One vermilion per plate: 1.9× on 01, +97% on 02, 6× on 03, 20/20 on 04, none on 05 and 06,
the DEFAULT stamp on the flags card; the social cards (results, poster) use sun + cobalt. sauce-lint flags the 240 px
1.9× on plate 01 as two vermilion regions (the "1" stands apart); it is one number, as on the Maxwell promo's 1.34×.

## Music

Video fits the music: `public/audio/bed.m4a` is the Flint promo's 30 s bed (117.5 BPM, sound ends at 23.86 s), copied
in unchanged from the Maxwell promo, not looped or stretched. Plates cut on its bars (one bar = 2.043 s: 0, 4.09,
8.17, 12.26, 16.34, 20.43, dh card at 24.51); the mux keeps the video's 28 s, so the last 4 s are the dh card after the
bed ends, as in the earlier cuts. No new bed was generated, so the shared GPU was not used.

## Credits on screen

PrismML (Ternary Bonsai 2.5 27B, the fork, the MTP head), AtomicChat (uncensored edit), Qwen (Qwen3.8-27B), llama.cpp
and ggml-org (engine), 0xSero's inference-optimisation skill (method).
