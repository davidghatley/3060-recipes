# Qwen3.8-27B NariQ promo

A 28 s video (16:9 and 9:16, light and dark), three thread stills in both themes and the launch copy for the
`qwen38-27b-nariq` recipe. Same family as `../../ternary-bonsai-27b/promo/` and `../../maxwell-v1-flash/promo/`
(poster plates, dh card close), built in Remotion; the scaffolding (`kit.tsx`, `prep.py`, `xcount.py`, `render.sh`) is
copied from the Bonsai promo and adapted.

## Re-render

```sh
cd qwen38-27b-nariq/promo
./render.sh stills    # data + six stills + lint (seconds)
./render.sh frames    # one frame per plate, each theme and ratio, + lint
./render.sh video     # the four cuts with the music bed (several minutes each, CPU only)
./render.sh           # all of it
python3 -I tools/xcount.py out/post.md   # X-weighted count of each post
```

Rendering is CPU only (Chromium with SwiftShader, `--gl=swangle`, `nice -n 19`, 2 frames at a time by default, `CONC=`
to change), so it stays out of the way of a GPU job and of another promo render. `node_modules` links to
`../../flint/promo/node_modules` (Remotion 4.0.529). `TMPDIR` defaults to `/mnt/scratch/tmp-qwen38-27b-nariq/promo`;
`/` is nearly full.

Outputs in `out/` (gitignored):
- `qwen38-27b-nariq-{results,flags}-{light,dark}.png` (1600×900), `qwen38-27b-nariq-poster-{light,dark}.png` (1080×1350)
- `qwen38-27b-nariq-video-{light,dark}-{16x9,9x16}.mp4` (60 fps, with music); silent masters in `out/video/silent/`
- `out/frames/`: review frames; `out/copy-filled.md`: `copy.md` with the numbers in; `out/post.md`: the final thread
  with counts, notes on each number's window and batch, alt text and the handle table

## Where the numbers come from

`../promo-data.json` holds the headline numbers from `../RESULTS.md` and `../README.md`, each naming its source.
`tools/prep.py` reads that source and prints a PROBLEM for any mismatch, and the plates then say `DRAFT` instead of
`MEASURED` (55 values checked, none differ):

| Value | Checked against |
|---|---|
| decode / prefill, `[value, label, case]` | the `-med` rows of `../runs/ledger.jsonl` (`code-*-med`, `pp-*-med`, `edit-med`) |
| the fork's `run.sh` (1.71 / 2.77) | median of the raw `code-0k` samples of `b16b-30-stock` / `b16b-25-stock` (no `-med` row: the runs were stopped) |
| needles, TTFT at 62k and 108k | `../runs/ledger.jsonl` needle rows (`found`, `prompt_n`, `ttft_s`) |
| KLD 2.5 vs 3.0, q4_0 K/V | `b10-kld-*` ledger rows (`mean_kld`, 3 decimals); perplexity rise from `ppl_ratio` |
| codeeval | `../runs/codeeval-b18-25-default.json`, `../runs/codeeval-b17-30-default.json` |
| the card's command failing | the `cudaMalloc failed` line in `../runs/server-b16-25-card.log` |
| file sizes, 65 layers on the GPU, NariQ method, 1.15× verify, ~138 rewrite, no MTP, stock can't load, no BF16, VRAM | statements matched word for word in RESULTS.md / README.md |

Speed-ups over `run.sh` (15×, 12.8×) and the perplexity rise (+7.6% / +16%) are computed in prep and compared with the
rounded figures RESULTS.md states. The draft model's gain (1.8×, 41.93 / 22.96) is computed but RESULTS.md does not
state it; it compares the 64k default (ngram-mod + 0.8B draft) with the 112k long profile (ngram-mod only), both
q4_0 K/V at empty context, and plate 02 and the flags card say so. Numbers round half up in both plates and copy.

Known source wrinkle: RESULTS.md says the two `run.sh` runs "were stopped after 2 samples each"; the ledger has 5
samples for 3.0 bpw (all ~1.71) and 2 for 2.5 bpw. The plates say "2 samples" only for the 2.5 bpw headline.

## Plates (`src/Plates.tsx`, timings in `src/timeline.json`)

01 the result (run.sh 2.8 → 41.9, 15×; thinking on 25.7; 25.1 at 60k; prefill 360 / 330 / 299; rewrite 138) · 02 the
draft model (ngram-mod vs + 0.8B draft, thinking off and on, 1.8×) · 03 the window (64k default, 112k long, 3.0 bpw
40k; decode empty and deep; needles) · 04 two files (KLD 0.165 / 0.316 against the 3.0 file, perplexity, codeeval 8/8
vs 7/8, q4_0 K/V cost) · 05 limits (the card's `-c 131072` does not start, run.sh 1.7 / 2.8, 208 s first token at 62k,
error vs BF16 not run) · 06 run it (serve commands, credits) · dh card. `src/Stills.tsx` builds the stills from the
same data.

Type: Hopscotch for titles, Stem 7 for numbers and labels, Tick 35 for short descriptions, IBM Plex Mono for flags and
commands. Palette from secret-sauce `tokens.json` (`tools/sauce_palette.py`). One vermilion per plate: 15× on 01, 1.8×
on 02, 112K on 03, none on 04–06, the DEFAULT stamp on the flags card; the social cards (results, poster) use sun +
cobalt. sauce-lint flags the 15× on 01 and the 112K on 03 as two vermilion regions each (the digits stand apart); each
is one number.

## Music

Video fits the music: `public/audio/bed.m4a` is the Flint promo's 30 s bed (117.5 BPM, sound ends at 23.86 s), copied
in unchanged from the Bonsai promo, not looped or stretched. Plates cut on its bars (one bar = 2.043 s: 0, 4.09, 8.17,
12.26, 16.34, 20.43, dh card at 24.51). No new bed was generated, so the shared GPU was not used.

## Credits on screen

Nari Labs (NariQ, libtrellis, the llama.cpp fork), turboderp (exllamav3, whose trellis tile layout NariQ uses), Qwen
(Qwen3.8-27B, Qwen3.5-0.8B), llama.cpp and ggml-org (engine, the 0.8B GGUF), 0xSero's inference-optimisation skill
(method).
