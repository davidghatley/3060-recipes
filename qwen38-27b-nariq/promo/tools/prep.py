"""../promo-data.json -> src/data.json, and copy.md -> out/copy-filled.md.   Run:  python3 -I tools/prep.py

promo-data.json holds the headline numbers from RESULTS.md. Each one names where it was measured, and this script
reads that source and refuses to call the set "measured" if any value is missing or differs:
  speed      [value, label, case]    -> runs/ledger.jsonl (decode_tps; prefill_tps for pp-* cases)
  stock      [value, label, n]       -> runs/ledger.jsonl raw code-0k samples (median, rounded half up; n = samples)
  needles    [ctx, label, case]      -> runs/ledger.jsonl ('found', 'prompt_n' must round to ctx)
  KLD        [value, label, case]    -> runs/ledger.jsonl b10-kld-* rows ('mean_kld', 3 decimals)
  codeeval   label                   -> runs/codeeval-<label>.json (passed / n)
  card fail  log + line              -> runs/server-b16-25-card.log
  text       statement               -> RESULTS.md (word for word; keys starting readme_ -> README.md)
Derived numbers (speed-ups over the fork's run.sh, the draft model's gain, perplexity rise) are computed here, never
typed, and compared with the rounded figures RESULTS.md states where it states them. A missing value stays null:
the plates print a dash and their headers say DRAFT. Adapted from ../../ternary-bonsai-27b/promo/tools/prep.py.
"""
import json, os, re, statistics, sys
from decimal import Decimal, ROUND_HALF_UP

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REC = os.path.dirname(HERE)
RUNS = os.path.join(REC, 'runs')
P = json.load(open(os.path.join(REC, 'promo-data.json')))
DST = os.path.join(HERE, 'src', 'data.json')

problems, checked, notes = [], [], []
ledger, dup, raw = {}, set(), {}
for line in open(os.path.join(RUNS, 'ledger.jsonl')):
    d = json.loads(line)
    k = (d['label'], d['case'])
    if d['case'] == 'code-0k':
        raw.setdefault(d['label'], []).append(d['decode_tps'])
    if k in ledger and (d['case'].endswith('-med') or d['case'].startswith(('needle-', 'kld-'))):
        dup.add(k)
    ledger.setdefault(k, d)


def hu(v, q='0.01'):
    return float(Decimal(repr(v)).quantize(Decimal(q), ROUND_HALF_UP))


def m(ref):
    if ref is None:
        problems.append('missing value')
        return None
    v, label, case = ref
    what = 'prefill_tps' if case.startswith('pp-') else 'decode_tps'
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


def stock(ref):
    v, label, n = ref
    xs = raw.get(label, [])
    med = hu(round(statistics.median(xs), 6)) if xs else None
    if med != v:
        problems.append(f'{label}: promo-data says {v}, median of {len(xs)} samples is {med}')
    if len(xs) != n:
        problems.append(f'{label}: promo-data says {n} samples, ledger has {len(xs)}')
    checked.append(f'{label}/code-0k x{len(xs)}')
    return [v, len(xs)]


def needle(ref):
    ctx, label, case = ref
    row = ledger.get((label, case))
    found = row.get('found') if row else None
    if found is None:
        problems.append(f'needle {label} {case}: not in ledger')
    elif f"{row['prompt_n'] / 1000:.1f}k" != ctx:
        problems.append(f"needle {label} {case}: prompt_n {row['prompt_n']} is not {ctx}")
    checked.append(f'{label}/{case}')
    return [ctx, found]


def ttft(ref):
    row = ledger.get(tuple(ref))
    checked.append(f'{ref[0]}/{ref[1]} ttft')
    return row.get('ttft_s') if row else None


def kld(ref):
    v, label, case = ref
    row = ledger.get((label, case))
    got = row.get('mean_kld') if row else None
    if got is None or hu(got, '0.001') != v:
        problems.append(f'KLD {label} {case}: promo-data says {v}, ledger says {got}')
    checked.append(f'{label}/{case}')
    return v


def codeeval(label):
    p = os.path.join(RUNS, f'codeeval-{label}.json')
    if not os.path.exists(p):
        problems.append(f'codeeval {label}: no file')
        return None
    c = json.load(open(p))
    checked.append(f'codeeval/{label}')
    return [c['passed'], c['n']]


ST = P['stock']
stock_ = {'decode_30': stock(ST['decode_30']), 'decode_25': stock(ST['decode_25']),
          'prefill_3k_30': m(ST['prefill_3k_30']), 'prefill_3k_25': m(ST['prefill_3k_25'])}
log = open(os.path.join(REC, ST['card_log'])).read()
if ST['card_fail'] not in log:
    problems.append('card command: failure line not in the log')
checked.append('card failure log')
stock_['card_fail_mib'] = 8192
for k, (v, n) in (('3.0', stock_['decode_30']), ('2.5', stock_['decode_25'])):
    if n != 2:
        notes.append(f'stock {k}: {n} samples in the ledger, RESULTS.md says "2 samples each"')

T = P['tuned']
tuned = {k: m(T[k]) for k in ('decode', 'decode_think', 'decode_60k', 'prefill_8k', 'prefill_32k', 'prefill_60k')}
tuned.update(needles=[needle(n) for n in T['needles']], codeeval=codeeval(T['codeeval']), ttft_61k=ttft(T['ttft_61k']),
             ctx=T['ctx'], vram_mib=T['vram_mib'], draft_n=T['draft_n'])
E = P['edit']
edit = {k: m(E[k]) for k in ('both', 'ngram')}
L_ = P['long']
long_ = {k: m(L_[k]) for k in ('decode', 'decode_think', 'decode_105k', 'prefill_105k')}
long_.update(needles=[needle(n) for n in L_['needles']], ttft_108k=ttft(L_['ttft_108k']), ctx=L_['ctx'])
V = P['v30']
v30 = {k: m(V[k]) for k in ('decode', 'decode_think', 'decode_37k')}
v30.update(needles=[needle(n) for n in V['needles']], codeeval=codeeval(V['codeeval']), ctx=V['ctx'])
K = P['kld']
kld_ = {k: kld(K[k]) for k in ('f25_wiki', 'f25_code', 'q4_wiki', 'q4_code')}
pw = ledger[('b10-kld-25-f16', 'kld-wiki')]['ppl_ratio']
pc = ledger[('b10-kld-25-f16', 'kld-code')]['ppl_ratio']

ws = lambda s: re.sub(r'\s+', ' ', s)   # line wraps in the markdown do not count
results_md = ws(open(os.path.join(REC, 'RESULTS.md')).read())
readme_md = ws(open(os.path.join(REC, 'README.md')).read())
for k, s in P['text'].items():
    if k.startswith('_'):
        continue
    if ws(s) not in (readme_md if k.startswith('readme_') else results_md):
        problems.append(f'text {k}: not found word for word')
    checked.append(f'text/{k}')
for k, s in [('file_gb', f"{P['weights']['gb']} GB"), ('draft_gb', f"{P['weights']['draft_gb']} GB"),
             ('vram', f"{T['vram_mib']:,} MiB")]:
    if s not in P['text'][k]:
        problems.append(f'text {k}: does not carry the promo-data value {s}')
for a, b in [(round(tuned['ttft_61k']), 208), (round(long_['ttft_108k']), 400)]:
    if a != b:
        problems.append(f'ttft: ledger {a} s vs RESULTS.md {b} s')

derived = {
    'x_stock_25': tuned['decode'] / stock_['decode_25'][0],
    'x_stock_30': v30['decode'] / stock_['decode_30'][0],
    'x_draft': tuned['decode'] / long_['decode'],
    'x_draft_think_pct': (tuned['decode_think'] / long_['decode_think'] - 1) * 100,
    'ppl_wiki_pct': (pw - 1) * 100,
    'ppl_code_pct': (pc - 1) * 100,
    'x_edit': edit['both'] / tuned['decode'],
}
rm = P['results_md']
for k, dp in [('x_stock_25', 0), ('x_stock_30', 1), ('ppl_wiki_pct', 1), ('ppl_code_pct', 0)]:
    if round(derived[k], dp) != rm[k]:
        problems.append(f'derived {k}: {derived[k]:.3f} vs RESULTS.md {rm[k]}')
notes.append(f"x_draft {derived['x_draft']:.3f} (41.93 / 22.96: default vs long profile, both d0 q4_0) is not stated in RESULTS.md")

out = {
    'status': 'draft' if problems else 'measured',
    'problems': problems, 'notes': notes,
    'model': P['model'], 'engine': P['engine'], 'weights': P['weights'],
    'stock': stock_, 'tuned': tuned, 'edit': edit, 'long': long_, 'v30': v30, 'kld': kld_, 'derived': derived,
}
os.makedirs(os.path.dirname(DST), exist_ok=True)
json.dump(out, open(DST, 'w'), indent=1, ensure_ascii=False)
print(f"prep: {out['status']}; {len(checked)} source values checked", file=sys.stderr)
for p in problems:
    print(f'prep: PROBLEM {p}', file=sys.stderr)
for p in notes:
    print(f'prep: note {p}', file=sys.stderr)


# ---------- copy.md -> out/copy-filled.md ----------
def r(v, q='0.1'):
    """round half up from the decimal string, as the plates do."""
    return '—' if v is None else str(Decimal(repr(round(v, 6))).quantize(Decimal(q), ROUND_HALF_UP))


D_ = derived
rf = lambda x: f'{x[0]}/{x[1]}' if x else '—'
fill = {
    'dec': r(tuned['decode']), 'think': r(tuned['decode_think']), 'dec_60k': r(tuned['decode_60k']),
    'pp_8k': r(tuned['prefill_8k'], '1'), 'pp_32k': r(tuned['prefill_32k'], '1'), 'pp_60k': r(tuned['prefill_60k'], '1'),
    'st25': r(stock_['decode_25'][0]), 'st30': r(stock_['decode_30'][0]),
    'x25': r(D_['x_stock_25'], '1') + '×', 'x30': r(D_['x_stock_30'], '0.1') + '×',
    'long_dec': r(long_['decode']), 'long_think': r(long_['decode_think']), 'long_105k': r(long_['decode_105k']),
    'v30_dec': r(v30['decode']), 'v30_37k': r(v30['decode_37k']),
    'x_draft': r(D_['x_draft'], '0.1') + '×',
    'edit_both': r(edit['both'], '1'), 'edit_ngram': r(edit['ngram'], '1'),
    'kw': f"{kld_['f25_wiki']:.3f}", 'kc': f"{kld_['f25_code']:.3f}",
    'pw': r(D_['ppl_wiki_pct']), 'pc': r(D_['ppl_code_pct'], '1'),
    'code': rf(tuned['codeeval']), 'code30': rf(v30['codeeval']),
    'gb': r(P['weights']['gb'], '0.01'), 'gb30': r(P['weights']['file_30_gb'], '0.01'),
    'ttft61': r(tuned['ttft_61k'], '1'), 'ttft108': r(long_['ttft_108k'], '1'),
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
