"""../promo-data.json -> src/data.json, and copy.md -> out/copy-filled.md.   Run:  python3 -I tools/prep.py

promo-data.json holds the headline numbers from RESULTS.md. Each one names where it was measured, and this script
reads that source and refuses to call the set "measured" if any value is missing or differs:
  speed      [value, label, case]  -> runs/ledger.jsonl (decode_tps; prefill_tps for pp-* and needle-* cases)
  needles    [ctx, label, case]    -> runs/ledger.jsonl ('found', and prompt_n must round to ctx)
  codeeval   label                 -> runs/codeeval-<label>.json (passed / n)
  text       statement             -> RESULTS.md (word for word; keys starting readme_ -> README.md)
  settings   ctx, cache, share, n  -> must appear in the README flag lines (text.readme_flags_*)
Derived numbers (the medians of the three default runs, speed-ups, gains over their controls, the first-token time at
124.5k) are computed here, never typed, and compared with the rounded figures RESULTS.md / README.md state. Derived
values are also written pre-formatted (rounded half up from the decimal string) so the stills and the copy print the
same digits. A missing value stays null: the stills print a dash and their headers say DRAFT.
Adapted from ../../raon-1-mini/promo/tools/prep.py.
"""
import json, os, re, statistics, sys
from decimal import Decimal, ROUND_HALF_UP

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REC = os.path.dirname(HERE)
RUNS = os.path.join(REC, 'runs')
P = json.load(open(os.path.join(REC, 'promo-data.json')))
DST = os.path.join(HERE, 'src', 'data.json')

problems, checked = [], []
ledger, dup = {}, set()
for line in open(os.path.join(RUNS, 'ledger.jsonl')):
    d = json.loads(line)
    k = (d['label'], d['case'])
    if k in ledger and (d['case'].endswith('-med') or d['case'].startswith('needle-')):
        dup.add(k)
    ledger.setdefault(k, d)


def r(v, q='0.1'):
    """round half up from the decimal string, as RESULTS.md does."""
    return '—' if v is None else str(Decimal(repr(round(v, 6))).quantize(Decimal(q), ROUND_HALF_UP))


def m(ref):
    if ref is None:
        problems.append('missing value')
        return None
    v, label, case = ref
    what = 'prefill_tps' if case.startswith(('pp-', 'needle-')) else 'decode_tps'
    row = ledger.get((label, case))
    if row is None:
        problems.append(f'{label} {case}: not in ledger')
        return None
    if (label, case) in dup:
        problems.append(f'{label} {case}: more than one row in the ledger')
    got = row.get(what)
    if got is None or abs(got - v) > 0.005:
        problems.append(f'{label} {case}: promo-data says {v}, ledger says {got}')
    checked.append(f'{label}/{case}/{what}')
    return v


def needle(ref):
    ctx, label, case = ref
    row = ledger.get((label, case)) or {}
    found = row.get('found')
    if found is None:
        problems.append(f'needle {label} {case}: not in ledger')
    elif r(row.get('prompt_n', 0) / 1000) + 'k' != ctx:
        problems.append(f'needle {label} {case}: prompt_n {row.get("prompt_n")} is not {ctx}')
    checked.append(f'{label}/{case}/found')
    return [ctx, found, row.get('prompt_n')]


def codeeval(label):
    p = os.path.join(RUNS, f'codeeval-{label}.json')
    if not os.path.exists(p):
        problems.append(f'codeeval {label}: no file')
        return None
    checked.append(f'codeeval/{label}')
    c = json.load(open(p))
    return [c['passed'], c['n']]


ok = lambda xs: xs and all(x is not None for x in xs)
mean = lambda xs: sum(xs) / len(xs) if ok(xs) else None
best = lambda xs: max(xs) if ok(xs) else None
med = lambda xs: statistics.median(xs) if ok(xs) else None

ST = P['stock']
stock = {k: m(ST[k]) for k in ('decode', 'prefill_8k', 'decode_32k', 'prefill_32k')}
T = P['tuned']
runs_dec = [m(x['decode']) for x in T['runs']]
runs_pp = [m(x['prefill_8k']) for x in T['runs']]
tuned = {'decode': med(runs_dec), 'prefill_8k': med(runs_pp), 'runs': sorted(runs_dec) if ok(runs_dec) else None,
         'runs_pp': runs_pp}
tuned.update({k: m(T[k]) for k in ('decode_32k', 'decode_120k', 'prefill_32k', 'prefill_64k', 'prefill_124k')})
tuned.update(needles=[needle(n) for n in T['needles']], codeeval_on=codeeval(T['codeeval_on']),
             codeeval_off=codeeval(T['codeeval_off']), ctx=T['ctx'], cache_mib=T['cache_mib'],
             cpu_share=T['cpu_share'], draft_n=T['draft_n'])
n124 = tuned['needles'][1][2]
tuned['ttft_124k'] = n124 / tuned['prefill_124k'] if n124 and tuned['prefill_124k'] else None
checked.append('q11-deep32k-needles/needle-124k/prompt_n')
NS = P['nospec']
nospec = {k: m(NS[k]) for k in ('decode', 'prefill_8k', 'prefill_32k')}
C = P['cache']
cache = {'q8': m(C['q8']), 'control': best([m(c) for c in C['controls']])}
SH = P['share']
share = {'s95': m(SH['s95']), 'control': best([m(c) for c in SH['controls']]), 's50': m(SH['s50']), 's100': m(SH['s100'])}
MT = P['mtp']
mtp = {'n2': m(MT['n2']), 'n2_pp': m(MT['n2_pp']), 'control': best([m(c) for c in MT['controls']]),
       'control_pp': mean([m(c) for c in MT['controls_pp']]), 'n1': m(MT['n1']), 'n3': m(MT['n3'])}

ws = lambda s: re.sub(r'\s+', ' ', s)   # line wraps in the markdown do not count
results_md = ws(open(os.path.join(REC, 'RESULTS.md')).read())
readme_md = ws(open(os.path.join(REC, 'README.md')).read())
for k, s in P['text'].items():
    if k.startswith('_'):
        continue
    if ws(s) not in (readme_md if k.startswith('readme_') else results_md):
        problems.append(f'text {k}: not found word for word')
    checked.append(f'text/{k}')

# the flags the stills print are the README's four lines, and the settings named on the stills must be in them
flag_lines = [P['text'].get(f'readme_flags_{i}', '') for i in (1, 2, 3, 4)]
flags = ' '.join(flag_lines).split()
for want in (f"--moe-cache-mib {T['cache_mib']}", f"--moe-cache-cpu-share {T['cpu_share']}", f"-c {T['ctx']}",
             f"--spec-draft-n-max {T['draft_n']}"):
    if want not in ' '.join(flags):
        problems.append(f'setting "{want}" is not in the README flag lines')
    checked.append(f'flags/{want}')
for want in (P['engine']['commit'], P['weights']['file'], f"{P['weights']['gb']} GB", f"{P['weights']['table_gb']} GB"):
    if want not in results_md + readme_md:
        problems.append(f'"{want}" is not in RESULTS.md / README.md')
    checked.append(f'fact/{want}')

# numbers the plates print that are not speed rows: each must sit inside its RESULTS.md sentence
FA = P['facts']
FACTS = {
    'guide_alloc_gb': 'so every layer goes to the card and the {} GB allocation fails',
    'fit_ctx': 'but it picks a {}-token window',
    'share_cache_mib': '| 5 | cache {} (headroom) |',
    'selected_tokens': 'The sparse attention reads {} selected tokens',
    'kv_kb_per_token': 'KV is {} KB per token at q8_0',
    'full_window_gb': 'so 1,048,576 tokens need {} GB',
    'desktop_gb': '{} GB of it held by the desktop during these runs',
}
for k, tpl in FACTS.items():
    if tpl.format(FA.get(k)) not in results_md:
        problems.append(f'fact {k}: "{tpl.format(FA.get(k))}" is not in RESULTS.md')
    checked.append(f'fact/{k}')
for k in FA:
    if not k.startswith('_') and k not in FACTS:
        problems.append(f'fact {k}: no check for it')

pc = lambda a, b: (a / b - 1) * 100 if a is not None and b else None
div = lambda a, b: a / b if a is not None and b else None
derived = {
    'decode_median': tuned['decode'], 'prefill_median': tuned['prefill_8k'],
    'decode_lo': min(runs_dec) if ok(runs_dec) else None, 'decode_hi': max(runs_dec) if ok(runs_dec) else None,
    'speedup_decode': div(tuned['decode'], stock['decode']),
    'speedup_32k': div(tuned['decode_32k'], stock['decode_32k']),
    'speedup_pp': div(tuned['prefill_8k'], stock['prefill_8k']),
    'speedup_pp_nospec': div(nospec['prefill_8k'], stock['prefill_8k']),
    'cache_gain_pct': pc(cache['q8'], cache['control']),
    'share_gain_pct': pc(share['s95'], share['control']),
    'mtp_gain_pct': pc(mtp['n2'], mtp['control']),
    'mtp_pp_pct': pc(mtp['n2_pp'], mtp['control_pp']),
    'ttft_124k_s': tuned['ttft_124k'],
    'ttft_124k_min': div(tuned['ttft_124k'], 60),
}
rm = P['results_md']
dp = {'speedup_decode': '0.01', 'speedup_32k': '0.01', 'speedup_pp': '0.01', 'speedup_pp_nospec': '0.01',
      'decode_median': '0.1', 'prefill_median': '0.1', 'decode_lo': '0.1', 'decode_hi': '0.1', 'ttft_124k_min': '0.1'}
for k, want in rm.items():
    if k.startswith('_'):
        continue
    if derived.get(k) is None:
        problems.append(f'derived {k}: no value')
        continue
    got = Decimal(r(derived[k], dp.get(k, '1')))
    if got != Decimal(str(want)):
        problems.append(f'derived {k}: {derived[k]:.4f} -> {got} vs RESULTS.md {want}')
    checked.append(f'derived/{k}')

sgn = lambda v: '—' if v is None else ('−' if v < 0 else '+') + r(abs(v), '1') + '%'
xf = lambda v: r(v, '0.01') + '×'
F = {
    'x_dec': xf(derived['speedup_decode']), 'x_32k': xf(derived['speedup_32k']), 'x_pp': xf(derived['speedup_pp']),
    'x_pp_nospec': xf(derived['speedup_pp_nospec']),
    'cache_gain': sgn(derived['cache_gain_pct']), 'share_gain': sgn(derived['share_gain_pct']),
    'mtp_gain': sgn(derived['mtp_gain_pct']), 'mtp_pp': sgn(derived['mtp_pp_pct']),
    'ttft_124k_min': r(derived['ttft_124k_min'], '0.1'), 'ttft_124k_s': r(derived['ttft_124k_s'], '1'),
    'runs': ' / '.join(r(x) for x in tuned['runs']) if tuned['runs'] else '—',
    'range': f"{r(derived['decode_lo'])}–{r(derived['decode_hi'])}",
    'cache_ctl': r(cache['control']), 'share_ctl': r(share['control']), 'mtp_ctl': r(mtp['control']),
}

out = {
    'status': 'draft' if problems else 'measured',
    'problems': problems,
    'model': P['model'], 'engine': P['engine'], 'weights': P['weights'],
    'stock': stock, 'tuned': tuned, 'nospec': nospec, 'cache': cache, 'share': share, 'mtp': mtp,
    'facts': {k: v for k, v in FA.items() if not k.startswith('_')}, 'flags': flags, 'derived': derived, 'f': F,
}
os.makedirs(os.path.dirname(DST), exist_ok=True)
json.dump(out, open(DST, 'w'), indent=1, ensure_ascii=False)
print(f"prep: {out['status']}; {len(checked)} source values checked", file=sys.stderr)
for p in problems:
    print(f'prep: PROBLEM {p}', file=sys.stderr)

# ---------- copy.md -> out/copy-filled.md ----------
rf = lambda x: f'{x[0]}/{x[1]}' if x else '—'
fill = {
    'stock_dec': r(stock['decode']), 'stock_32k': r(stock['decode_32k']), 'stock_pp': r(stock['prefill_8k'], '1'),
    'dec': r(tuned['decode']), 'dec_32k': r(tuned['decode_32k']), 'dec_120k': r(tuned['decode_120k']),
    'pp_8k': r(tuned['prefill_8k'], '1'), 'pp_32k': r(tuned['prefill_32k'], '1'),
    'pp_124k': r(tuned['prefill_124k'], '1'), 'nospec_pp': r(nospec['prefill_8k'], '1'),
    'nospec_dec': r(nospec['decode']),
    'n1': tuned['needles'][0][0], 'n2': tuned['needles'][1][0],
    'needles1': tuned['needles'][0][1] or '—', 'needles2': tuned['needles'][1][1] or '—',
    'code_on': rf(tuned['codeeval_on']), 'code_off': rf(tuned['codeeval_off']),
    'cache_mib': str(tuned['cache_mib']), 'cpu_share': str(tuned['cpu_share']), 'draft_n': str(tuned['draft_n']),
    's95': r(share['s95']), 's50': r(share['s50']), 's100': r(share['s100']),
    'n2_dec': r(mtp['n2']), 'n1_dec': r(mtp['n1']), 'n3_dec': r(mtp['n3']),
    'gb': r(P['weights']['gb']), 'table_gb': r(P['weights']['table_gb']), 'commit': P['engine']['commit'],
    **F,
}
COPY = os.path.join(HERE, 'copy.md')
if os.path.exists(COPY):
    src = open(COPY).read()
    text = src
    for k, v in fill.items():
        text = text.replace('{{' + k + '}}', v)
    os.makedirs(os.path.join(HERE, 'out'), exist_ok=True)
    open(os.path.join(HERE, 'out', 'copy-filled.md'), 'w').write(text)
    left = sorted(set(re.findall(r'\{\{(\w+)\}\}', text)))
    print(f"prep: out/copy-filled.md written; tokens still open: {', '.join(left) or 'none'}", file=sys.stderr)
    unused = sorted(k for k in fill if '{{' + k + '}}' not in src)
    if unused:
        print(f"prep: fill values not used in copy.md: {', '.join(unused)}", file=sys.stderr)
