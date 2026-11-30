"""../promo-data.json -> src/data.json, and copy.md -> out/copy-filled.md.   Run:  python3 -I tools/prep.py

promo-data.json holds the headline numbers from RESULTS.md. Each one names where it was measured, and this script
reads that source and refuses to call the set "measured" if any value is missing or differs:
  speed      [value, label, case]  -> runs/ledger.jsonl (decode_tps; prefill_tps for pp-* and needle-* cases)
  needles    [ctx, label, case]    -> runs/ledger.jsonl ('found', and prompt_n must round to ctx)
  codeeval   label                 -> runs/codeeval-<label>.json (passed / n)
  text       statement             -> RESULTS.md (word for word; keys starting readme_ -> README.md)
Derived numbers (speed-ups, gains over their controls, TTFT at 247k) are computed here, never typed, and compared
with the rounded figures RESULTS.md states. Derived values are also written pre-formatted (rounded half up from the
decimal string) so the plates and the copy print the same digits. A missing value stays null: the plates print a
dash and their headers say DRAFT. Adapted from ../../ternary-bonsai-27b/promo/tools/prep.py.
"""
import json, os, re, sys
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
    checked.append(f'{label}/{case}')
    return v


def needle(ref):
    ctx, label, case = ref
    row = ledger.get((label, case)) or {}
    found = row.get('found')
    if found is None:
        problems.append(f'needle {label} {case}: not in ledger')
    elif r(row.get('prompt_n', 0) / 1000) + 'k' != ctx:
        problems.append(f'needle {label} {case}: prompt_n {row.get("prompt_n")} is not {ctx}')
    checked.append(f'{label}/{case}')
    return [ctx, found, row.get('prompt_n')]


def codeeval(label):
    p = os.path.join(RUNS, f'codeeval-{label}.json')
    if not os.path.exists(p):
        problems.append(f'codeeval {label}: no file')
        return None
    checked.append(f'codeeval/{label}')
    c = json.load(open(p))
    return [c['passed'], c['n']]


mean = lambda xs: sum(xs) / len(xs) if xs and all(x is not None for x in xs) else None

CA = P['card']
card = {k: m(CA[k]) for k in ('decode', 'prefill_8k')}
ST = P['stock']
stock = {k: m(ST[k]) for k in ('decode', 'prefill_8k', 'decode_128k')}
T = P['tuned']
tuned = {k: m(T[k]) for k in ('decode', 'prefill_8k', 'decode_128k', 'decode_245k', 'prefill_32k', 'prefill_131k', 'prefill_247k')}
busy = [m(b) for b in T['busy']]
tuned.update(needles=[needle(n) for n in T['needles']], codeeval_off=codeeval(T['codeeval_off']),
             codeeval_low=codeeval(T['codeeval_low']), ctx=T['ctx'], cache_mib=T['cache_mib'], draft_n=T['draft_n'],
             busy_lo=min(busy), busy_hi=max(busy))
n247 = tuned['needles'][1][2]
tuned['ttft_247k'] = n247 / tuned['prefill_247k'] if n247 and tuned['prefill_247k'] else None
checked.append('q08-needles/needle-249k prompt_n')
C = P['cache']
cache = {k: m(C[k]) for k in ('c3000', 'c5000', 'c5000_pp')}
K = P['kv']
kv = {'q8': m(K['q8']), 'controls': mean([m(c) for c in K['controls']])}
DR = P['draft']
draft = {'n7': m(DR['n7']), 'n7_controls': mean([m(c) for c in DR['n7_controls']]),
         'n3_controls': mean([m(c) for c in DR['n3_controls']]), 'nodraft_128k': m(DR['nodraft_128k'])}

ws = lambda s: re.sub(r'\s+', ' ', s)   # line wraps in the markdown do not count
results_md = ws(open(os.path.join(REC, 'RESULTS.md')).read())
readme_md = ws(open(os.path.join(REC, 'README.md')).read())
for k, s in P['text'].items():
    if k.startswith('_'):
        continue
    if ws(s) not in (readme_md if k.startswith('readme_') else results_md):
        problems.append(f'text {k}: not found word for word')
    checked.append(f'text/{k}')

pc = lambda a, b: (a / b - 1) * 100 if a is not None and b else None
derived = {
    'speedup_decode': tuned['decode'] / stock['decode'],
    'speedup_128k': tuned['decode_128k'] / stock['decode_128k'],
    'speedup_pp': tuned['prefill_8k'] / stock['prefill_8k'],
    'cache_gain_pct': pc(cache['c5000'], stock['decode']),
    'cache3000_pct': pc(cache['c3000'], stock['decode']),
    'cache_pp_pct': pc(cache['c5000_pp'], stock['prefill_8k']),
    'kv_gain_pct': pc(kv['q8'], kv['controls']),
    'n7_pct': pc(draft['n7'], draft['n7_controls']),
    'n3_gain_pct': pc(tuned['decode'], draft['n3_controls']),
    'deep_gain_pct': pc(tuned['decode_128k'], draft['nodraft_128k']),
    'ttft_247k_s': tuned['ttft_247k'],
    'busy_lo': tuned['busy_lo'], 'busy_hi': tuned['busy_hi'],
}
rm = P['results_md']
dp = {'speedup_decode': '0.01', 'speedup_128k': '0.01', 'speedup_pp': '0.01', 'busy_lo': '0.1', 'busy_hi': '0.1'}
for k, want in rm.items():
    if k.startswith('_'):
        continue
    got = Decimal(r(derived[k], dp.get(k, '1')))
    if got != Decimal(str(want)):
        problems.append(f'derived {k}: {derived[k]:.4f} -> {got} vs RESULTS.md {want}')
    checked.append(f'derived/{k}')

sgn = lambda v: ('−' if v < 0 else '+') + r(abs(v), '1') + '%'
F = {
    'x_dec': r(derived['speedup_decode'], '0.01') + '×', 'x_128k': r(derived['speedup_128k'], '0.01') + '×',
    'x_pp': r(derived['speedup_pp'], '0.01') + '×',
    'cache_gain': sgn(derived['cache_gain_pct']), 'cache3000': sgn(derived['cache3000_pct']),
    'cache_pp': sgn(derived['cache_pp_pct']), 'kv_gain': sgn(derived['kv_gain_pct']),
    'n7': sgn(derived['n7_pct']), 'n3_gain': sgn(derived['n3_gain_pct']), 'deep_gain': sgn(derived['deep_gain_pct']),
    'ttft_247k_min': r(derived['ttft_247k_s'] / 60, '1'), 'ttft_247k_s': r(derived['ttft_247k_s'], '1'),
    'busy': f"{r(tuned['busy_lo'])}–{r(tuned['busy_hi'])}",
    'n7_ctl': r(draft['n7_controls']), 'n3_ctl': r(draft['n3_controls']), 'kv_ctl': r(kv['controls']),
}

out = {
    'status': 'draft' if problems else 'measured',
    'problems': problems,
    'model': P['model'], 'engine': P['engine'], 'weights': P['weights'],
    'card': card, 'stock': stock, 'tuned': tuned, 'cache': cache, 'kv': kv, 'draft': draft,
    'derived': derived, 'f': F,
}
os.makedirs(os.path.dirname(DST), exist_ok=True)
json.dump(out, open(DST, 'w'), indent=1, ensure_ascii=False)
print(f"prep: {out['status']}; {len(checked)} source values checked", file=sys.stderr)
for p in problems:
    print(f'prep: PROBLEM {p}', file=sys.stderr)

# ---------- copy.md -> out/copy-filled.md ----------
rf = lambda x: f'{x[0]}/{x[1]}' if x else '—'
fill = {
    'card_dec': r(card['decode']), 'stock_dec': r(stock['decode']), 'stock_128k': r(stock['decode_128k']),
    'stock_pp': r(stock['prefill_8k'], '1'),
    'dec': r(tuned['decode']), 'dec_128k': r(tuned['decode_128k']), 'dec_245k': r(tuned['decode_245k']),
    'pp_8k': r(tuned['prefill_8k'], '1'), 'pp_32k': r(tuned['prefill_32k'], '1'),
    'pp_131k': r(tuned['prefill_131k'], '1'), 'pp_247k': r(tuned['prefill_247k'], '1'),
    'n1': tuned['needles'][0][0], 'n2': tuned['needles'][1][0],
    'needles1': tuned['needles'][0][1] or '—', 'needles2': tuned['needles'][1][1] or '—',
    'code_off': rf(tuned['codeeval_off']), 'code_low': rf(tuned['codeeval_low']),
    'cache_mib': str(tuned['cache_mib']), 'n7_dec': r(draft['n7']),
    'n7_slower': r(-derived['n7_pct'], '1') + '%', 'c5000': r(cache['c5000']),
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
