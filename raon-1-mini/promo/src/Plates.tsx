import React from 'react';
import {AbsoluteFill, useCurrentFrame} from 'remotion';
import tlJson from './timeline.json';
import {
  Arr, CC, CHIP, CREDITS, D, DR, Glyph, HOP, HW1, HW2, Hop, Lab, MODEL, MONO, Mark, P, Px, S, SIZE, ST, STATUS, TU, Tick, type Theme,
  TypeOn, URL, carry, cells, count, ff, fmt, kctx, mono, on, rise, setTheme, show, useFonts, useV,
} from './kit';

// Raon-1-mini on a 3060, in the Ternary Bonsai / Maxwell / Inkling family poster style.
//   01 the result · 02 the expert cache · 03 the drafter · 04 the window · 05 limits · 06 run it · dh card.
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
const CHAPTERS: [string, string][] = [['hook', 'THE RESULT'], ['cache', 'EXPERT CACHE'], ['draft', 'THE DRAFTER'], ['win', 'THE WINDOW'], ['limits', 'LIMITS'], ['run', 'RUN IT']];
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
    <div style={{position: 'absolute', left: 0, top: 0, bottom: 0, width: `${(value !== null && value !== undefined ? value / max : 0) * k * 100}%`, background: color}} />
  </div>
);
/** "a → b" at one size, the first value muted. */
const Pair: React.FC<{a: string; b: React.ReactNode; size: number; t?: number; t0?: number; gap?: number}> = ({a, b, size, t = 99, t0 = 0, gap = 24}) => (
  <div style={{display: 'flex', alignItems: 'flex-start', gap}}>
    <Px size={size} color={P.muted}>{a}</Px><Arr size={size} t={t} t0={t0} /><Px size={size}>{b}</Px>
  </div>
);
/** The plate's one vermilion figure with up to a few caps lines beside (16:9) or under (9:16) it. */
const Gain: React.FC<{t: number; t0: number; big: string; lines: string[]; vlines?: string[]; mt?: number}> = ({t, t0, big, lines, vlines, mt}) => {
  const v = useV();
  return (
    <div style={{display: 'flex', flexDirection: v ? 'column' : 'row', alignItems: v ? 'flex-start' : 'flex-end', gap: v ? 16 : 40, marginTop: mt ?? (v ? 48 : 24), ...show(t, t0)}}>
      <Px size={S.xl} color={P.vermilion}>{big}</Px>
      <div style={{marginBottom: v ? 0 : 12}}>
        {(v && vlines ? vlines : lines).map((x, i) => <Lab key={i} color={P.ink} style={{marginTop: i ? 8 : 0}}>{x}</Lab>)}
      </div>
    </div>
  );
};

// ---------- 01 · the result ----------
const Hook: React.FC<SceneP> = ({t}) => {
  const h = tl.hook;
  const v = useV();
  const big = S.x240;
  const sec = v ? S.l : S.m;
  return (
    <Body>
      <div style={rise(t, h.head)}>
        <Lab color={P.cobaltText}>{v ? `${SIZE} MOE · EXPERTS IN RAM · ${kctx(TU.ctx)} CTX` : `${SIZE} MOE · Q4_K_M ${fmt(D.weights.gb, 1)} GB · EXPERTS IN RAM, HOT ONES CACHED · ${kctx(TU.ctx)} CTX`}</Lab>
        <Hop size={S.l} style={{marginTop: 24}}>{v ? `${MODEL}\non a 12 GB RTX 3060` : `${MODEL} on a 12 GB RTX 3060`}</Hop>
      </div>
      <div style={{borderTop: `4px solid ${P.ink}`, marginTop: v ? 48 : 32, paddingTop: 24, ...show(t, h.nums)}}>
        <Lab>{v ? 'DECODE TOK/S · STOCK → TUNED' : 'DECODE · TOK/S · STOCK --FIT → EXPERT CACHE + DFLASH2 DRAFTER'}</Lab>
        <div style={{display: 'flex', alignItems: 'flex-start', gap: v ? 40 : 56, marginTop: 32, flexWrap: v ? 'wrap' : 'nowrap', rowGap: 32}}>
          <Px size={big} color={P.muted}>{fmt(ST.decode, 1)}</Px>
          <Arr size={big} t={t} t0={h.nums + 0.15} />
          {v && <div style={{flexBasis: '100%', height: 0}} />}
          <Px size={big} style={show(t, h.nums + 0.35)}>{count(TU.decode, t, h.nums + 0.35, 1, ST.decode ?? 0)}</Px>
        </div>
        <div style={{marginTop: 16, ...show(t, h.x)}}>
          {v ? <><Lab>BEST RUN · BUSIER-HOST</Lab><Lab style={{marginTop: 8}}>{`REPEATS ${ff('busy')}`}</Lab></> : <Lab>{`BEST RUN · REPEATS ON A BUSIER HOST ${ff('busy')}`}</Lab>}
        </div>
      </div>
      <div style={{display: 'flex', flexDirection: v ? 'column' : 'row', alignItems: 'flex-start', gap: v ? 40 : 96, marginTop: v ? 48 : 24}}>
        <Px size={big} color={P.vermilion} style={show(t, h.x)}>{ff('x_dec')}</Px>
        <div style={{display: 'flex', flexDirection: 'column', gap: v ? 40 : 24}}>
          <div style={{borderTop: `2px solid ${P.rule}`, paddingTop: 16, ...show(t, h.sec)}}>
            <Lab>{`AT 128K · ${ff('x_128k')}`}</Lab>
            <div style={{marginTop: 16}}><Pair a={fmt(ST.decode_128k, 1)} b={fmt(TU.decode_128k, 1)} size={sec} t={t} t0={h.sec + 0.1} /></div>
          </div>
          <div style={{borderTop: `2px solid ${P.rule}`, paddingTop: 16, ...show(t, h.pp)}}>
            <Lab>{`PREFILL 8K · ${ff('x_pp')}`}</Lab>
            <div style={{marginTop: 16}}><Pair a={fmt(ST.prefill_8k)} b={fmt(TU.prefill_8k)} size={sec} t={t} t0={h.pp + 0.1} /></div>
          </div>
        </div>
      </div>
    </Body>
  );
};

// ---------- 02 · the expert cache ----------
export const CACHE_ROWS = (): [string, string, number | null, boolean][] => [
  ['stock --fit split', '--fit on  # whole layers on the card', ST.decode, false],
  ['3000 MiB cache', '--cpu-moe --moe-cache-mib 3000', CC.c3000, false],
  ['5000 MiB cache', '--cpu-moe --moe-cache-mib 5000', CC.c5000, true],
];
const Cache: React.FC<SceneP> = ({t}) => {
  const c = tl.cache;
  const v = useV();
  const rows = CACHE_ROWS();
  const max = Math.max(...rows.map((r) => r[2] ?? 0));
  return (
    <Body>
      <Hop size={S.l} style={rise(t, c.in)}>{v ? 'Every expert\nin RAM, the hot\nones cached' : 'Every expert in RAM, the hot ones cached'}</Hop>
      <Lab style={{marginTop: 20, ...show(t, c.in + 0.2)}}>{v ? 'DECODE TOK/S · F16 KV · NO DRAFTER' : 'DECODE TOK/S · EMPTY CONTEXT · F16 KV · NO DRAFTER · SAME FORK'}</Lab>
      <div style={{marginTop: 24, borderTop: `4px solid ${P.ink}`}}>
        {rows.map(([name, f, val, win], i) => {
          const ti = c.rows + i * 0.35;
          return (
            <div key={name} style={{padding: v ? '28px 0' : '12px 0', borderBottom: `2px solid ${P.faint}`, ...show(t, ti)}}>
              <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'flex-end'}}>
                <div>
                  <Tick color={win ? P.ink : P.muted}>{name}</Tick>
                  <div style={{...mono(32, P.cobaltText), marginTop: 8}}>{v ? f.split('  #')[0] : f}</div>
                </div>
                <Px size={S.l} color={win ? P.ink : P.muted}>{count(val, t, ti + 0.1, 1, 0, 0.6)}</Px>
              </div>
              <div style={{marginTop: 12}}><HBar value={val} max={max} k={carry(t, ti + 0.1, 0.6)} h={v ? 48 : 28} color={win ? P.cobalt : P.muted} /></div>
            </div>
          );
        })}
      </div>
      <Gain t={t} t0={c.gain} big={ff('cache_gain')}
        lines={[`AGAINST STOCK ${fmt(ST.decode, 1)} · PREFILL ${ff('cache_pp')}`, `THE DEFAULT KEEPS ${TU.cache_mib} MIB NEXT TO THE DRAFTER`]}
        vlines={[`AGAINST STOCK ${fmt(ST.decode, 1)}`, `PREFILL ${ff('cache_pp')}`, `THE DEFAULT KEEPS ${TU.cache_mib} MIB`, 'NEXT TO THE DRAFTER']} />
    </Body>
  );
};

// ---------- 03 · the drafter ----------
export const DRAFT_GROUPS = (): [string, string, [string, number | null, boolean][]][] => [
  ["CARD'S N 7 · F16", ff('n7'), [['no drafter', DR.n7_controls, false], ['DFlash2 n 7', DR.n7, false]]],
  ['N 3 · Q8_0 · EMPTY', ff('n3_gain'), [['no drafter', DR.n3_controls, false], ['DFlash2 n 3', TU.decode, true]]],
  ['N 3 · Q8_0 · AT 128K', ff('deep_gain'), [['no drafter', DR.nodraft_128k, false], ['DFlash2 n 3', TU.decode_128k, true]]],
];
const Draft: React.FC<SceneP> = ({t}) => {
  const d = tl.draft;
  const v = useV();
  const groups = DRAFT_GROUPS();
  const max = TU.decode ?? 1;
  const num = v ? S.l : S.m;
  return (
    <Body>
      <Hop size={S.l} style={rise(t, d.in)}>{v ? "KRAFTON's drafter:\n3 tokens ahead,\nnot the card's 7" : "KRAFTON's drafter: 3 tokens ahead, not 7"}</Hop>
      <Lab style={{marginTop: 20, ...show(t, d.in + 0.2)}}>{v ? 'DECODE TOK/S · VS CONTROLS' : 'DECODE TOK/S · DFLASH2 AGAINST NO-DRAFTER CONTROLS EITHER SIDE'}</Lab>
      <div style={{display: 'flex', flexDirection: 'column', gap: v ? 40 : 16, marginTop: 24}}>
        {groups.map(([g, gain, rows], gi) => (
          <div key={g} style={{borderTop: `4px solid ${P.ink}`, paddingTop: 12, ...show(t, d.rows + gi * 0.45)}}>
            <div style={{display: 'flex', justifyContent: 'space-between'}}>
              <Lab color={P.ink}>{g}</Lab>
              <Px size={S.label} color={P.cobaltText}>{gain}</Px>
            </div>
            {rows.map(([name, val, win], i) => {
              const ti = d.rows + gi * 0.45 + i * 0.15;
              return (
                <div key={name} style={{display: 'grid', gridTemplateColumns: `${v ? 300 : 280}px 1fr ${num * 3}px`, columnGap: 32, alignItems: 'center', marginTop: v ? 16 : 8}}>
                  <div style={mono(32, win ? P.cobaltText : P.muted, 600)}>{name}</div>
                  <HBar value={val} max={max} k={carry(t, ti + 0.1, 0.6)} h={v ? 48 : 28} color={win ? P.cobalt : P.muted} />
                  <Px size={num} color={win ? P.ink : P.muted} style={{textAlign: 'right'}}>{count(val, t, ti + 0.1, 1, 0, 0.6)}</Px>
                </div>
              );
            })}
          </div>
        ))}
      </div>
      <Gain t={t} t0={d.gain} big={ff('n7')} mt={v ? 48 : 20}
        lines={["THE CARD'S N 7: EACH VERIFY BATCH READS", "THE UNION OF EVERY TOKEN'S EXPERTS FROM RAM"]}
        vlines={["THE CARD'S N 7: EACH VERIFY", 'BATCH READS THE UNION OF', "EVERY TOKEN'S EXPERTS FROM RAM"]} />
    </Body>
  );
};

// ---------- 04 · the window ----------
export const DEPTH_ROWS = (): [string, number | null][] => [
  ['empty context', TU.decode],
  ['at 128k', TU.decode_128k],
  ['at 245k', TU.decode_245k],
];
const Win: React.FC<SceneP> = ({t}) => {
  const w = tl.win;
  const v = useV();
  const rows = DEPTH_ROWS();
  const max = TU.decode ?? 1;
  const pp = `${fmt(TU.prefill_8k)} / ${fmt(TU.prefill_32k)} / ${fmt(TU.prefill_131k)} / ${fmt(TU.prefill_247k)}`;
  return (
    <Body>
      <Hop size={S.l} style={rise(t, w.in)}>{v ? 'The whole 262k\nwindow holds up' : 'The whole 262k window holds up'}</Hop>
      <Lab style={{marginTop: 20, ...show(t, w.in + 0.2)}}>{v ? 'DECODE TOK/S BY DEPTH · DEFAULT' : 'DECODE TOK/S BY DEPTH · DEFAULT PROFILE, Q8_0 KV, DFLASH2 N 3'}</Lab>
      <div style={{marginTop: 24, borderTop: `4px solid ${P.ink}`}}>
        {rows.map(([name, val], i) => {
          const ti = w.rows + i * 0.3;
          return (
            <div key={name} style={{padding: v ? '24px 0' : '12px 0', borderBottom: `2px solid ${P.faint}`, ...show(t, ti)}}>
              <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'flex-end'}}>
                <Tick color={i ? P.muted : P.ink}>{name}</Tick>
                <Px size={v ? S.l : S.m}>{count(val, t, ti + 0.1, 1, 0, 0.5)}</Px>
              </div>
              <div style={{marginTop: 12}}><HBar value={val} max={max} k={carry(t, ti + 0.1, 0.6)} h={v ? 40 : 24} color={P.cobalt} /></div>
            </div>
          );
        })}
      </div>
      <div style={{marginTop: 24, ...show(t, w.rows + 1.0)}}>
        <Lab>{v ? 'PREFILL TOK/S · 8K / 32K / 131K / 247K' : 'PREFILL TOK/S · 8K / 32K / 131K / 247K PROMPT'}</Lab>
        <Px size={v ? S.m : S.m} style={{marginTop: 16}}>{pp}</Px>
      </div>
      <Gain t={t} t0={w.gain} big={TU.needles?.[0]?.[1] ?? '—'}
        lines={[`NEEDLES EXACT AT ${TU.needles?.[0]?.[0].toUpperCase()} AND ${TU.needles?.[1]?.[0].toUpperCase()}`, 'ONLY 7 OF 25 LAYERS KEEP KV: 262K IS 1.1 GB']}
        vlines={[`NEEDLES EXACT AT ${TU.needles?.[0]?.[0].toUpperCase()}`, `AND ${TU.needles?.[1]?.[0].toUpperCase()}`, 'ONLY 7 OF 25 LAYERS KEEP KV:', '262K AT Q8_0 IS 1.1 GB']} />
    </Body>
  );
};

// ---------- 05 · limits ----------
export const LIMITS = (): [string, string, string][] => [
  ["KRAFTON'S LLAMA.CPP FORK", 'NEEDED', 'UPSTREAM HAS THE PREVIEW ONLY'],
  ['HUGGING FACE REPO', 'GATED', 'ACCESS ON REQUEST · APACHE-2.0'],
  ['FIRST TOKEN, 247K PROMPT', `${ff('ttft_247k_min')} MIN`, `PREFILL ${fmt(TU.prefill_247k)} TOK/S AT DEPTH`],
  [`${fmt(TU.decode, 1)} IS THE BEST RUN`, ff('busy'), 'REPEATS ON A BUSIER HOST'],
  ['DRIFT VS BF16', 'NOT MEASURED', 'NO REFERENCE FITS ON DISK'],
  ['KOREAN · TOOL CALLS', 'NOT MEASURED', 'ONE USER ONLY'],
];
const Limits: React.FC<SceneP> = ({t}) => {
  const l = tl.limits;
  const v = useV();
  return (
    <Body>
      <Hop size={S.l} style={rise(t, l.in)}>What it does not do</Hop>
      <div style={{display: 'grid', gridTemplateColumns: v ? 'minmax(0, 1fr)' : 'minmax(0, 1fr) minmax(0, 1fr)', columnGap: 64, rowGap: v ? 40 : 32, marginTop: 40}}>
        {LIMITS().map(([lab, big, sub], i) => (
          <div key={lab} style={{borderTop: `4px solid ${P.cobalt}`, paddingTop: 16, ...show(t, l.rows + i * 0.25)}}>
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
  ['./serve.sh', '262k, DFlash2 n 3'],
  ['RA_PROFILE=nospec ./serve.sh', 'no drafter'],
  ['RA_PROFILE=prompt ./serve.sh', 'ub 2048, long prompts'],
  ['RA_THINK=0 ./serve.sh', 'thinking off'],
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
          <div style={{...mono(v ? sz : 48), width: v ? undefined : 920}}><TypeOn text={c} t={t} t0={r.cmd + 0.2 + i * 0.15} rate={0.008} /></div>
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
          <div key={key} style={{display: 'grid', gridTemplateColumns: v ? '1fr' : '800px 1fr', rowGap: 8, padding: v ? '16px 0' : '10px 0', borderBottom: `2px solid ${P.faint}`, ...show(t, r.credits + i * 0.15)}}>
            <Lab>{key}</Lab>
            <Lab color={P.ink}>{val}</Lab>
          </div>
        ))}
      </div>
    </Body>
  );
};

// ---------- the dh card (same close as the Flint, Inkling, Qwen, Maxwell and Ternary Bonsai videos) ----------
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
const SCENES: [string, React.FC<SceneP>][] = [['hook', Hook], ['cache', Cache], ['draft', Draft], ['win', Win], ['limits', Limits], ['run', Run]];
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
export const RaLight: React.FC = () => <Launch theme="light" />;
export const RaDark: React.FC = () => <Launch theme="dark" />;
