import React from 'react';
import {AbsoluteFill, Img, staticFile, useCurrentFrame} from 'remotion';
import tlJson from './timeline.json';
import {
  Arr, CHIP, CREDITS, D, DER, Glyph, HOP, HW1, HW2, HW_WIDE, Hop, IMGS, LICENCE, LV, Lab, MODEL, MONO, Mark, P, Px, S, SIZE, ST, STATUS, TBD, TU, Tick,
  type Theme, TypeOn, URL, best, carry, cells, count, fmt, has, mono, on, pct, rise, setTheme, show, useFonts, useV, x2,
} from './kit';

// Nemotron-Labs-Image on a 3060, in the Maxwell / Inkling / Qwen family poster style.
//   01 the result · 02 the lever · 03 the images (two pages of four) · 04 limits · 05 run it · dh card.
// Every number comes from data.json (tools/prep.py checks each against runs/). Nulls print as a dash.
// The images are the committed seed-42 qualification images, shown whole (never cropped), with RESULTS.md's defect notes.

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
const CHAPTERS: [string, string][] = [['hook', 'THE RESULT'], ['lever', 'THE LEVER'], ['imgs1', 'THE IMAGES 1/2'], ['imgs2', 'THE IMAGES 2/2'], ['limits', 'LIMITS'], ['run', 'RUN IT']];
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
        {v ? <><Lab>{HW1}</Lab><Lab style={{marginTop: 8}}>{HW2}</Lab></> : <Lab>{HW_WIDE}</Lab>}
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
/** One committed image, whole and square, with a hairline frame. */
export const Pic: React.FC<{file: string; size: number; style?: React.CSSProperties}> = ({file, size, style}) => (
  <Img src={staticFile(file)} style={{width: size, height: size, display: 'block', outline: `2px solid ${P.ink}`, ...style}} />
);
export const IMG = (key: string) => IMGS.find((i) => i.key === key);

// ---------- 01 · the result ----------
const Hook: React.FC<SceneP> = ({t}) => {
  const h = tl.hook;
  const v = useV();
  const fox = IMG('fox');
  const nums = (
    <div style={{flexShrink: 0}}>
      <div style={rise(t, h.head)}>
        <Lab color={P.cobaltText}>{v ? `${SIZE} MOE · TEXT TO IMAGE` : `${SIZE} MOE · ${D.weights.file} ${fmt(D.weights.gb, 1)} GB`}</Lab>
        <Hop size={S.l} style={{marginTop: 24}}>{`${MODEL}\non a 12 GB RTX 3060`}</Hop>
      </div>
      <div style={{borderTop: `4px solid ${P.ink}`, marginTop: 40, paddingTop: 24, ...show(t, h.nums)}}>
        <Lab>{`SECONDS PER ${D.image.w}×${D.image.h} IMAGE${v ? '' : ' · STOCK → TUNED'}`}</Lab>
        <div style={{marginTop: 32}}>
          <Pair a={fmt(ST.wall, 1)} b={<span style={show(t, h.nums + 0.35)}>{count(TU.wall, t, h.nums + 0.35, 1, ST.wall ?? 0)}</span>} size={S.xl} t={t} t0={h.nums + 0.15} gap={32} />
        </div>
      </div>
      <Px size={S.x240} color={P.vermilion} style={{marginTop: 32, ...show(t, h.x)}}>{x2(DER.speedup_wall)}</Px>
      <div style={{display: 'flex', flexDirection: 'column', gap: 16, marginTop: 24, ...show(t, h.sec)}}>
        <Lab color={P.ink}>{`DECODE ${fmt(ST.decode, 1)} → ${fmt(TU.decode, 1)} TOK/S${v ? '' : ` · ${fmt(D.image.tokens)} TOKENS`}`}</Lab>
        <Lab color={P.ink}>{`CODES TO PIXELS: +${fmt(TU.decoder_s, 2)} S ON THE GPU`}</Lab>
      </div>
    </div>
  );
  const pic = fox && (
    <div style={{flexShrink: 0, width: v ? 600 : 640, ...show(t, h.img)}}>
      <Pic file={fox.file} size={v ? 600 : 640} />
      <Lab style={{marginTop: 16}}>{`${v ? 'FOX · ' : ''}SEED ${D.image.seed} · TUNED · ${fox.defect.split(';')[0].toUpperCase()}`}</Lab>
    </div>
  );
  return (
    <Body>
      {v ? <>{nums}<div style={{marginTop: 48}}>{pic}</div></> : (
        <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'center'}}>{nums}{pic}</div>
      )}
    </Body>
  );
};

// ---------- 02 · the lever ----------
export const LADDER = (): [string, string, number | null, number | null, string | null, boolean][] => [
  ['stock --fit', 'the card\'s line without -ngl', best(LV.cache_controls), null, null, false],
  ['+ MoE cache', `--cpu-moe --moe-cache-mib ${LV.cache_mib_tuning}`, LV.cache, best(LV.cache_controls), pct(DER.cache_gain_pct), true],
  ['+ sampling on the GPU', '--backend-sampling', LV.bs, best(LV.bs_controls), pct(DER.bs_gain_pct), false],
];
const Lever: React.FC<SceneP> = ({t}) => {
  const c = tl.lever;
  const v = useV();
  const rows = LADDER();
  const max = Math.max(...rows.map((r) => r[2] ?? 0));
  return (
    <Body>
      <Hop size={S.l} style={rise(t, c.in)}>{v ? 'Hot experts on the card,\nthe rest in RAM' : 'Hot experts on the card, the rest in RAM'}</Hop>
      <Lab color={P.ink} style={{marginTop: 24, whiteSpace: 'pre-wrap', lineHeight: '44px', ...show(t, c.in + 0.2)}}>
        {'THE WEIGHTS ARE TWICE THE CARD. LLAMA.CPP\'S MOE CACHE KEEPS THE EXPERTS THAT IMAGE TOKENS USE MOST ON THE GPU.'}
      </Lab>
      <Lab style={{marginTop: 24, ...show(t, c.in + 0.3)}}>{v ? 'DECODE TOK/S · MEDIAN OF 6' : 'DECODE TOK/S · TUNING SAMPLE, MEDIAN OF 6 · EACH AGAINST ITS OWN CONTROLS'}</Lab>
      <div style={{marginTop: 24, borderTop: `4px solid ${P.ink}`}}>
        {rows.map(([name, f, val, ctl, g, focal], i) => {
          const ti = c.rows + i * 0.4;
          const k = carry(t, ti + 0.1, 0.6);
          return (
            <div key={name} style={{padding: v ? '28px 0' : '18px 0', borderBottom: `2px solid ${P.faint}`, ...show(t, ti)}}>
              <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'flex-end'}}>
                <div>
                  <Lab color={i === 0 ? P.muted : P.ink}>{name.toUpperCase()}</Lab>
                  <div style={{...mono(v ? 25 : 32, P.cobaltText), marginTop: 12}}>{f}</div>
                </div>
                <div style={{display: 'flex', alignItems: 'flex-end', gap: 32}}>
                  {g && <Px size={S.l} color={focal ? P.vermilion : P.cobaltText} style={show(t, ti + 0.6)}>{g}</Px>}
                  <Px size={S.l} color={i === 0 ? P.muted : P.ink}>{count(val, t, ti + 0.1, 1, 0, 0.6)}</Px>
                </div>
              </div>
              <div style={{marginTop: 12}}><HBar value={val} max={max} k={k} h={v ? 48 : 32} color={i === 0 ? P.muted : P.cobalt} /></div>
              {ctl !== null && i === 2 && <Lab style={{marginTop: 8}}>{`ITS OWN CONTROLS: ${fmt(ctl, 1)}`}</Lab>}
            </div>
          );
        })}
      </div>
    </Body>
  );
};

// ---------- 03 · the images ----------
const Images: React.FC<SceneP & {page: 0 | 1}> = ({t, page}) => {
  const c = page === 0 ? tl.imgs1 : tl.imgs2;
  const v = useV();
  const list = IMGS.slice(page * 4, page * 4 + 4);
  const size = v ? 480 : 440;
  return (
    <Body>
      <Lab color={P.ink} style={{...rise(t, c.in), lineHeight: '44px'}}>{v ? `SEED ${D.image.seed} · TUNED DEFAULT\nALL 8 PROMPTS · NO CHERRY-PICKING` : `SEED ${D.image.seed} · TUNED DEFAULT · ALL 8 PROMPTS · NO CHERRY-PICKING · ${D.image.w}×${D.image.h}`}</Lab>
      <div style={{display: 'grid', gridTemplateColumns: `repeat(${v ? 2 : 4}, ${size}px)`, justifyContent: 'space-between', rowGap: 40, marginTop: 32}}>
        {list.map((im, i) => {
          const bad = im.key === 'sign';
          return (
            <div key={im.key} style={show(t, c.rows + i * 0.15)}>
              <Pic file={im.file} size={size} />
              <div style={{borderTop: `4px solid ${bad ? P.vermilion : P.rule}`, marginTop: 16, paddingTop: 12}}>
                <Lab color={P.muted}>{im.key.toUpperCase()}</Lab>
                <div style={{...mono(25, P.ink), lineHeight: '32px', whiteSpace: 'pre-wrap', marginTop: 8, width: size}}>{im.defect}</div>
              </div>
            </div>
          );
        })}
      </div>
    </Body>
  );
};
const Images1: React.FC<SceneP> = ({t}) => <Images t={t} page={0} />;
const Images2: React.FC<SceneP> = ({t}) => <Images t={t} page={1} />;

// ---------- 04 · limits ----------
export const LIMITS = (): [string, React.ReactNode, string][] => [
  ['MODEL CARD LINE', 'NO LOAD', `${D.card_line.flags.toUpperCase()} · ASKS ${fmt(D.card_line.mib)} MIB`],
  ['SAME SEED', 'NEW IMAGE', 'STOCK AND TUNED DIFFER'],
  ['DRIFT VS BF16', 'NOT MEASURED', 'NO BF16 RUN FITS HERE'],
  ['TEXT IN IMAGES', <span key="s">{'BREAD '}<span style={{background: P.vermilion, color: P.ink, padding: '0 8px'}}>AD</span></span>, 'ASKED: FRESH BREAD DAILY'],
];
const Limits: React.FC<SceneP> = ({t}) => {
  const l = tl.limits;
  const v = useV();
  return (
    <Body>
      <Hop size={S.l} style={rise(t, l.in)}>What it does not do</Hop>
      <div style={{display: 'grid', gridTemplateColumns: v ? '1fr' : '1fr 1fr', columnGap: 64, rowGap: 40, marginTop: 40}}>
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

// ---------- 05 · run it ----------
const CMD: [string, string][] = [
  ['./generate.sh "a red fox in snow"', 'one image'],
  ['./generate.sh -n 4 "..."', '4 seeds, one start'],
  ['NL_PROFILE=stock ./serve.sh', 'the baseline'],
];
const Run: React.FC<SceneP> = ({t}) => {
  const r = tl.run;
  const v = useV();
  const k = carry(t, r.cmd, 0.5);
  const box = (
    <div style={{background: P.sheet, outline: `2px solid ${P.ink}`, padding: v ? '20px 24px' : '24px 32px', clipPath: k >= 1 ? 'none' : `inset(-4px ${(1 - k) * 100}% -4px -4px)`}}>
      {CMD.map(([c, note], i) => (
        <div key={i} style={{display: 'flex', flexDirection: v ? 'column' : 'row', marginBottom: i < CMD.length - 1 ? (v ? 16 : 8) : 0}}>
          <div style={{...mono(v ? 32 : 48), width: v ? undefined : 1160}}><TypeOn text={c} t={t} t0={r.cmd + 0.2 + i * 0.15} rate={0.008} /></div>
          <div style={{...mono(v ? 32 : 48, P.muted), ...show(t, r.cmd + 0.5 + i * 0.15)}}>{`# ${note}`}</div>
        </div>
      ))}
    </div>
  );
  return (
    <Body>
      <Px size={S.l} color={P.cobaltText} style={{whiteSpace: 'pre', lineHeight: '88px', ...show(t, r.cmd + 0.6)}}>{v ? 'github.com/\ndavidghatley/\n3060-recipes' : URL}</Px>
      <div style={{marginTop: 32}}>{box}</div>
      <div style={{marginTop: 40, borderTop: `2px solid ${P.ink}`}}>
        {CREDITS.map(([key, val], i) => (
          <div key={key} style={{display: 'grid', gridTemplateColumns: v ? '1fr' : '460px 1fr', rowGap: 8, padding: v ? '20px 0' : '12px 0', borderBottom: `2px solid ${P.faint}`, ...show(t, r.credits + i * 0.15)}}>
            <Lab>{key}</Lab>
            <Lab color={P.ink}>{val}</Lab>
          </div>
        ))}
      </div>
      <Lab color={P.ink} style={{marginTop: 24, whiteSpace: v ? 'pre' : undefined, lineHeight: '44px', ...show(t, r.credits + 0.7)}}>{v ? LICENCE.replace(' · ', '\n') : LICENCE}</Lab>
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
const SCENES: [string, React.FC<SceneP>][] = [['hook', Hook], ['lever', Lever], ['imgs1', Images1], ['imgs2', Images2], ['limits', Limits], ['run', Run]];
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
export const NliLight: React.FC = () => <Launch theme="light" />;
export const NliDark: React.FC = () => <Launch theme="dark" />;
export {TBD};
