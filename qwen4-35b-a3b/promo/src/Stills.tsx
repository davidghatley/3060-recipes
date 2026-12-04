import React from 'react';
import {AbsoluteFill} from 'remotion';
import {Arr, CC, CHIP, D, DER, ENGINE, Glyph, HW_SHORT, Hop, Lab, MODEL, MT, NS, P, Px, S, SH, SIZE, ST, STATUS, TU, Tick, type Theme, URL, ff, fmt, frac, kctx, mono, needles, setTheme, useFonts, wrapFlags} from './kit';

// Stills for the thread (layout from ../../raon-1-mini/promo/src/Stills.tsx):
//   Results (1600x900) · Flags, "which flags" (1600x900) · Poster (1080x1350), each light and dark.
// Social surface: sun + cobalt on the results card and poster (the headline sits on a sun field, in on-sun ink);
// the flags card is a plate (cobalt + vermilion, one DEFAULT stamp). Numbers from data.json; a null prints as a dash.

const Head: React.FC<{text: string}> = ({text}) => (
  <>
    <div style={{position: 'absolute', left: 48, top: 32, display: 'flex', alignItems: 'center', gap: 16, height: 32}}>
      <Glyph rows={CHIP} cell={6} color={P.cobalt} />
      <Lab>{text}</Lab>
    </div>
    <div style={{position: 'absolute', left: 48, right: 48, top: 96, height: 2, background: P.rule}} />
  </>
);
const Foot: React.FC<{two?: boolean}> = ({two}) => (
  <div style={{position: 'absolute', left: 48, right: 48, bottom: 32, borderTop: `2px solid ${P.rule}`, paddingTop: 16}}>
    {two ? <><Lab>{`RTX 3060 12 GB · ${ENGINE.replace('STOCK ', '')}`}</Lab><Lab style={{marginTop: 8}}>{URL.toUpperCase()}</Lab></> : <Lab>{HW_SHORT}</Lab>}
  </div>
);
const Sun: React.FC<{size: number; children: React.ReactNode; style?: React.CSSProperties}> = ({size, children, style}) => (
  <div style={{display: 'inline-block', background: P.sun, padding: `${size / 8}px ${size / 4}px`, ...style}}>
    <Px size={size} color={P.onSun}>{children}</Px>
  </div>
);
const WEIGHTS = `${String(D.weights.file).toUpperCase()} ${fmt(D.weights.gb, 1)} GB`;

/** Results card, 1600 x 900: the headline, then decode deep in the window, prefill, needles. */
const Results: React.FC<{theme: Theme}> = ({theme}) => {
  setTheme(theme);
  useFonts();
  const cols: [string, React.ReactNode, string][] = [
    ['AT 32K', <><Px size={S.m} color={P.muted}>{fmt(ST.decode_32k, 1)}</Px><Arr size={S.m} /><Px size={S.m}>{fmt(TU.decode_32k, 1)}</Px></>, ff('x_32k')],
    ['AT 120K', <Px size={S.m}>{fmt(TU.decode_120k, 1)}</Px>, `TOK/S · ${kctx(TU.ctx)} WINDOW`],
    ['PREFILL 8K', <><Px size={S.m} color={P.muted}>{fmt(ST.prefill_8k)}</Px><Arr size={S.m} /><Px size={S.m}>{fmt(TU.prefill_8k)}</Px></>, `${ff('x_pp')} · ${fmt(NS.prefill_8k)} NO DRAFTER`],
  ];
  return (
    <AbsoluteFill style={{background: P.paper}}>
      <Head text={`3060-RECIPES · ${MODEL.toUpperCase()} · ${STATUS}`} />
      <Hop size={S.l} style={{position: 'absolute', left: 48, top: 128}}>{`${MODEL} on a 12 GB RTX 3060`}</Hop>
      <Lab color={P.cobaltText} style={{position: 'absolute', left: 48, top: 232}}>{`${SIZE} · ${WEIGHTS} · EXPERTS IN RAM`}</Lab>
      <div style={{position: 'absolute', left: 48, right: 48, top: 296}}>
        <Lab>{`DECODE TOK/S · STOCK --FIT → THIS RECIPE, MEDIAN OF ${TU.runs ? TU.runs.length : '—'}`}</Lab>
        <div style={{display: 'flex', alignItems: 'center', gap: 24, marginTop: 20}}>
          <Px size={S.xl} color={P.muted}>{fmt(ST.decode, 1)}</Px>
          <Arr size={S.xl} />
          <Sun size={S.xl}>{fmt(TU.decode, 1)}</Sun>
          <Px size={S.xl} color={P.cobaltText} style={{marginLeft: 40}}>{ff('x_dec')}</Px>
        </div>
      </div>
      <div style={{position: 'absolute', left: 48, right: 48, top: 532, display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', columnGap: 32}}>
        {cols.map(([m, val, sub]) => (
          <div key={m} style={{borderTop: `4px solid ${P.ink}`, paddingTop: 16}}>
            <Lab>{m}</Lab>
            <div style={{display: 'flex', alignItems: 'flex-start', gap: 16, marginTop: 16}}>{val}</div>
            <Px size={S.label} color={P.cobaltText} style={{marginTop: 16}}>{sub}</Px>
          </div>
        ))}
      </div>
      <div style={{position: 'absolute', left: 48, right: 48, top: 716}}>
        <Lab color={P.ink}>{`NEEDLES ${needles(TU.needles)} · CODEEVAL ${frac(TU.codeeval_on)}`}</Lab>
        <Lab style={{marginTop: 8}}>{`RUNS: ${ff('runs')} · QUANT DRIFT NOT MEASURED`}</Lab>
      </div>
      <Foot />
    </AbsoluteFill>
  );
};

/** Which flags card, 1600 x 900. Each row against the better of its two controls. */
const FLAGS = (): [string, string, string, string][] => [
  ['--cpu-moe, MoE cache, q8_0 KV', 'experts in RAM', `${fmt(CC.control, 1)} → ${fmt(CC.q8, 1)}`, ff('cache_gain')],
  [`--moe-cache-cpu-share ${TU.cpu_share}`, 'misses on the CPU', `${fmt(SH.control, 1)} → ${fmt(SH.s95, 1)}`, ff('share_gain')],
  [`--spec-type draft-mtp, n-max ${TU.draft_n}`, 'built-in drafter', `${fmt(MT.control, 1)} → ${fmt(MT.n2, 1)}`, ff('mtp_gain')],
];
const Flags: React.FC<{theme: Theme}> = ({theme}) => {
  setTheme(theme);
  useFonts();
  const cols = '600px 1fr 320px 160px';
  return (
    <AbsoluteFill style={{background: P.paper}}>
      <Head text={`3060-RECIPES · ${MODEL.toUpperCase()} · ${STATUS}`} />
      <Hop size={S.m} style={{position: 'absolute', left: 48, top: 128}}>Which flags</Hop>
      <div style={{position: 'absolute', left: 48, right: 48, top: 208}}>
        <div style={{display: 'grid', gridTemplateColumns: cols, columnGap: 32}}>
          <Lab>FLAG</Lab><Lab>WHAT IT DOES</Lab><Lab style={{textAlign: 'right'}}>TOK/S</Lab><Lab style={{textAlign: 'right'}}>GAIN</Lab>
        </div>
        <div style={{marginTop: 12, borderTop: `4px solid ${P.ink}`}}>
          {FLAGS().map(([f, what, ab, g]) => (
            <div key={f} style={{display: 'grid', gridTemplateColumns: cols, columnGap: 32, alignItems: 'center', height: 64, borderBottom: `2px solid ${P.faint}`}}>
              <div style={mono(32, P.cobaltText, 600)}>{f}</div>
              <Tick color={P.muted}>{what}</Tick>
              <div style={{textAlign: 'right'}}><Px size={S.label}>{ab}</Px></div>
              <Px size={S.label} color={P.cobaltText} style={{textAlign: 'right'}}>{g}</Px>
            </div>
          ))}
        </div>
        <Lab style={{marginTop: 12}}>{`SHARE 0.50: ${fmt(SH.s50, 1)} · 1.0: ${fmt(SH.s100, 1)} · DRAFT 1 TOKEN: ${fmt(MT.n1, 1)} · 3: ${fmt(MT.n3, 1)}`}</Lab>
      </div>
      <div style={{position: 'absolute', left: 48, right: 48, top: 516}}>
        <div style={{display: 'flex', alignItems: 'center', gap: 24}}>
          <div style={{background: P.vermilion, padding: '4px 12px'}}><Px size={S.label} color={P.ink}>DEFAULT</Px></div>
          <Lab color={P.ink}>{`./SERVE.SH · ${fmt(TU.decode, 1)} TOK/S · ${fmt(TU.decode_32k, 1)} AT 32K · ${kctx(TU.ctx)}`}</Lab>
        </div>
        <div style={{marginTop: 16, background: P.sheet, outline: `2px solid ${P.ink}`, padding: '16px 24px'}}>
          {wrapFlags(74).map((l) => <div key={l} style={mono(32)}>{l}</div>)}
        </div>
      </div>
      <div style={{position: 'absolute', left: 48, right: 48, bottom: 32}}>
        <Lab>{`DRAFTER COSTS PREFILL: ${fmt(MT.control_pp)} → ${fmt(MT.n2_pp)}, ${ff('mtp_pp')} · NOSPEC PROFILE ${fmt(NS.prefill_8k)}`}</Lab>
      </div>
    </AbsoluteFill>
  );
};

/** Poster, 1080 x 1350 (4:5). */
const Poster: React.FC<{theme: Theme}> = ({theme}) => {
  setTheme(theme);
  useFonts();
  const cols = '1fr 160px 160px 136px';
  const rows: [string, string, string, string][] = [
    ['DECODE', fmt(ST.decode, 1), fmt(TU.decode, 1), ff('x_dec')],
    ['AT 32K', fmt(ST.decode_32k, 1), fmt(TU.decode_32k, 1), ff('x_32k')],
    ['PREFILL 8K', fmt(ST.prefill_8k), fmt(TU.prefill_8k), ff('x_pp')],
  ];
  const more: [string, string][] = [
    [`MEDIAN OF ${TU.runs ? TU.runs.length : '—'} RUNS · NO PATCHES`, ff('runs')],
    [`DEEP IN THE ${kctx(TU.ctx)} WINDOW`, `${fmt(TU.decode_120k, 1)} AT 120K · PREFILL ${fmt(TU.prefill_124k)} AT 124.5K`],
    ['NEEDLES · FIRST TOKEN AT 124.5K', `${needles(TU.needles)} · ${ff('ttft_124k_min')} MIN`],
    ['CODEEVAL', `${frac(TU.codeeval_on)} THINKING ON · ${frac(TU.codeeval_off)} THINKING OFF`],
    ['CACHE MISSES ON CPU · MTP DRAFTER', `${ff('share_gain')} · ${ff('mtp_gain')} DECODE, ${ff('mtp_pp')} PREFILL`],
    ['1M WINDOW DOES NOT FIT · NOT MEASURED', 'QUANT DRIFT · VISION · TOOL CALLS'],
  ];
  return (
    <AbsoluteFill style={{background: P.paper}}>
      <Head text={`3060-RECIPES · ${STATUS}`} />
      <div style={{position: 'absolute', left: 48, right: 48, top: 128}}>
        <Hop size={S.m}>{`${MODEL} on a 12 GB RTX 3060`}</Hop>
        <Lab color={P.cobaltText} style={{marginTop: 24}}>{`${SIZE} · EXPERTS IN RAM`}</Lab>
        <div style={{display: 'flex', alignItems: 'center', gap: 24, marginTop: 24}}>
          <Px size={S.xl} color={P.muted}>{fmt(ST.decode, 1)}</Px>
          <Arr size={S.xl} />
          <Sun size={S.xl}>{fmt(TU.decode, 1)}</Sun>
        </div>
        <div style={{marginTop: 24, display: 'grid', gridTemplateColumns: cols, columnGap: 24}}>
          <Lab>TOK/S</Lab><Lab style={{textAlign: 'right'}}>STOCK</Lab><Lab style={{textAlign: 'right'}}>TUNED</Lab><Lab style={{textAlign: 'right'}}>GAIN</Lab>
        </div>
        <div style={{marginTop: 12, borderTop: `4px solid ${P.ink}`}}>
          {rows.map(([m, a, b, x]) => (
            <div key={m} style={{display: 'grid', gridTemplateColumns: cols, columnGap: 24, alignItems: 'center', padding: '10px 0', borderBottom: `2px solid ${P.faint}`}}>
              <Lab color={P.ink}>{m}</Lab>
              <Px size={S.label} color={P.muted} style={{textAlign: 'right'}}>{a}</Px>
              <Px size={S.label} style={{textAlign: 'right'}}>{b}</Px>
              <Px size={S.label} color={P.cobaltText} style={{textAlign: 'right'}}>{x}</Px>
            </div>
          ))}
        </div>
        <div style={{marginTop: 24, borderTop: `4px solid ${P.cobalt}`}}>
          {more.map(([k, val]) => (
            <div key={k} style={{padding: '6px 0', borderBottom: `2px solid ${P.faint}`}}>
              <Lab>{k}</Lab>
              <Lab color={P.ink} style={{marginTop: 8}}>{val}</Lab>
            </div>
          ))}
        </div>
      </div>
      <Foot two />
    </AbsoluteFill>
  );
};

export const ResultsLight: React.FC = () => <Results theme="light" />;
export const ResultsDark: React.FC = () => <Results theme="dark" />;
export const FlagsLight: React.FC = () => <Flags theme="light" />;
export const FlagsDark: React.FC = () => <Flags theme="dark" />;
export const PosterLight: React.FC = () => <Poster theme="light" />;
export const PosterDark: React.FC = () => <Poster theme="dark" />;
export {D, DER};
