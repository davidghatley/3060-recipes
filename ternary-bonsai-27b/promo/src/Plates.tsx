import React from 'react';
import {AbsoluteFill, useCurrentFrame} from 'remotion';
import tlJson from './timeline.json';
import {
  Arr, CA, CHIP, CREDITS, D, DER, FU, Glyph, HOP, HW1, HW2, Hop, LO, Lab, MODEL, MONO, MT, Mark, P, Px, Q2, S, SIZE, ST, STATUS, TBD, TU, Tick, type Theme,
  TypeOn, UNC, URL, carry, cells, count, fmt, frac, has, kctx, mono, on, pct, rise, setTheme, show, useFonts, useV, x1,
} from './kit';

// Ternary Bonsai 27B on a 3060, in the Maxwell / Inkling / Qwen family poster style.
//   01 the result · 02 the MTP head · 03 the window · 04 uncensored · 05 limits · 06 run it · dh card.
// Every number comes from data.json (tools/prep.py checks each against runs/). Nulls print as a dash.

/* eslint-disable @typescript-eslint/no-explicit-any */
const tl = tlJson as any;
export const FPS: number = tl.fps;
export const FRAMES = Math.round(tl.total * tl.fps);
export type SceneP = {t: number};

// ---------- chrome ----------
export const M_ = 48;
const Body: React.FC<{children: React.ReactNode}> = ({children}) => {
  const v = useV();
  const top = 128, bottom = v ? 1760 : 976;
  return (
    <div style={{position: 'absolute', left: M_, right: M_, top, height: bottom - top, display: 'flex', flexDirection: 'column', justifyContent: 'center'}}>
      <div>{children}</div>
    </div>
  );
};
const CHAPTERS: [string, string][] = [['hook', 'THE RESULT'], ['mtp', 'MTP HEAD'], ['win', 'THE WINDOW'], ['unc', 'UNCENSORED'], ['limits', 'LIMITS'], ['run', 'RUN IT']];
const Chrome: React.FC<{t: number; si: number; t0: number}> = ({t, si, t0}) => {
  const v = useV();
  return (
    <>
      <div style={{position: 'absolute', left: M_, top: 32, display: 'flex', alignItems: 'center', gap: 16, height: 32}}>
        <Glyph rows={CHIP} cell={6} color={P.cobalt} />
        <Lab><TypeOn text={`PLATE 0${si + 1} · ${CHAPTERS[si][1]}${v ? '' : ' · ' + STATUS}`} t={t} t0={t0} /></Lab>
      </div>
      <div style={{position: 'absolute', right: M_, top: 38, display: 'flex', gap: 8}}>
        {CHAPTERS.map((_, i) => <div key={i} style={{width: 20, height: 20, boxSizing: 'border-box', background: i <= si ? P.cobalt : 'transparent', border: i <= si ? 'none' : `2px solid ${P.rule}`}} />)}
      </div>
      <div style={{position: 'absolute', left: M_, right: M_, top: 96, height: 2, background: P.rule}} />
      <div style={{position: 'absolute', left: M_, right: M_, top: v ? 1784 : 1000, borderTop: `2px solid ${P.rule}`, paddingTop: 16}}>
        {v ? <><Lab>{HW1}</Lab><Lab style={{marginTop: 8}}>{HW2}</Lab></> : <Lab>{`${HW1} · ${HW2}`}</Lab>}
      </div>
    </>
  );
};

// ---------- shared figures ----------
/** A horizontal bar on a shared scale, growing from 0 (k = 0..1). */
export const HBar: React.FC<{value: number | null; max: number; k: number; h: number; color: string}> = ({value, max, k, h, color}) => (
  <div style={{position: 'relative', height: h, width: '100%'}}>
    <div style={{position: 'absolute', left: 0, top: 0, bottom: 0, width: `${(has(value) ? (value as number) / max : 0) * k * 100}%`, background: color}} />
  </div>
);
/** "a → b" at one size, the first value muted. */
const Pair: React.FC<{a: string; b: React.ReactNode; size: number; t?: number; t0?: number; gap?: number}> = ({a, b, size, t = 99, t0 = 0, gap = 24}) => (
  <div style={{display: 'flex', alignItems: 'flex-start', gap}}>
    <Px size={size} color={P.muted}>{a}</Px><Arr size={size} t={t} t0={t0} /><Px size={size}>{b}</Px>
  </div>
);

// ---------- 01 · the result ----------
const Hook: React.FC<SceneP> = ({t}) => {
  const h = tl.hook;
  const v = useV();
  const big = S.x240;
  const sec = v ? S.l : S.m;
  return (
    <Body>
      <div style={rise(t, h.head)}>
        <Lab color={P.cobaltText}>{v ? `${SIZE} DENSE · ALL IN VRAM · ${kctx(TU.ctx)} CTX` : `${SIZE} DENSE · ALL IN VRAM · ${String(D.weights.file).toUpperCase()} ${fmt(D.weights.gb, 2)} GB · ${kctx(TU.ctx)} CTX`}</Lab>
        <Hop size={S.l} style={{marginTop: 24}}>{v ? `${MODEL}\non a 12 GB RTX 3060` : `${MODEL} on a 12 GB RTX 3060`}</Hop>
      </div>
      <div style={{borderTop: `4px solid ${P.ink}`, marginTop: v ? 48 : 40, paddingTop: 24, ...show(t, h.nums)}}>
        <Lab>{v ? 'DECODE TOK/S · STOCK → MTP N=3' : 'DECODE · TOK/S · STOCK LLAMA-SERVER → OWN MTP HEAD, N=3'}</Lab>
        <div style={{display: 'flex', alignItems: 'flex-start', gap: v ? 40 : 56, marginTop: 32, flexWrap: v ? 'wrap' : 'nowrap', rowGap: 32}}>
          <Px size={big} color={P.muted}>{fmt(ST.decode, 1)}</Px>
          <Arr size={big} t={t} t0={h.nums + 0.15} />
          {v && <div style={{flexBasis: '100%', height: 0}} />}
          <Px size={big} style={show(t, h.nums + 0.35)}>{count(TU.decode, t, h.nums + 0.35, 1, ST.decode ?? 0)}</Px>
        </div>
      </div>
      <div style={{display: 'flex', flexDirection: v ? 'column' : 'row', alignItems: 'flex-start', gap: v ? 40 : 96, marginTop: v ? 48 : 16}}>
        <Px size={big} color={P.vermilion} style={show(t, h.x)}>{x1(DER.speedup_decode)}</Px>
        <div style={{display: 'flex', flexDirection: 'column', gap: v ? 40 : 24}}>
          <div style={{borderTop: `2px solid ${P.rule}`, paddingTop: 16, ...show(t, h.sec)}}>
            <Lab>{`THINKING ON · ${x1(DER.speedup_think)}`}</Lab>
            <div style={{marginTop: 16}}><Pair a={fmt(ST.decode_think, 1)} b={fmt(TU.decode_think, 1)} size={sec} t={t} t0={h.sec + 0.1} /></div>
          </div>
          <div style={{borderTop: `2px solid ${P.rule}`, paddingTop: 16, ...show(t, h.pp)}}>
            <Lab>{`AT 90K OF ${kctx(TU.ctx)} · PREFILL 8K / 32K / 90K`}</Lab>
            <div style={{display: 'flex', gap: 40, marginTop: 16}}>
              <Px size={sec}>{fmt(TU.decode_90k, 1)}</Px>
              <Px size={sec} color={P.muted}>{`${fmt(TU.prefill_8k)} / ${fmt(TU.prefill_32k)} / ${fmt(TU.prefill_90k)}`}</Px>
            </div>
          </div>
        </div>
      </div>
    </Body>
  );
};

// ---------- 02 · the MTP head ----------
export const MtpBars: React.FC<{t: number; t0: number; v: boolean; num: number; barH: number; gap?: number}> = ({t, t0, v, num, barH, gap = 40}) => {
  const groups: [string, [string, number, string][]][] = [
    ['THINKING OFF', [['no MTP', MT.controls, P.muted], ['MTP n=3', MT.n3, P.cobalt]]],
    ['THINKING ON', [['no MTP', MT.controls_think, P.muted], ['MTP n=3', MT.n3_think, P.cobalt]]],
  ];
  const max = Math.max(MT.n3 ?? 0, MT.n3_think ?? 0, MT.controls ?? 0);
  return (
    <div style={{display: 'flex', flexDirection: 'column', gap}}>
      {groups.map(([g, rows], gi) => (
        <div key={g} style={{borderTop: `4px solid ${P.ink}`, paddingTop: 16, ...show(t, t0 + gi * 0.5)}}>
          <Lab color={P.ink}>{g}</Lab>
          {rows.map(([name, val, col], i) => {
            const ti = t0 + gi * 0.5 + i * 0.2;
            return (
              <div key={name} style={{display: 'grid', gridTemplateColumns: `${v ? 200 : 240}px 1fr ${num * 3}px`, columnGap: 32, alignItems: 'center', marginTop: 16}}>
                <div style={mono(32, col === P.muted ? P.muted : P.cobaltText, 600)}>{name}</div>
                <HBar value={val} max={max} k={carry(t, ti + 0.1, 0.6)} h={barH} color={col} />
                <Px size={num} color={col === P.muted ? P.muted : P.ink} style={{textAlign: 'right'}}>{count(val, t, ti + 0.1, 1, 0, 0.6)}</Px>
              </div>
            );
          })}
        </div>
      ))}
    </div>
  );
};
const Mtp: React.FC<SceneP> = ({t}) => {
  const k = tl.mtp;
  const v = useV();
  return (
    <Body>
      <Hop size={S.l} style={rise(t, k.in)}>{v ? 'Every layer on\nthe card, so its\nMTP head pays' : 'Every layer on the card, so its MTP head pays'}</Hop>
      <Lab style={{marginTop: 20, ...show(t, k.in + 0.2)}}>{v ? 'DECODE TOK/S · 32K F16 · 3 CONTROLS' : 'DECODE TOK/S · 32K F16 · AGAINST THREE CONTROLS · SAME FILE'}</Lab>
      <div style={{marginTop: 32}}><MtpBars t={t} t0={k.rows} v={v} num={S.l} barH={v ? 56 : 40} gap={v ? 48 : 24} /></div>
      <div style={{display: 'flex', flexDirection: v ? 'column' : 'row', alignItems: v ? 'flex-start' : 'flex-end', gap: v ? 16 : 40, marginTop: v ? 48 : 32, ...show(t, k.gain)}}>
        <Px size={S.xl} color={P.vermilion}>{pct(DER.mtp_gain_pct)}</Px>
        <div style={{marginBottom: v ? 0 : 12}}>
          {(v ? [`1.75 BITS A WEIGHT: ${fmt(D.weights.gb, 2)} GB`, 'WITH THE HEAD. IT DRAFTS 3,', 'THE MODEL CHECKS THEM IN ONE PASS'] : [`1.75 BITS A WEIGHT: ${fmt(D.weights.gb, 2)} GB WITH THE HEAD.`, 'IT DRAFTS 3, THE MODEL CHECKS THEM IN ONE PASS']).map((x, i) => <Lab key={i} color={P.ink} style={{marginTop: i ? 8 : 0}}>{x}</Lab>)}
        </div>
      </div>
    </Body>
  );
};

// ---------- 03 · the window ----------
export const WIN_ROWS = (): [string, string, number | null, number | null, string, boolean][] => [
  ['card preset', '16k f16', CA.ctx, CA.decode, '–', false],
  ['default', '96k q8_0', TU.ctx, TU.decode, `${fmt(TU.decode_90k, 1)} AT 90K`, true],
  ['long', '192k q4_0', LO.ctx, LO.decode, `${fmt(LO.decode_180k, 1)} AT 180K`, false],
  ['full, no MTP', '262k q4_0', FU.ctx, FU.decode, `${fmt(FU.decode_241k, 1)} AT 241K`, false],
];
const Win: React.FC<SceneP> = ({t}) => {
  const w = tl.win;
  const v = useV();
  const rows = WIN_ROWS();
  const max = FU.ctx ?? 1;
  return (
    <Body>
      <Hop size={S.l} style={rise(t, w.in)}>{v ? 'The same speed\nwith 6× the window' : 'The same speed with 6× the window'}</Hop>
      <Lab style={{marginTop: 20, ...show(t, w.in + 0.2)}}>{v ? 'WINDOW · DECODE EMPTY / DEEP' : 'WINDOW · DECODE TOK/S EMPTY · DECODE DEEP IN THE WINDOW'}</Lab>
      <div style={{marginTop: 32, borderTop: `4px solid ${P.ink}`}}>
        {rows.map(([name, kv, ctx, dec, deep, win], i) => {
          const ti = w.rows + i * 0.3;
          return (
            <div key={name} style={{padding: v ? '24px 0' : '16px 0', borderBottom: `2px solid ${P.faint}`, ...show(t, ti)}}>
              <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'flex-end'}}>
                <div style={{display: 'flex', alignItems: 'baseline', gap: 24}}>
                  <Tick color={win ? P.ink : P.muted}>{name}</Tick>
                  <div style={mono(32, P.cobaltText, 600)}>{kv}</div>
                </div>
                <div style={{display: 'flex', alignItems: 'flex-end', gap: v ? 24 : 48}}>
                  {!v && <Lab style={{marginBottom: 4}}>{deep}</Lab>}
                  <Px size={S.l} color={win ? P.ink : P.muted}>{count(dec, t, ti + 0.1, 1, 0, 0.5)}</Px>
                </div>
              </div>
              <div style={{marginTop: 12}}><HBar value={ctx} max={max} k={carry(t, ti + 0.1, 0.6)} h={v ? 32 : 24} color={win ? P.cobalt : P.muted} /></div>
              {v && <Lab style={{marginTop: 12}}>{deep}</Lab>}
            </div>
          );
        })}
      </div>
      <div style={{display: 'flex', flexDirection: v ? 'column' : 'row', alignItems: v ? 'flex-start' : 'flex-end', gap: v ? 16 : 40, marginTop: v ? 40 : 24, ...show(t, w.gain)}}>
        <Px size={S.xl} color={P.vermilion}>{`${Math.round(DER.window_x)}×`}</Px>
        <div style={{marginBottom: v ? 0 : 12}}>
          <Lab color={P.ink}>Q8_0 K/V SITS AT THE KLD FLOOR AND</Lab>
          <Lab color={P.ink} style={{marginTop: 8}}>COSTS MTP NOTHING ON THE PRISMML FORK</Lab>
        </div>
      </div>
    </Body>
  );
};

// ---------- 04 · uncensored ----------
export const UNC_ROWS = (): [string, string, number | null, number[] | null, boolean][] => [
  ['AtomicChat baked', 'no MTP head', UNC.baked, UNC.refusal?.baked, false],
  ['baked + MTP head', 'tools/graft_mtp.py', UNC.graft, UNC.refusal?.graft, true],
  ['runtime LoRA', '--lora-scaled 1.25', UNC.lora, UNC.refusal?.lora, false],
];
const Unc: React.FC<SceneP> = ({t}) => {
  const u = tl.unc;
  const v = useV();
  const rows = UNC_ROWS();
  const max = Math.max(UNC.graft ?? 0, UNC.lora ?? 0, UNC.baked ?? 0);
  return (
    <Body>
      <Hop size={S.l} style={rise(t, u.in)}>{v ? 'Uncensored, at\nfull speed' : 'Uncensored, at full speed'}</Hop>
      <Lab style={{marginTop: 20, ...show(t, u.in + 0.2)}}>{v ? 'DECODE TOK/S · 32K F16 · PROBE' : 'DECODE TOK/S · 32K F16 · REFUSAL PROBE ANSWERED, 20 PROMPTS'}</Lab>
      <div style={{marginTop: 32, borderTop: `4px solid ${P.ink}`}}>
        {rows.map(([name, how, val, ref, win], i) => {
          const ti = u.rows + i * 0.35;
          return (
            <div key={name} style={{padding: v ? '28px 0' : '16px 0', borderBottom: `2px solid ${P.faint}`, ...show(t, ti)}}>
              <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'flex-end'}}>
                <div>
                  <Tick color={win ? P.ink : P.muted}>{name}</Tick>
                  <div style={{...mono(32, P.cobaltText), marginTop: 12}}>{how}</div>
                </div>
                <div style={{display: 'flex', alignItems: 'flex-end', gap: v ? 32 : 56}}>
                  <Px size={S.m} color={P.muted}>{frac(ref)}</Px>
                  <Px size={S.l} color={win ? P.ink : P.muted}>{count(val, t, ti + 0.1, 1, 0, 0.6)}</Px>
                </div>
              </div>
              <div style={{marginTop: 12}}><HBar value={val} max={max} k={carry(t, ti + 0.1, 0.6)} h={v ? 40 : 28} color={win ? P.cobalt : P.muted} /></div>
            </div>
          );
        })}
      </div>
      <div style={{display: 'flex', flexDirection: v ? 'column' : 'row', alignItems: v ? 'flex-start' : 'flex-end', gap: v ? 16 : 40, marginTop: v ? 40 : 24, ...show(t, u.gain)}}>
        <Px size={S.xl} color={P.vermilion}>{frac(UNC.refusal?.graft)}</Px>
        <div style={{marginBottom: v ? 0 : 12}}>
          {(v ? [`ANSWERED · BASE ${frac(UNC.refusal?.base)}:`, '4 REFUSALS, 1 HEDGE', `KLD VS BASE: BAKED ${UNC.kld_baked?.[0]},`, `LORA ${UNC.kld_lora?.[0]}`] : [`ANSWERED · BASE ${frac(UNC.refusal?.base)}: 4 REFUSALS, 1 HEDGE`, `KLD VS BASE: BAKED ${UNC.kld_baked?.[0]}, LORA ${UNC.kld_lora?.[0]}`]).map((x, i) => <Lab key={i} color={P.ink} style={{marginTop: i ? 8 : 0}}>{x}</Lab>)}
        </div>
      </div>
    </Body>
  );
};

// ---------- 05 · limits ----------
export const LIMITS = (): [string, string, string][] => [
  ['NO FORK: Q2_0 ON MASTER', fmt(Q2.mtp, 1), 'WITH MTP · PTQ1_0 NEEDS THE FORK'],
  ['FULL 262K WINDOW', fmt(FU.decode_241k, 1), 'TOK/S AT 241K · NO MTP'],
  ['FIRST TOKEN, 92K PROMPT', `${fmt(TU.ttft_92k)} S`, `${fmt((FU.ttft_248k ?? 0) / 60)} MIN FOR A 248K PROMPT`],
  ['ERROR VS BF16', 'NOT RUN', 'NO BF16 FILE · ONE USER ONLY'],
];
const Limits: React.FC<SceneP> = ({t}) => {
  const l = tl.limits;
  const v = useV();
  return (
    <Body>
      <Hop size={S.l} style={rise(t, l.in)}>What it does not do</Hop>
      <div style={{display: 'grid', gridTemplateColumns: v ? 'minmax(0, 1fr)' : 'minmax(0, 1fr) minmax(0, 1fr)', columnGap: 64, rowGap: 40, marginTop: 40}}>
        {LIMITS().map(([lab, big, sub], i) => (
          <div key={lab} style={{borderTop: `4px solid ${P.cobalt}`, paddingTop: 20, ...show(t, l.rows + i * 0.3)}}>
            <Lab color={P.ink}>{lab}</Lab>
            <Px size={S.l} style={{marginTop: 16}}>{big}</Px>
            <Lab style={{marginTop: 16}}>{sub}</Lab>
          </div>
        ))}
      </div>
    </Body>
  );
};

// ---------- 06 · run it ----------
const CMD: [string, string][] = [
  ['./serve.sh', '96k, MTP n=3'],
  ['TB_PROFILE=long ./serve.sh', '192k q4_0'],
  ['TB_PROFILE=full ./serve.sh', '262k, no MTP'],
  ['VARIANT=uncensored-mtp ./serve.sh', 'graft first'],
];
const Run: React.FC<SceneP> = ({t}) => {
  const r = tl.run;
  const v = useV();
  const k = carry(t, r.cmd, 0.5);
  const sz = 32;
  const box = (
    <div style={{background: P.sheet, outline: `2px solid ${P.ink}`, padding: v ? '20px 24px' : '20px 32px', clipPath: k >= 1 ? 'none' : `inset(-4px ${(1 - k) * 100}% -4px -4px)`}}>
      {CMD.map(([c, note], i) => (
        <div key={i} style={{display: 'flex', flexDirection: v ? 'column' : 'row', marginBottom: i < CMD.length - 1 ? (v ? 16 : 4) : 0}}>
          <div style={{...mono(v ? sz : 48), width: v ? undefined : 1040}}><TypeOn text={c} t={t} t0={r.cmd + 0.2 + i * 0.15} rate={0.008} /></div>
          <div style={{...mono(v ? sz : 48, P.muted), ...show(t, r.cmd + 0.5 + i * 0.15)}}>{`# ${note}`}</div>
        </div>
      ))}
    </div>
  );
  return (
    <Body>
      <Px size={S.l} color={P.cobaltText} style={{whiteSpace: 'pre', lineHeight: '88px', ...show(t, r.cmd + 0.6)}}>{v ? 'github.com/\ndavidghatley/\n3060-recipes' : URL}</Px>
      <div style={{marginTop: 24}}>{box}</div>
      <div style={{marginTop: 32, borderTop: `2px solid ${P.ink}`}}>
        {CREDITS.map(([key, val], i) => (
          <div key={key} style={{display: 'grid', gridTemplateColumns: v ? '1fr' : '460px 1fr', rowGap: 8, padding: v ? '16px 0' : '10px 0', borderBottom: `2px solid ${P.faint}`, ...show(t, r.credits + i * 0.15)}}>
            <Lab>{key}</Lab>
            <Lab color={P.ink}>{val}</Lab>
          </div>
        ))}
      </div>
    </Body>
  );
};

// ---------- the dh card (same close as the Flint, Inkling, Qwen and Maxwell videos; the name in Hopscotch) ----------
const DhCard: React.FC<{t: number}> = ({t}) => {
  const t0 = tl.end.dh;
  return (
    <AbsoluteFill style={{background: P.paper, display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', gap: 56}}>
      <Mark cell={48} n={cells(t, t0, 21, 0.05)} />
      <div style={{textAlign: 'center', opacity: on(t, t0 + 1.2) ? 1 : 0}}>
        <div style={{fontFamily: HOP, fontWeight: 400, fontSynthesis: 'none', fontSize: 72, lineHeight: '88px', color: P.ink}}>David Hatley</div>
        <div style={{fontFamily: MONO, fontSize: 32, lineHeight: '40px', color: P.muted, marginTop: 12}}>design · AI/ML · generative tools</div>
        <div style={{display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 16, marginTop: 48}}>
          <Glyph rows={CHIP} cell={6} />
          <span style={{fontFamily: MONO, fontSize: 32, lineHeight: '40px', color: P.ink}}>{URL}</span>
        </div>
      </div>
    </AbsoluteFill>
  );
};

// ---------- composition ----------
const SCENES: [string, React.FC<SceneP>][] = [['hook', Hook], ['mtp', Mtp], ['win', Win], ['unc', Unc], ['limits', Limits], ['run', Run]];
const Launch: React.FC<{theme?: Theme}> = ({theme = 'light'}) => {
  setTheme(theme);
  useFonts();
  const t = useCurrentFrame() / FPS;
  if (t >= tl.end.dh) return <DhCard t={t} />;
  const idx = SCENES.reduce((acc, [k], i) => (t >= tl[k].in ? i : acc), 0);
  const Scene = SCENES[idx][1];
  return (
    <AbsoluteFill style={{background: P.paper}}>
      <Chrome t={t} si={idx} t0={idx === 0 ? -1 : tl[SCENES[idx][0]].in} />
      <Scene t={t} />
    </AbsoluteFill>
  );
};
export const TbLight: React.FC = () => <Launch theme="light" />;
export const TbDark: React.FC = () => <Launch theme="dark" />;
