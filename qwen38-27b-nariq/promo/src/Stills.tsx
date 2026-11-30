import React from 'react';
import {AbsoluteFill} from 'remotion';
import {Arr, CHIP, D, DER, ED, Glyph, HW_SHORT, Hop, KL, LO, Lab, MODEL, P, Px, S, SIZE, ST, STATUS, TU, Tick, type Theme, URL, V30, fmt, frac, kctx, mono, needles, pct, pct1, setTheme, useFonts, x0, x1} from './kit';

// Stills for the thread, built from the same data as the video (layout from ../../ternary-bonsai-27b/promo/src/Stills.tsx):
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
    {two ? <><Lab>RTX 3060 12 GB · NARI-LABS FORK</Lab><Lab style={{marginTop: 8}}>{URL.toUpperCase()}</Lab></> : <Lab>{HW_SHORT}</Lab>}
  </div>
);
const Sun: React.FC<{size: number; children: React.ReactNode; style?: React.CSSProperties}> = ({size, children, style}) => (
  <div style={{display: 'inline-block', background: P.sun, padding: `${size / 8}px ${size / 4}px`, ...style}}>
    <Px size={size} color={P.onSun}>{children}</Px>
  </div>
);

/** Results card, 1600 x 900: the headline, then thinking on / deep, prefill, rewrite. */
const Results: React.FC<{theme: Theme}> = ({theme}) => {
  setTheme(theme);
  useFonts();
  const cols: [string, React.ReactNode, string][] = [
    ['THINKING ON · AT 60K', <><Px size={S.m}>{fmt(TU.decode_think, 1)}</Px><Px size={S.m} style={{marginLeft: 24}}>{fmt(TU.decode_60k, 1)}</Px></>, `TOK/S · ${kctx(TU.ctx)} WINDOW`],
    ['PREFILL 8K / 32K / 60K', <Px size={S.m}>{`${fmt(TU.prefill_8k)}/${fmt(TU.prefill_32k)}/${fmt(TU.prefill_60k)}`}</Px>, 'TOK/S'],
    ['REWRITE A FILE', <Px size={S.m}>{fmt(ED.both)}</Px>, 'TOK/S · NGRAM-MOD'],
  ];
  return (
    <AbsoluteFill style={{background: P.paper}}>
      <Head text={`3060-RECIPES · QWEN38-27B-NARIQ · ${STATUS}`} />
      <Hop size={S.l} style={{position: 'absolute', left: 48, top: 128}}>{`${MODEL} on a 12 GB RTX 3060`}</Hop>
      <Lab color={P.cobaltText} style={{position: 'absolute', left: 48, top: 232}}>{`${SIZE} DENSE · ALL ${D.model.layers} LAYERS IN VRAM · 2.5 BPW ${fmt(D.weights.gb, 2)} GB · ${kctx(TU.ctx)} CTX`}</Lab>
      <div style={{position: 'absolute', left: 48, right: 48, top: 296}}>
        <Lab>{"DECODE TOK/S · THE FORK'S RUN.SH → NGRAM-MOD + 0.8B DRAFT"}</Lab>
        <div style={{display: 'flex', alignItems: 'center', gap: 24, marginTop: 20}}>
          <Px size={S.xl} color={P.muted}>{fmt(ST.decode_25?.[0], 1)}</Px>
          <Arr size={S.xl} />
          <Sun size={S.xl}>{fmt(TU.decode, 1)}</Sun>
          <Px size={S.xl} color={P.cobaltText} style={{marginLeft: 40}}>{x0(DER.x_stock_25)}</Px>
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
      <div style={{position: 'absolute', left: 48, right: 48, top: 724}}>
        <Lab color={P.ink}>{`NEEDLES ${needles(TU.needles)} · CODEEVAL ${frac(TU.codeeval)} · RUN.SH: ${ST.decode_25?.[1]} SAMPLES`}</Lab>
      </div>
      <Foot />
    </AbsoluteFill>
  );
};

/** Which flags card, 1600 x 900. */
const FLAGS = (): [string, string, string, string][] => [
  ['--spec-type ngram-mod', 'copies spans from the context', `${fmt(ED.ngram)} REWRITING`, 'FREE'],
  ['-md 0.8B -ngld 99', 'a small model guesses ahead', `${fmt(LO.decode, 1)} → ${fmt(TU.decode, 1)}`, x1(DER.x_draft)],
  ['--spec-draft-n-max 8', 'best of 4-16 tried', 'P-MIN 0.75', 'N 8'],
  ['-ctk q4_0 -ctv q4_0', 'no decode cost at d0', `KLD +${KL.q4_wiki}`, kctx(TU.ctx)],
  ['-ngl 99 --fit off', 'all 65 layers on the GPU', `${fmt(ST.decode_25?.[0], 1)} WITH FIT`, x0(DER.x_stock_25)],
];
const Flags: React.FC<{theme: Theme}> = ({theme}) => {
  setTheme(theme);
  useFonts();
  const cols = '440px 1fr 320px 120px';
  return (
    <AbsoluteFill style={{background: P.paper}}>
      <Head text={`3060-RECIPES · QWEN38-27B-NARIQ · ${STATUS}`} />
      <Hop size={S.m} style={{position: 'absolute', left: 48, top: 128}}>Which flags</Hop>
      <div style={{position: 'absolute', left: 48, right: 48, top: 216}}>
        <div style={{display: 'grid', gridTemplateColumns: cols, columnGap: 32}}>
          <Lab>FLAG</Lab><Lab>WHAT IT DOES</Lab><Lab style={{textAlign: 'right'}}>RESULT</Lab><Lab style={{textAlign: 'right'}}>GAIN</Lab>
        </div>
        <div style={{marginTop: 12, borderTop: `4px solid ${P.ink}`}}>
          {FLAGS().map(([f, what, ab, g]) => (
            <div key={f} style={{display: 'grid', gridTemplateColumns: cols, columnGap: 32, alignItems: 'center', height: 56, borderBottom: `2px solid ${P.faint}`}}>
              <div style={mono(32, P.cobaltText, 600)}>{f}</div>
              <Tick color={P.muted}>{what}</Tick>
              <div style={{textAlign: 'right'}}><Px size={S.label}>{ab}</Px></div>
              <Px size={S.label} color={P.cobaltText} style={{textAlign: 'right'}}>{g}</Px>
            </div>
          ))}
        </div>
      </div>
      <div style={{position: 'absolute', left: 48, right: 48, top: 588}}>
        <div style={{display: 'flex', alignItems: 'center', gap: 24}}>
          <div style={{background: P.vermilion, padding: '4px 12px'}}><Px size={S.label} color={P.ink}>DEFAULT</Px></div>
          <Lab color={P.ink}>{`./SERVE.SH · ${fmt(TU.decode, 1)} TOK/S · ${fmt(TU.decode_60k, 1)} AT 60K · NARI-LABS FORK`}</Lab>
        </div>
        <div style={{marginTop: 16, background: P.sheet, outline: `2px solid ${P.ink}`, padding: '12px 24px'}}>
          <div style={mono(32)}>{`-ngl 99 --fit off -c ${TU.ctx} -np 1 -ub 256 -fa on -ctk q4_0 -ctv q4_0`}</div>
          <div style={mono(32)}>{'--spec-type ngram-mod,draft-simple -md Qwen3.5-0.8B-Q4_K_M.gguf'}</div>
          <div style={mono(32)}>{'-ngld 99 --spec-draft-n-max 8 --spec-draft-p-min 0.75 -ctkd q4_0 -ctvd q4_0'}</div>
        </div>
      </div>
      <div style={{position: 'absolute', left: 48, right: 48, bottom: 32}}>
        <Lab>{'GAINS VS THE 112K NGRAM-ONLY PROFILE AND THE FORK\'S RUN.SH'}</Lab>
      </div>
    </AbsoluteFill>
  );
};

/** Poster, 1080 x 1350 (4:5). */
const Poster: React.FC<{theme: Theme}> = ({theme}) => {
  setTheme(theme);
  useFonts();
  const cols = '1fr 176px 144px 136px';
  const rows: [string, string, string, string][] = [
    ['2.5 BPW, DEFAULT', fmt(ST.decode_25?.[0], 1), fmt(TU.decode, 1), x0(DER.x_stock_25)],
    ['3.0 BPW, 40K', fmt(ST.decode_30?.[0], 1), fmt(V30.decode, 1), x1(DER.x_stock_30)],
  ];
  const more: [string, string][] = [
    ['THINKING ON · DEEP', `${fmt(TU.decode_think, 1)} · ${fmt(TU.decode_60k, 1)} AT 60K · LONG ${fmt(LO.decode_105k, 1)} AT 106K`],
    ['REWRITE A FILE IN CONTEXT', `${fmt(ED.both)} TOK/S WITH NGRAM-MOD`],
    ['NEEDLES', `${needles(TU.needles)} · ${needles(LO.needles)}`],
    ['2.5 VS 3.0 FILE', `KLD ${KL.f25_wiki?.toFixed(3)} / ${KL.f25_code?.toFixed(3)} · PPL ${pct1(DER.ppl_wiki_pct)} / ${pct(DER.ppl_code_pct)}`],
    ['STOCK', "CARD'S -C 131072 DOES NOT START"],
    ['NOT MEASURED', 'ERROR VS BF16 · CONCURRENCY'],
  ];
  return (
    <AbsoluteFill style={{background: P.paper}}>
      <Head text={`3060-RECIPES · ${STATUS}`} />
      <div style={{position: 'absolute', left: 48, right: 48, top: 128}}>
        <Hop size={S.m}>{`${MODEL} on a 12 GB RTX 3060`}</Hop>
        <Lab color={P.cobaltText} style={{marginTop: 24}}>{`${SIZE} DENSE · ALL IN VRAM · DECODE TOK/S`}</Lab>
        <div style={{display: 'flex', alignItems: 'center', gap: 24, marginTop: 24}}>
          <Px size={S.xl} color={P.muted}>{fmt(ST.decode_25?.[0], 1)}</Px>
          <Arr size={S.xl} />
          <Sun size={S.xl}>{fmt(TU.decode, 1)}</Sun>
        </div>
        <div style={{marginTop: 24, display: 'grid', gridTemplateColumns: cols, columnGap: 24}}>
          <Lab>TOK/S</Lab><Lab style={{textAlign: 'right'}}>RUN.SH</Lab><Lab style={{textAlign: 'right'}}>TUNED</Lab><Lab style={{textAlign: 'right'}}>GAIN</Lab>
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
        <Lab style={{marginTop: 12}}>{"16–26 LAYERS ON CPU · PARTIAL"}</Lab>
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
