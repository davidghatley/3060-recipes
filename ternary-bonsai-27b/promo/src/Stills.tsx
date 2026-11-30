import React from 'react';
import {AbsoluteFill} from 'remotion';
import {Arr, CA, CHIP, D, DER, FU, Glyph, HW_SHORT, Hop, LO, Lab, MODEL, MT, P, Px, Q2, S, SIZE, ST, STATUS, TBD, TU, Tick, type Theme, UNC, URL, fmt, frac, kctx, mono, pct, setTheme, useFonts, x1} from './kit';

// Stills for the thread, built from the same data as the video (layout from ../../maxwell-v1-flash/promo/src/Stills.tsx):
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
    {two ? <><Lab>RTX 3060 12 GB · PRISMML LLAMA.CPP FORK</Lab><Lab style={{marginTop: 8}}>{URL.toUpperCase()}</Lab></> : <Lab>{HW_SHORT}</Lab>}
  </div>
);
const Sun: React.FC<{size: number; children: React.ReactNode; style?: React.CSSProperties}> = ({size, children, style}) => (
  <div style={{display: 'inline-block', background: P.sun, padding: `${size / 8}px ${size / 4}px`, ...style}}>
    <Px size={size} color={P.onSun}>{children}</Px>
  </div>
);
const needles = (n: [string, string][] | undefined) => {
  if (!n) return TBD;
  if (n.every(([, f]) => f === n[0][1])) return `${n[0][1]} AT ${n.map(([c]) => c.toUpperCase()).join(', ')}`;
  return n.map(([c, f]) => `${f} AT ${c.toUpperCase()}`).join(', ');
};

/** Results card, 1600 x 900: the headline, then thinking on, deep decode, prefill. */
const Results: React.FC<{theme: Theme}> = ({theme}) => {
  setTheme(theme);
  useFonts();
  const cols: [string, React.ReactNode, string][] = [
    ['THINKING ON', <><Px size={S.m} color={P.muted}>{fmt(ST.decode_think, 1)}</Px><Arr size={S.m} /><Px size={S.m}>{fmt(TU.decode_think, 1)}</Px></>, x1(DER.speedup_think)],
    ['DEEP IN THE WINDOW', <Px size={S.m}>{fmt(TU.decode_90k, 1)}</Px>, `TOK/S AT 90K OF ${kctx(TU.ctx)}`],
    ['PREFILL 8K / 32K / 90K', <Px size={S.m}>{`${fmt(TU.prefill_8k)}/${fmt(TU.prefill_32k)}/${fmt(TU.prefill_90k)}`}</Px>, 'TOK/S'],
  ];
  return (
    <AbsoluteFill style={{background: P.paper}}>
      <Head text={`3060-RECIPES · TERNARY-BONSAI-27B · ${STATUS}`} />
      <Hop size={S.l} style={{position: 'absolute', left: 48, top: 128}}>{`${MODEL} on a 12 GB RTX 3060`}</Hop>
      <Lab color={P.cobaltText} style={{position: 'absolute', left: 48, top: 232}}>{`${SIZE} DENSE · ALL IN VRAM · ${String(D.weights.file).toUpperCase()} ${fmt(D.weights.gb, 2)} GB · ${kctx(TU.ctx)} CTX`}</Lab>
      <div style={{position: 'absolute', left: 48, right: 48, top: 296}}>
        <Lab>DECODE TOK/S · STOCK LLAMA-SERVER → OWN MTP HEAD N=3</Lab>
        <div style={{display: 'flex', alignItems: 'center', gap: 24, marginTop: 20}}>
          <Px size={S.xl} color={P.muted}>{fmt(ST.decode, 1)}</Px>
          <Arr size={S.xl} />
          <Sun size={S.xl}>{fmt(TU.decode, 1)}</Sun>
          <Px size={S.xl} color={P.cobaltText} style={{marginLeft: 40}}>{x1(DER.speedup_decode)}</Px>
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
        <Lab color={P.ink}>{`NEEDLES ${needles(TU.needles)} · CODEEVAL ${frac(TU.codeeval)} · CARD ${fmt(TU.vram_gb, 2)} GB`}</Lab>
      </div>
      <Foot />
    </AbsoluteFill>
  );
};

/** Which flags card, 1600 x 900. */
const FLAGS = (): [string, string, string, string][] => [
  ['--spec-draft-n-max 3', 'its own MTP head drafts 3', `${fmt(MT.controls, 1)} → ${fmt(MT.n3, 1)}`, pct(DER.mtp_gain_pct)],
  ['-ctk q8_0 -ctv q8_0', 'K/V at the KLD floor', `${kctx(CA.ctx)} → ${kctx(TU.ctx)} CTX`, `${Math.round(DER.window_x)}×`],
  ['-ctkd q8_0 -ctvd q8_0', 'draft K/V follows the main', 'F16 OTHERWISE', '0.9 GB'],
  ['-np 1', 'one slot, not 4 sharing', `${fmt(TU.ctx)} CTX`, '1 SLOT'],
];
const Flags: React.FC<{theme: Theme}> = ({theme}) => {
  setTheme(theme);
  useFonts();
  const cols = '480px 1fr 320px 160px';
  return (
    <AbsoluteFill style={{background: P.paper}}>
      <Head text={`3060-RECIPES · TERNARY-BONSAI-27B · ${STATUS}`} />
      <Hop size={S.m} style={{position: 'absolute', left: 48, top: 128}}>Which flags</Hop>
      <div style={{position: 'absolute', left: 48, right: 48, top: 216}}>
        <div style={{display: 'grid', gridTemplateColumns: cols, columnGap: 32}}>
          <Lab>FLAG</Lab><Lab>WHAT IT DOES</Lab><Lab style={{textAlign: 'right'}}>RESULT</Lab><Lab style={{textAlign: 'right'}}>GAIN</Lab>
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
        <Lab style={{marginTop: 12}}>{`MTP VS 3 CONTROLS AT 32K · CARD PRESET ${fmt(CA.decode, 1)} AT 16K`}</Lab>
      </div>
      <div style={{position: 'absolute', left: 48, right: 48, top: 604}}>
        <div style={{display: 'flex', alignItems: 'center', gap: 24}}>
          <div style={{background: P.vermilion, padding: '4px 12px'}}><Px size={S.label} color={P.ink}>DEFAULT</Px></div>
          <Lab color={P.ink}>{`./SERVE.SH · ${fmt(TU.decode, 1)} TOK/S · ${fmt(TU.decode_90k, 1)} AT 90K · PRISMML FORK`}</Lab>
        </div>
        <div style={{marginTop: 16, background: P.sheet, outline: `2px solid ${P.ink}`, padding: '16px 24px'}}>
          <div style={mono(32)}>{`-ngl 99 --fit off -c ${TU.ctx} -np 1 -fa on -ctk q8_0 -ctv q8_0`}</div>
          <div style={mono(32)}>{'--spec-type draft-mtp --spec-draft-n-max 3 --spec-draft-p-min 0'}</div>
          <div style={mono(32)}>{'-ctkd q8_0 -ctvd q8_0 --jinja'}</div>
        </div>
      </div>
      <div style={{position: 'absolute', left: 48, right: 48, bottom: 32}}>
        <Lab>{'LONG 192K Q4_0 · FULL 262K NO MTP · Q2_0: NO FORK'}</Lab>
      </div>
    </AbsoluteFill>
  );
};

/** Poster, 1080 x 1350 (4:5). */
const Poster: React.FC<{theme: Theme}> = ({theme}) => {
  setTheme(theme);
  useFonts();
  const cols = '1fr 120px 120px 136px';
  const rows: [string, string, string, string][] = [
    ['DECODE', fmt(ST.decode, 1), fmt(TU.decode, 1), x1(DER.speedup_decode)],
    ['THINKING ON', fmt(ST.decode_think, 1), fmt(TU.decode_think, 1), x1(DER.speedup_think)],
    ['PREFILL 8K', fmt(ST.prefill_8k), fmt(TU.prefill_8k), pct(DER.pp_8k_pct)],
  ];
  const more: [string, string][] = [
    ['DEEP IN THE WINDOW', `${fmt(TU.decode_90k, 1)} AT 90K · LONG ${fmt(LO.decode_180k, 1)} AT 180K`],
    ['FULL 262K WINDOW', `${fmt(FU.decode_241k, 1)} TOK/S AT 241K · NO MTP`],
    ['UNCENSORED, 32K', `BAKED ${fmt(UNC.baked, 1)} · +MTP ${fmt(UNC.graft, 1)} · LORA ${fmt(UNC.lora, 1)}`],
    ['REFUSAL PROBE', `${frac(UNC.refusal?.graft)} ANSWERED · BASE ${frac(UNC.refusal?.base)}`],
    ['NO FORK', `Q2_0 ON STOCK MASTER: ${fmt(Q2.mtp, 1)}`],
    ['NOT MEASURED', 'ERROR VS BF16 · CONCURRENCY'],
  ];
  return (
    <AbsoluteFill style={{background: P.paper}}>
      <Head text={`3060-RECIPES · ${STATUS}`} />
      <div style={{position: 'absolute', left: 48, right: 48, top: 128}}>
        <Hop size={S.m}>{`${MODEL} on a 12 GB RTX 3060`}</Hop>
        <Lab color={P.cobaltText} style={{marginTop: 24}}>{`${SIZE} DENSE · ALL IN VRAM · DECODE TOK/S`}</Lab>
        <div style={{display: 'flex', alignItems: 'center', gap: 24, marginTop: 24}}>
          <Px size={S.xl} color={P.muted}>{fmt(ST.decode, 1)}</Px>
          <Arr size={S.xl} />
          <Sun size={S.xl}>{fmt(TU.decode, 1)}</Sun>
        </div>
        <div style={{marginTop: 24, display: 'grid', gridTemplateColumns: cols, columnGap: 24}}>
          <Lab>TOK/S</Lab><Lab style={{textAlign: 'right'}}>STOCK</Lab><Lab style={{textAlign: 'right'}}>MTP</Lab><Lab style={{textAlign: 'right'}}>GAIN</Lab>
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
