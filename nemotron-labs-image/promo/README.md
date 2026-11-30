# Nemotron-Labs-Image promo

A 28 s video (16:9 and 9:16, light and dark), three thread stills and the launch copy for the `nemotron-labs-image`
recipe. Same family as `../../maxwell-v1-flash/promo/` (poster plates, dh card close), built in Remotion.

## Re-render

```sh
cd nemotron-labs-image/promo
./render.sh stills    # data + stills + lint (seconds)
./render.sh frames    # one frame per plate, each theme and ratio, + lint
./render.sh video     # the four cuts with the music bed (CPU only)
./render.sh           # all of it
python3 -I tools/xcount.py out/post.md   # X-weighted count of each post
```

Rendering is CPU only (Chromium with SwiftShader, `--gl=swangle`, `nice -n 19`, 2 frames at a time), so it stays out
of the way of a GPU job. `node_modules` links to `../../flint/promo/node_modules` (Remotion 4.0.529).

Outputs in `out/` (gitignored):
- `nemotron-labs-image-results-light.png` and `-flags-light.png` (1600×900), `-poster-light.png` and
  `-poster-dark.png` (1080×1350); dark results and flags cards in `out/stills/extra/`
- `nemotron-labs-image-video-{light,dark}-{16x9,9x16}.mp4` (60 fps, with music); silent masters in `out/video/silent/`
- `out/frames/`: review frames; `out/copy-filled.md`: `copy.md` with the numbers in; `out/post.md`: the final thread
  with counts, alt text, the licence question and the handle table

## Where the numbers come from

`../promo-data.json` holds the headline numbers from `../RESULTS.md`, `../README.md` and `../best-config.json`, each
naming its source. `tools/prep.py` reads that source and prints a PROBLEM for any mismatch, and the plates then say
`DRAFT` instead of `MEASURED`:

| Value | Checked against |
|---|---|
| decode tok/s and seconds per image, `[value, label, field]` | the median of the label's gen rows in `../runs/ledger.jsonl` (no `-warm` rows, as `tools/summ.py`) |
| decoder seconds | the `q09-decode` decode rows in `../runs/ledger.jsonl` |
| card line, 23,676 MiB | the failed CUDA allocation in `../runs/server-s00-card-line.log` |
| images and their defect notes | the PNG in `../runs/images/q09-tuned/`, the note word for word in RESULTS.md's quality table |
| statements (lever, seed, drift, card line, no cherry-picking) | word for word in RESULTS.md / README.md |
| licence clauses 2.1 and 3.3 | word for word in NVIDIA's `LICENSE` (skipped with a note if the file is not on the machine) |

Speed-ups and lever gains are computed in prep and compared with the rounded figures RESULTS.md states. Lever gains
are taken against the faster of the two controls, as RESULTS.md does. Prep copies the eight images into
`public/img/` (gitignored) for the plates and stills.

## Plates (`src/Plates.tsx`, timings in `src/timeline.json`)

01 the result (108.6 → 61.5 s per 1024×1024 image, 1.77×; decode 38.7 → 68.7; decoder +0.23 s; the seed-42 fox) ·
02 the lever (stock `--fit` 38.6, MoE cache 65.7 +70%, `--backend-sampling` 74.4 +13%) · 03 and 04 the images (all
eight seed-42 images, whole, each with RESULTS.md's defect note) · 05 limits (card line, same seed different image,
drift vs BF16 not measured, the sign's "AD") · 06 run it (commands, credits, licence line) · dh card.
`src/Stills.tsx` builds the stills from the same data.

The images are shown as made: never cropped, the sign's wrong text visible on plate 03, plate 05 and the poster.

Type: Hopscotch for titles and the name on the dh card, Stem 7 for numbers and labels, IBM Plex Mono for flags,
commands and image notes. Palette from secret-sauce `tokens.json` (`tools/sauce_palette.py`). One vermilion per
plate: 1.77× on 01, +70% on 02, the sign's rule on 03, the "AD" on 05, the DEFAULT stamp on the flags card; the
social cards (results, poster) use sun + cobalt. sauce-lint reports `phosphor-surface` on the frames of plate 04: the
green is the apples in the generated photograph, not a design colour, so it stays.

## Music

Video fits the music: `public/audio/bed.m4a` is the Flint promo's 30 s bed (117.5 BPM, sound ends at 23.86 s), copied
unchanged from the Maxwell promo, not looped or stretched. Plates cut on its bars (one bar = 2.043 s: 0, 4.09, 8.17,
12.26, 16.34, 20.43, dh card at 24.51); the mux keeps the video's 28 s. No new bed was generated, so the shared GPU
was not used.

## Licence

The model, the decoder and the GGUF are under the NVIDIA OneWay Noncommercial License (research or evaluation only,
section 3.3). Plate 06, the poster and post 1 say so. Whether a public post showing the generated images fits the
licence is an open question for the owner, quoted in `out/post.md`.

## Credits on screen

NVIDIA (Nemotron-Labs-Image, decoder), AtomicChat (GGUF), llama.cpp and ggml-org (engine), 0xSero's
inference-optimisation skill (method).
