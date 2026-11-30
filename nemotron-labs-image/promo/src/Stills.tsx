import React from 'react';
import {AbsoluteFill} from 'remotion';
import {Arr, CHIP, D, DER, Glyph, Hop, LV, Lab, MODEL, P, Px, S, SIZE, ST, STATUS, TU, Tick, type Theme, URL, best, fmt, mono, pct, setTheme, useFonts, x2} from './kit';
import {IMG, Pic} from './Plates';

// Stills for the thread, built from the same data as the video:
//   Results (1600x900) · Flags, "which flags" (1600x900) · Poster (1080x1350), each light and dark.
// Social surface: sun + cobalt on the results card and poster (the headline sits on a sun field, in on-sun ink);
// the flags card is a plate (cobalt + vermilion, one DEFAULT stamp). Numbers from data.json; a null prints as a dash.
// Images are the committed seed-42 qualification images, whole, with RESULTS.md's defect notes.

const Head: React.FC<{text: string}> = ({text}) => (
  <>
    <div style={{position: 'absolute', left: 48, top: 32, display: 'flex', alignItems: 'center', gap: 16, height: 32}}>
      <Glyph rows={CHIP} cell={6} color={P.cobalt} />
      <Lab>{text}</Lab>
    </div>
    <div style={{position: 'absolute', left: 48, right: 48, top: 96, height: 2, background: P.rule}} />
  </>
);
const Sun: React.FC<{size: number; children: React.ReactNode; style?: React.CSSProperties}> = ({size, children, style}) => (
  <div style={{display: 'inline-block', background: P.sun, padding: `${size / 8}px ${size / 4}px`, ...style}}>
    <Px size={size} color={P.onSun}>{children}</Px>
  </div>
);
const Caption: React.FC<{k: string; size: number}> = ({k, size}) => {
  const im = IMG(k);
  if (!im) return null;
  return (
    <div>
      <Pic file={im.file} size={size} />
      <div style={{...mono(25, P.ink), lineHeight: '32px', whiteSpace: 'pre-wrap', width: size, marginTop: 12}}>{`${im.key}: ${im.defect}`}</div>
    </div>
  );
};

/** Results card, 1600 x 900: the headline on the left, the seed-42 fox on the right. */
const Results: React.FC<{theme: Theme}> = ({theme}) => {
  setTheme(theme);
  useFonts();
  const fox = IMG('fox');
  return (
    <AbsoluteFill style={{background: P.paper}}>
      <Head text={`3060-RECIPES · NEMOTRON-LABS-IMAGE · ${STATUS}`} />
      <div style={{position: 'absolute', left: 48, top: 128, width: 936}}>
        <Hop size={S.l}>{`${MODEL}\non a 12 GB RTX 3060`}</Hop>
        <Lab color={P.cobaltText} style={{marginTop: 24}}>{`${SIZE} MOE · ${D.weights.file} ${fmt(D.weights.gb, 1)} GB`}</Lab>
        <Lab style={{marginTop: 32}}>{`SECONDS PER ${D.image.w}×${D.image.h} IMAGE`}</Lab>
        <div style={{display: 'flex', alignItems: 'center', gap: 24, marginTop: 20}}>
          <Px size={S.xl} color={P.muted}>{fmt(ST.wall, 1)}</Px>
          <Arr size={S.xl} />
          <Sun size={S.xl}>{fmt(TU.wall, 1)}</Sun>
        </div>
        <div style={{display: 'flex', alignItems: 'flex-end', gap: 40, marginTop: 24}}>
          <Px size={S.xl} color={P.cobaltText}>{x2(DER.speedup_wall)}</Px>
          <div style={{marginBottom: 8}}>
            <Lab color={P.ink}>{`${fmt(ST.decode, 1)} → ${fmt(TU.decode, 1)}`}</Lab>
            <Lab style={{marginTop: 8}}>DECODE TOK/S</Lab>
          </div>
        </div>
        <div style={{...mono(25, P.muted), lineHeight: '32px', marginTop: 16}}>{`stock: median of ${ST.n_prompts} prompts · tuned: median of ${TU.n_prompts}, all valid`}</div>
      </div>
      {fox && (
        <div style={{position: 'absolute', right: 48, top: 128, width: 520}}>
          <Pic file={fox.file} size={520} />
          <div style={{...mono(25, P.ink), lineHeight: '32px', whiteSpace: 'pre-wrap', marginTop: 16}}>{`fox, seed ${D.image.seed}, tuned default, not picked: ${fox.defect}`}</div>
        </div>
      )}
      <div style={{position: 'absolute', left: 48, right: 48, bottom: 32, borderTop: `2px solid ${P.rule}`, paddingTop: 16}}>
        <Lab>{URL.toUpperCase()}</Lab>
      </div>
    </AbsoluteFill>
  );
};

/** Which flags card, 1600 x 900. */
const FLAGS = (): [string, string, string, string][] => [
  [`--cpu-moe --moe-cache-mib ${LV.cache_mib_tuning}`, 'hot experts on GPU', `${fmt(best(LV.cache_controls), 1)} → ${fmt(LV.cache, 1)}`, pct(DER.cache_gain_pct)],
  ['--backend-sampling', 'sampling on the GPU', `${fmt(best(LV.bs_controls), 1)} → ${fmt(LV.bs, 1)}`, pct(DER.bs_gain_pct)],
  [`--moe-cache-mib ${TU.cache_mib}`, 'bigger cache', `${fmt(best(LV.c7000_controls), 1)} → ${fmt(LV.c7000, 1)}`, `+${fmt(DER.c7000_gain_pct, 1)}%`],
];
const Flags: React.FC<{theme: Theme}> = ({theme}) => {
  setTheme(theme);
  useFonts();
  const cols = '580px 1fr 320px 170px';
  return (
    <AbsoluteFill style={{background: P.paper}}>
      <Head text={`3060-RECIPES · NEMOTRON-LABS-IMAGE · ${STATUS}`} />
      <Hop size={S.m} style={{position: 'absolute', left: 48, top: 128}}>Which flags</Hop>
      <div style={{position: 'absolute', left: 48, right: 48, top: 216}}>
        <div style={{display: 'grid', gridTemplateColumns: cols, columnGap: 32}}>
          <Lab>FLAG</Lab><Lab>WHAT IT DOES</Lab><Lab style={{textAlign: 'right'}}>TOK/S</Lab><Lab style={{textAlign: 'right'}}>GAIN</Lab>
        </div>
        <div style={{marginTop: 12, borderTop: `4px solid ${P.ink}`}}>
          {FLAGS().map(([f, what, ab, g]) => (
            <div key={f} style={{display: 'grid', gridTemplateColumns: cols, columnGap: 32, alignItems: 'center', height: 72, borderBottom: `2px solid ${P.faint}`}}>
              <div style={mono(32, P.cobaltText, 600)}>{f}</div>
              <Tick color={P.muted}>{what}</Tick>
              <div style={{textAlign: 'right'}}><Px size={S.label}>{ab}</Px></div>
              <Px size={S.label} color={P.cobaltText} style={{textAlign: 'right'}}>{g}</Px>
            </div>
          ))}
        </div>
        <Lab style={{marginTop: 12}}>DECODE, TUNING SAMPLE · EACH AGAINST ITS OWN CONTROLS</Lab>
        <Lab style={{marginTop: 8}}>NO GAIN: THREADS, UB 256, --LOAD-MODE NONE</Lab>
      </div>
      <div style={{position: 'absolute', left: 48, right: 48, top: 612}}>
        <div style={{display: 'flex', alignItems: 'center', gap: 24}}>
          <div style={{background: P.vermilion, padding: '4px 12px'}}><Px size={S.label} color={P.ink}>DEFAULT</Px></div>
          <Lab color={P.ink}>{`./SERVE.SH · ${fmt(TU.decode, 1)} TOK/S · ${fmt(TU.wall, 1)} S PER IMAGE`}</Lab>
        </div>
        <div style={{marginTop: 16, background: P.sheet, outline: `2px solid ${P.ink}`, padding: '16px 24px'}}>
          <div style={mono(32)}>{'-ngl 99 --cpu-moe --fit off -c 6144 -np 1 -fa on'}</div>
          <div style={mono(32)}>{`--moe-cache-mib ${TU.cache_mib} --moe-cache-cpu-share 0.95 --backend-sampling`}</div>
        </div>
      </div>
      <div style={{position: 'absolute', left: 48, right: 48, bottom: 32}}>
        <Lab>STOCK: THE CARD&apos;S LINE WITHOUT -NGL, SO --FIT PICKS THE SPLIT</Lab>
      </div>
    </AbsoluteFill>
  );
};

/** Poster, 1080 x 1350 (4:5). */
const Poster: React.FC<{theme: Theme}> = ({theme}) => {
  setTheme(theme);
  useFonts();
  const lim = ['MODEL CARD LINE: NO LOAD ON 12 GB', 'SAME SEED: TUNED AND STOCK DIFFER', 'DRIFT VS BF16: NOT MEASURED'];
  return (
    <AbsoluteFill style={{background: P.paper}}>
      <Head text={`3060-RECIPES · ${STATUS}`} />
      <div style={{position: 'absolute', left: 48, right: 48, top: 128}}>
        <Hop size={S.l}>{`${MODEL}\non a 12 GB RTX 3060`}</Hop>
        <Lab color={P.cobaltText} style={{marginTop: 24}}>{`SECONDS PER ${D.image.w}×${D.image.h} IMAGE`}</Lab>
        <div style={{display: 'flex', alignItems: 'center', gap: 24, marginTop: 24}}>
          <Px size={S.l} color={P.muted}>{fmt(ST.wall, 1)}</Px>
          <Arr size={S.l} />
          <Sun size={S.l}>{fmt(TU.wall, 1)}</Sun>
          <Px size={S.l} color={P.cobaltText} style={{marginLeft: 16}}>{x2(DER.speedup_wall)}</Px>
        </div>
        <Lab color={P.ink} style={{marginTop: 16}}>{`DECODE ${fmt(ST.decode, 1)} → ${fmt(TU.decode, 1)} TOK/S`}</Lab>
        <div style={{display: 'flex', justifyContent: 'space-between', marginTop: 24}}>
          <Caption k="fox" size={440} />
          <Caption k="sign" size={440} />
        </div>
        <div style={{marginTop: 20, borderTop: `4px solid ${P.cobalt}`}}>
          {lim.map((x) => (
            <div key={x} style={{padding: '4px 0', borderBottom: `2px solid ${P.faint}`}}><Lab color={P.ink}>{x}</Lab></div>
          ))}
        </div>
      </div>
      <div style={{position: 'absolute', left: 48, right: 48, bottom: 32, borderTop: `2px solid ${P.rule}`, paddingTop: 16, display: 'flex', justifyContent: 'space-between', alignItems: 'baseline'}}>
        <div>
          <div style={{...mono(25, P.muted), lineHeight: '32px'}}>NVIDIA OneWay Noncommercial License: research and evaluation only</div>
          <Lab style={{marginTop: 8}}>{URL.toUpperCase()}</Lab>
        </div>
      </div>
    </AbsoluteFill>
  );
};

export const ResultsLight: React.FC = () => <Results theme="light" />;
export const ResultsDark: React.FC = () => <Results theme="dark" />;
export const FlagsLight: React.FC = () => <Flags theme="light" />;
export const FlagsDark: React.FC = () => <Flags theme="dark" />;
export const PosterLight: React.FC = () => <Poster theme="light" />;
export const PosterDark: React.FC = () => <Poster theme="dark" />;
