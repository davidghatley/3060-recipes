import React from 'react';
import {AbsoluteFill, useCurrentFrame} from 'remotion';
import tlJson from './timeline.json';
import {
  Arr, CHIP, CREDITS, D, FA, Glyph, HOP, HW1, HW2, Hop, Lab, MODEL, MONO, MT, Mark, NS, P, Px, S, SH, SIZE, ST, STATUS, TU, Tick, type Theme,
  TypeOn, URL, carry, cells, count, ff, fmt, kctx, mono, on, rise, setTheme, show, useFonts, useV,
} from './kit';

// Qwen4-35B-A3B on a 3060, in the Raon-1-mini / Ternary Bonsai / Maxwell family poster style
// (adapted from ../../raon-1-mini/promo/src/Plates.tsx).
//   01 the result · 02 the guide command · 03 cache misses on the CPU · 04 the MTP drafter · 05 depth · 06 limits
//   · 07 run it · dh card.
// Every number comes from data.json (tools/prep.py checks each against runs/ and RESULTS.md). Nulls print as a dash.

/* eslint-disable @typescript-eslint/no-explicit-any */
const tl = tlJson as any;
export const FPS: number = tl.fps;
export const FRAMES = Math.round(tl.total * tl.fps);
export type SceneP = {t: number};
const fa = (k: string, dp = 0) => fmt(FA[k], dp);
const WEIGHTS = `${String(D.weights.file).toUpperCase()} ${fmt(D.weights.gb, 1)} GB`;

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
const CHAPTERS: [string, string][] = [['hook', 'THE RESULT'], ['guide', 'GUIDE COMMAND'], ['share', 'CACHE MISSES'], ['mtp', 'MTP DRAFTER'], ['depth', 'DEPTH'], ['limits', 'LIMITS'], ['run', 'RUN IT']];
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
/** The plate's one vermilion figure (or, with `stamp`, ink on a vermilion field: a figure with a space in it stays one mark) with up to a few caps lines beside (16:9) or under (9:16) it. */
const Gain: React.FC<{t: number; t0: number; big: string; lines: string[]; vlines?: string[]; mt?: number; stamp?: boolean}> = ({t, t0, big, lines, vlines, mt, stamp}) => {
  const v = useV();
  return (
    <div style={{display: 'flex', flexDirection: v ? 'column' : 'row', alignItems: v ? 'flex-start' : 'flex-end', gap: v ? 16 : 40, marginTop: mt ?? (v ? 48 : 24), ...show(t, t0)}}>
      {stamp
        ? <div style={{background: P.vermilion, padding: '12px 24px'}}><Px size={S.xl} color={P.onSun}>{big}</Px></div>
        : <Px size={S.xl} color={P.vermilion}>{big}</Px>}
      <div style={{marginBottom: v ? 0 : 12}}>
        {(v && vlines ? vlines : lines).map((x, i) => <Lab key={i} color={P.ink} style={{marginTop: i ? 8 : 0}}>{x}</Lab>)}
      </div>
    </div>
  );
};
/** Bar rows: a words-only name, the flag in mono, a bar on a shared scale and the value (a number counts up; a string is shown as it is). */
type BarRow = [string, string, number | string | null, boolean];
const Bars: React.FC<{t: number; t0: number; rows: BarRow[]; max: number; step?: number; nameW?: number; flagW?: number; valW?: number}> = ({t, t0, rows, max, step = 0.25, nameW = 440, flagW = 580, valW = 260}) => {
  const v = useV();
  return (
    <div style={{marginTop: 24, borderTop: `4px solid ${P.ink}`}}>
      {rows.map(([name, f, val, win], i) => {
        const ti = t0 + i * step;
        const isNum = typeof val === 'number' || val === null;
        const num = isNum ? count(val as number | null, t, ti + 0.1, 1, 0, 0.5) : (val as string);
        const bar = <HBar value={isNum ? (val as number | null) : 0} max={max} k={carry(t, ti + 0.1, 0.5)} h={v ? 48 : 40} color={win ? P.cobalt : P.muted} />;
        return v ? (
          <div key={name} style={{padding: '36px 0', borderBottom: `2px solid ${P.faint}`, ...show(t, ti)}}>
            <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'flex-end'}}>
              <div>
                <Tick color={win ? P.ink : P.muted}>{name}</Tick>
                <div style={{...mono(32, P.cobaltText), marginTop: 8}}>{f}</div>
              </div>
              <Px size={S.l} color={win ? P.ink : P.muted}>{num}</Px>
            </div>
            {isNum && <div style={{marginTop: 16}}>{bar}</div>}
          </div>
        ) : (
          <div key={name} style={{display: 'grid', gridTemplateColumns: `${nameW}px ${flagW}px 1fr ${valW}px`, columnGap: 32, alignItems: 'center', height: 104, borderBottom: `2px solid ${P.faint}`, ...show(t, ti)}}>
            <Tick color={win ? P.ink : P.muted}>{name}</Tick>
            <div style={mono(32, P.cobaltText)}>{f}</div>
            {isNum ? bar : <div />}
            <Px size={isNum ? S.l : S.m} color={win ? P.ink : P.muted} style={{textAlign: 'right'}}>{num}</Px>
          </div>
        );
      })}
    </div>
  );
};

// ---------- 01 · the result ----------
const Hook: React.FC<SceneP> = ({t}) => {
  const h = tl.hook;
  const v = useV();
  const big = S.x240;
  const sec = v ? S.l : S.m;
  const nruns = TU.runs ? TU.runs.length : '—';
  return (
    <Body>
      <div style={rise(t, h.head)}>
        <Lab color={P.cobaltText}>{v ? `${SIZE} · ${kctx(TU.ctx)} CTX` : `${SIZE} · ${WEIGHTS} · EXPERTS IN RAM · ${kctx(TU.ctx)} CTX`}</Lab>
        <Hop size={S.l} style={{marginTop: 24}}>{v ? `${MODEL}\non a 12 GB RTX 3060` : `${MODEL} on a 12 GB RTX 3060`}</Hop>
      </div>
      <div style={{borderTop: `4px solid ${P.ink}`, marginTop: v ? 48 : 32, paddingTop: 24, ...show(t, h.nums)}}>
        <Lab>{v ? 'DECODE TOK/S · STOCK → TUNED' : 'DECODE · TOK/S · STOCK --FIT → CACHE MISSES ON THE CPU + MTP DRAFTER'}</Lab>
        <div style={{display: 'flex', alignItems: 'flex-start', gap: v ? 40 : 56, marginTop: 32, flexWrap: v ? 'wrap' : 'nowrap', rowGap: 32}}>
          <Px size={big} color={P.muted}>{fmt(ST.decode, 1)}</Px>
          <Arr size={big} t={t} t0={h.nums + 0.15} />
          {v && <div style={{flexBasis: '100%', height: 0}} />}
          <Px size={big} style={show(t, h.nums + 0.35)}>{count(TU.decode, t, h.nums + 0.35, 1, ST.decode ?? 0)}</Px>
        </div>
        <div style={{marginTop: 16, ...show(t, h.x)}}>
          <Lab>{`MEDIAN OF ${nruns} RUNS · ${ff('runs')}`}</Lab>
        </div>
      </div>
      <div style={{display: 'flex', flexDirection: v ? 'column' : 'row', alignItems: 'flex-start', gap: v ? 40 : 96, marginTop: v ? 48 : 24}}>
        <Px size={big} color={P.vermilion} style={show(t, h.x)}>{ff('x_dec')}</Px>
        <div style={{display: 'flex', flexDirection: 'column', gap: v ? 40 : 24}}>
          <div style={{borderTop: `2px solid ${P.rule}`, paddingTop: 16, ...show(t, h.sec)}}>
            <Lab>{`AT 32K · ${ff('x_32k')}`}</Lab>
            <div style={{marginTop: 16}}><Pair a={fmt(ST.decode_32k, 1)} b={fmt(TU.decode_32k, 1)} size={sec} t={t} t0={h.sec + 0.1} /></div>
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

// ---------- 02 · the guide command ----------
const Guide: React.FC<SceneP> = ({t}) => {
  const g = tl.guide;
  const v = useV();
  const rows: BarRow[] = [
    ['guide command', '-ot per_layer_token_embd=CPU', 'NO LOAD', false],
    ['without the -ot', '--fit picks the window', `${fa('fit_ctx').replace(',', '')} CTX`, false],
    ['stock baseline', `--fit -c ${TU.ctx}`, ST.decode, false],
    ['this recipe', `--cpu-moe --moe-cache-mib ${TU.cache_mib}`, TU.decode, true],
  ];
  return (
    <Body>
      <Hop size={S.l} style={rise(t, g.in)}>{v ? 'The guide command\ndoes not load\non 12 GB' : 'The guide command does not load on 12 GB'}</Hop>
      <Lab style={{marginTop: 20, ...show(t, g.in + 0.2)}}>{v ? "UNSLOTH'S GUIDE LINE · TOK/S" : "UNSLOTH'S GUIDE LINE ON STOCK LLAMA.CPP · DECODE TOK/S WHERE IT LOADS"}</Lab>
      <Bars t={t} t0={g.rows} rows={rows} max={TU.decode ?? 1} step={0.2} nameW={400} flagW={700} valW={300} />
      <Gain t={t} t0={g.gain} big={`${fa('guide_alloc_gb', 1)} GB`}
        stamp
        lines={['ITS -OT SWITCHES --FIT OFF: EVERY LAYER', 'GOES TO THE CARD AND THE ALLOCATION FAILS']}
        vlines={['ITS -OT SWITCHES --FIT OFF:', 'EVERY LAYER GOES TO THE CARD', 'AND THE ALLOCATION FAILS']} />
    </Body>
  );
};

// ---------- 03 · cache misses on the CPU ----------
const Share: React.FC<SceneP> = ({t}) => {
  const s = tl.share;
  const v = useV();
  const rows: BarRow[] = [
    ['every miss uploaded', `--moe-cache-mib ${fa('share_cache_mib').replace(',', '')}`, SH.control, false],
    ['half on the CPU', '--moe-cache-cpu-share 0.50', SH.s50, false],
    ['nearly all on the CPU', `--moe-cache-cpu-share ${TU.cpu_share}`, SH.s95, true],
    ['no uploads at all', '--moe-cache-cpu-share 1.0', SH.s100, false],
  ];
  return (
    <Body>
      <Hop size={S.l} style={rise(t, s.in)}>{v ? 'Cache misses run\non the CPU' : 'Cache misses run on the CPU, not uploaded'}</Hop>
      <Lab style={{marginTop: 20, ...show(t, s.in + 0.2)}}>{v ? 'DECODE TOK/S · NO DRAFTER' : `DECODE TOK/S · EMPTY CONTEXT · ${fa('share_cache_mib').replace(',', '')} MIB CACHE · Q8_0 KV · NO DRAFTER`}</Lab>
      <Bars t={t} t0={s.rows} rows={rows} max={SH.s95 ?? 1} />
      <Gain t={t} t0={s.gain} big={ff('share_gain')}
        lines={[`${fmt(SH.control, 1)} → ${fmt(SH.s95, 1)} · AGAINST EVERY MISS UPLOADED`, 'WITH NO UPLOADS THE CACHE NEVER FOLLOWS THE PROMPT']}
        vlines={[`${fmt(SH.control, 1)} → ${fmt(SH.s95, 1)}`, 'AGAINST EVERY MISS UPLOADED', 'WITH NO UPLOADS THE CACHE', 'NEVER FOLLOWS THE PROMPT']} />
    </Body>
  );
};

// ---------- 04 · the MTP drafter ----------
const Mtp: React.FC<SceneP> = ({t}) => {
  const m = tl.mtp;
  const v = useV();
  const rows: BarRow[] = [
    ['no drafter', 'QW_PROFILE=nospec', MT.control, false],
    ['one draft token', '--spec-draft-n-max 1', MT.n1, false],
    ['two draft tokens', `--spec-draft-n-max ${TU.draft_n}`, MT.n2, true],
    ['three draft tokens', '--spec-draft-n-max 3', MT.n3, false],
  ];
  return (
    <Body>
      <Hop size={S.l} style={rise(t, m.in)}>{v ? 'The built-in\nMTP drafter,\n2 tokens ahead' : 'The built-in MTP drafter, 2 tokens ahead'}</Hop>
      <Lab style={{marginTop: 20, ...show(t, m.in + 0.2)}}>{v ? 'DECODE TOK/S · --SPEC-TYPE DRAFT-MTP' : `DECODE TOK/S · EMPTY CONTEXT · --SPEC-TYPE DRAFT-MTP · ${TU.cache_mib} MIB CACHE`}</Lab>
      <Bars t={t} t0={m.rows} rows={rows} max={MT.n2 ?? 1} />
      <Gain t={t} t0={m.gain} big={ff('mtp_gain')}
        lines={[`${fmt(MT.control, 1)} → ${fmt(MT.n2, 1)} · PREFILL 8K ${fmt(MT.control_pp)} → ${fmt(MT.n2_pp)}, ${ff('mtp_pp')}`, `NOSPEC PROFILE, NO DRAFTER: PREFILL ${fmt(NS.prefill_8k)}`]}
        vlines={[`${fmt(MT.control, 1)} → ${fmt(MT.n2, 1)}`, `PREFILL 8K ${fmt(MT.control_pp)} → ${fmt(MT.n2_pp)}, ${ff('mtp_pp')}`, `NOSPEC PROFILE: PREFILL ${fmt(NS.prefill_8k)}`]} />
    </Body>
  );
};

// ---------- 05 · depth ----------
const Depth: React.FC<SceneP> = ({t}) => {
  const d = tl.depth;
  const v = useV();
  const rows: [string, number | null][] = [['empty context', TU.decode], ['at 32k', TU.decode_32k], ['at 120k', TU.decode_120k]];
  const max = TU.decode ?? 1;
  const pp = `${fmt(TU.prefill_8k)} / ${fmt(TU.prefill_32k)} / ${fmt(TU.prefill_64k)} / ${fmt(TU.prefill_124k)}`;
  const n = TU.needles;
  return (
    <Body>
      <Hop size={S.l} style={rise(t, d.in)}>{v ? 'Speed holds deep\nin the window' : 'Speed holds deep in the window'}</Hop>
      <Lab style={{marginTop: 20, ...show(t, d.in + 0.2)}}>{v ? `DECODE TOK/S BY DEPTH · ${kctx(TU.ctx)} CTX` : `DECODE TOK/S BY DEPTH · DEFAULT PROFILE · ${kctx(TU.ctx)} WINDOW`}</Lab>
      <div style={{marginTop: 24, borderTop: `4px solid ${P.ink}`}}>
        {rows.map(([name, val], i) => {
          const ti = d.rows + i * 0.2;
          return (
            <div key={name} style={{padding: v ? '24px 0' : '12px 0', borderBottom: `2px solid ${P.faint}`, ...show(t, ti)}}>
              <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'flex-end'}}>
                <Tick color={i ? P.muted : P.ink}>{name}</Tick>
                <Px size={v ? S.l : S.m}>{count(val, t, ti + 0.1, 1, 0, 0.5)}</Px>
              </div>
              <div style={{marginTop: 12}}><HBar value={val} max={max} k={carry(t, ti + 0.1, 0.5)} h={v ? 40 : 24} color={P.cobalt} /></div>
            </div>
          );
        })}
      </div>
      <div style={{marginTop: 24, ...show(t, d.rows + 0.7)}}>
        <Lab>{v ? 'PREFILL · 8K / 32K / 64.4K / 124.5K' : 'PREFILL TOK/S · 8K / 32K / 64.4K / 124.5K PROMPT'}</Lab>
        <Px size={S.m} style={{marginTop: 16}}>{pp}</Px>
      </div>
      <Gain t={t} t0={d.gain} big={n?.[0]?.[1] ?? '—'}
        lines={[`NEEDLES EXACT AT ${n?.[0]?.[0].toUpperCase()} AND ${n?.[1]?.[0].toUpperCase()}`, `THE SPARSE ATTENTION READS ${fa('selected_tokens').replace(',', '')} SELECTED TOKENS`]}
        vlines={[`NEEDLES EXACT AT ${n?.[0]?.[0].toUpperCase()}`, `AND ${n?.[1]?.[0].toUpperCase()}`, 'THE SPARSE ATTENTION READS', `${fa('selected_tokens').replace(',', '')} SELECTED TOKENS`]} />
    </Body>
  );
};

// ---------- 06 · limits ----------
export const LIMITS = (): [string, string, string][] => [
  ['THE 1M WINDOW', 'DOES NOT FIT', `KV ${fa('kv_kb_per_token', 1)} KB PER TOKEN: ${fa('full_window_gb', 1)} GB`],
  ['MTP DRAFTER, PREFILL', ff('mtp_pp'), `NOSPEC PROFILE: ${fmt(NS.prefill_8k)} AT 8K`],
  [`${fmt(TU.decode, 1)} IS A MEDIAN`, ff('range'), `${TU.runs ? TU.runs.length : '—'} RUNS OF THE DEFAULT`],
  ['FIRST TOKEN, 124.5K PROMPT', `${ff('ttft_124k_min')} MIN`, `PREFILL ${fmt(TU.prefill_124k)} TOK/S AT DEPTH`],
  ['THE DESKTOP HELD', `${fa('desktop_gb', 1)} GB`, 'OF THE CARD DURING THE RUNS'],
  ['DRIFT · VISION · TOOL CALLS', 'NOT MEASURED', 'ONE USER ONLY'],
];
const Limits: React.FC<SceneP> = ({t}) => {
  const l = tl.limits;
  const v = useV();
  return (
    <Body>
      <Hop size={S.l} style={rise(t, l.in)}>What it does not do</Hop>
      <div style={{display: 'grid', gridTemplateColumns: v ? 'minmax(0, 1fr)' : 'minmax(0, 1fr) minmax(0, 1fr)', columnGap: 64, rowGap: v ? 40 : 32, marginTop: 40}}>
        {LIMITS().map(([lab, big, sub], i) => (
          <div key={lab} style={{borderTop: `4px solid ${P.cobalt}`, paddingTop: 16, ...show(t, l.rows + i * 0.15)}}>
            <Lab color={P.ink}>{lab}</Lab>
            <Px size={S.l} style={{marginTop: 16}}>{big}</Px>
            <Lab style={{marginTop: 16}}>{sub}</Lab>
          </div>
        ))}
      </div>
    </Body>
  );
};

// ---------- 07 · run it ----------
const CMD = (): [string, string][] => [
  ['./serve.sh', `${kctx(TU.ctx).toLowerCase()}, MTP ${TU.draft_n} tokens`],
  ['QW_PROFILE=nospec ./serve.sh', 'no drafter, faster prefill'],
  ['QW_MMPROJ=1 ./serve.sh', 'vision, not measured'],
];
const Run: React.FC<SceneP> = ({t}) => {
  const r = tl.run;
  const v = useV();
  const k = carry(t, r.cmd, 0.4);
  const sz = 32;
  const cmd = CMD();
  const box = (
    <div style={{background: P.sheet, outline: `2px solid ${P.ink}`, padding: v ? '20px 24px' : '20px 32px', clipPath: k >= 1 ? 'none' : `inset(-4px ${(1 - k) * 100}% -4px -4px)`}}>
      {cmd.map(([c, note], i) => (
        <div key={i} style={{display: 'flex', flexDirection: v ? 'column' : 'row', marginBottom: i < cmd.length - 1 ? (v ? 16 : 4) : 0}}>
          <div style={{...mono(v ? sz : 48), width: v ? undefined : 920}}><TypeOn text={c} t={t} t0={r.cmd + 0.15 + i * 0.1} rate={0.008} /></div>
          <div style={{...mono(v ? sz : 48, P.muted), ...show(t, r.cmd + 0.4 + i * 0.1)}}>{`# ${note}`}</div>
        </div>
      ))}
    </div>
  );
  return (
    <Body>
      <Px size={S.l} color={P.cobaltText} style={{whiteSpace: 'pre', lineHeight: '88px', ...show(t, r.cmd + 0.5)}}>{v ? 'github.com/\ndavidghatley/\n3060-recipes' : URL}</Px>
      <div style={{marginTop: 24}}>{box}</div>
      <div style={{marginTop: 32, borderTop: `2px solid ${P.ink}`}}>
        {CREDITS.map(([key, val], i) => (
          <div key={key} style={{display: 'grid', gridTemplateColumns: v ? '1fr' : '800px 1fr', rowGap: 8, padding: v ? '16px 0' : '10px 0', borderBottom: `2px solid ${P.faint}`, ...show(t, r.credits + i * 0.12)}}>
            <Lab>{key}</Lab>
            <Lab color={P.ink}>{val}</Lab>
          </div>
        ))}
      </div>
    </Body>
  );
};

// ---------- the dh card (same close as the Flint, Inkling, Qwen, Maxwell, Ternary Bonsai and Raon videos) ----------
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
const SCENES: [string, React.FC<SceneP>][] = [['hook', Hook], ['guide', Guide], ['share', Share], ['mtp', Mtp], ['depth', Depth], ['limits', Limits], ['run', Run]];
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
export const QwLight: React.FC = () => <Launch theme="light" />;
export const QwDark: React.FC = () => <Launch theme="dark" />;
