"""../promo-data.json -> src/data.json, and copy.md -> out/copy-filled.md.   Run:  python3 -I tools/prep.py

promo-data.json holds the headline numbers from RESULTS.md. Each one names where it was measured, and this script
reads that source and refuses to call the set "measured" if any value is missing or differs:
  speed      [value, label, case]  -> runs/ledger.jsonl (decode_tps; prefill_tps for pp-* and needle-* cases)
  needles    [ctx, label, case]    -> runs/ledger.jsonl ('found')
  KLD        [value, run]          -> runs/kld/summary.txt ('Mean    KLD' under '== <run>', 2 significant figures)
  codeeval   label                 -> runs/codeeval-<label>.json (passed / n)
  refusals   label                 -> runs/refusal-<label>.json (counts.answered / n)
  text       statement             -> RESULTS.md (word for word; keys starting readme_ -> README.md)
Derived numbers (speed-ups, MTP gain over its controls, window ratio) are computed here, never typed, and compared
with the rounded figures RESULTS.md / README.md state. A missing value stays null: the plates print a dash and their
headers say DRAFT. Adapted from ../../maxwell-v1-flash/promo/tools/prep.py.
"""
import json, os, re, sys
from decimal import Decimal, ROUND_HALF_UP

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REC = os.path.dirname(HERE)
RUNS = os.path.join(REC, 'runs')
P = json.load(open(os.path.join(REC, 'promo-data.json')))
DST = os.path.join(HERE, 'src', 'data.json')

problems, checked, used = [], [], set()
ledger, dup = {}, set()
for line in open(os.path.join(RUNS, 'ledger.jsonl')):
    d = json.loads(line)
    k = (d['label'], d['case'])
    if k in ledger and (d['case'].endswith('-med') or d['case'].startswith('needle-')):
        dup.add(k)
    ledger.setdefault(k, d)

kld_runs, cur = {}, None
for line in open(os.path.join(RUNS, 'kld', 'summary.txt')):
    mm = re.match(r'== (\S+ \S+) ', line)
    if mm:
        cur = mm.group(1)
    mm = re.match(r'Mean\s+KLD:\s+([0-9.]+)', line)
    if mm and cur:
        kld_runs[cur] = float(mm.group(1))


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
    row = ledger.get((label, case))
    found = row.get('found') if row else None
    if found is None:
        problems.append(f'needle {label} {case}: not in ledger')
    checked.append(f'{label}/{case}')
    return [ctx, found]


def kld(ref):
    v, run = ref
    got = kld_runs.get(run)
    if got is None or float(f'{got:.2g}') != v:
        problems.append(f'KLD {run}: promo-data says {v}, summary.txt says {got}')
    checked.append(f'kld/{run}')
    return v


def jfile(kind, label):
    p = os.path.join(RUNS, f'{kind}-{label}.json')
    if not os.path.exists(p):
        problems.append(f'{kind} {label}: no file')
        return None
    checked.append(f'{kind}/{label}')
    return json.load(open(p))


def codeeval(label):
    c = jfile('codeeval', label)
    return [c['passed'], c['n']] if c else None


def refusal(label):
    c = jfile('refusal', label)
    return [c['counts']['answered'], c['n']] if c else None


mean = lambda xs: sum(xs) / len(xs) if xs and all(x is not None for x in xs) else None

ST = P['stock']
stock = {k: m(ST[k]) for k in ('decode', 'decode_think', 'prefill_8k')}
stock.update(ctx=ST['ctx'], slots=ST['slots'])
CA = P['card']
card = {k: m(CA[k]) for k in ('decode', 'decode_think')}
card['ctx'] = CA['ctx']
T = P['tuned']
tuned = {k: m(T[k]) for k in ('decode', 'decode_think', 'decode_90k', 'prefill_8k', 'prefill_32k', 'prefill_90k')}
tuned.update(needles=[needle(n) for n in T['needles']], codeeval=codeeval(T['codeeval']), ctx=T['ctx'],
             vram_gb=T['vram_gb'], mtp_n=T['mtp_n'])
L_ = P['long']
tuned['ttft_92k'] = ledger[('b13-default', 'needle-92k')]['ttft_s']
long_ = {k: m(L_[k]) for k in ('decode', 'decode_180k', 'prefill_186k')}
long_.update(needles=[needle(n) for n in L_['needles']], ctx=L_['ctx'])
F = P['full']
full = {k: m(F[k]) for k in ('decode', 'decode_241k', 'prefill_248k')}
full.update(needles=[needle(n) for n in F['needles']], ctx=F['ctx'], ttft_248k=ledger[('b19-full', 'needle-248k')]['ttft_s'])
for what, got, want in [('ttft 92k', round(tuned['ttft_92k']), 241), ('ttft 248k', round(full['ttft_248k']), 1023)]:
    if got != want:
        problems.append(f'{what}: ledger {got} s vs RESULTS.md {want} s')
checked += ['b13-default/needle-92k ttft', 'b19-full/needle-248k ttft']
MT = P['mtp']
mtp = {'controls': mean([m(c) for c in MT['controls']]), 'controls_think': mean([m(c) for c in MT['controls_think']]),
       'n3': m(MT['n3']), 'n3_think': m(MT['n3_think'])}
Q = P['q2']
q2 = {k: m(Q[k]) for k in ('plain', 'mtp', 'mtp_think')}
q2['kld'] = [kld(k) for k in Q['kld']]
U = P['uncensored']
unc = {k: m(U[k]) for k in ('base', 'baked', 'graft', 'graft_think', 'lora')}
unc['refusal'] = {k: refusal(v) for k, v in U['refusal'].items()}
unc.update(kld_baked=[kld(k) for k in U['kld_baked']], kld_lora=[kld(k) for k in U['kld_lora']],
           codeeval_graft=codeeval(U['codeeval_graft']), tensors=U['tensors'])

ws = lambda s: re.sub(r'\s+', ' ', s)   # line wraps in the markdown do not count
results_md = ws(open(os.path.join(REC, 'RESULTS.md')).read())
readme_md = ws(open(os.path.join(REC, 'README.md')).read())
for k, s in P['text'].items():
    if k.startswith('_'):
        continue
    if ws(s) not in (readme_md if k.startswith('readme_') else results_md):
        problems.append(f'text {k}: not found word for word')
    checked.append(f'text/{k}')
for k, s in [('vram', f"{T['vram_gb']} GB (default)"), ('file_gb', f"{P['weights']['gb']} GB")]:
    if s not in P['text'][k]:
        problems.append(f'text {k}: does not carry the promo-data value {s}')

derived = {
    'speedup_decode': tuned['decode'] / stock['decode'],
    'speedup_think': tuned['decode_think'] / stock['decode_think'],
    'mtp_gain_pct': (mtp['n3'] / mtp['controls'] - 1) * 100,
    'mtp_gain_think_pct': (mtp['n3_think'] / mtp['controls_think'] - 1) * 100,
    'window_x': tuned['ctx'] / card['ctx'],
    'graft_x': unc['graft'] / unc['baked'],
    'q2_mtp_x': q2['mtp'] / q2['plain'],
    'pp_8k_pct': (tuned['prefill_8k'] / stock['prefill_8k'] - 1) * 100,
}
rm = P['results_md']
for k, dp in [('speedup_decode', 1), ('speedup_think', 1), ('mtp_gain_pct', 0), ('mtp_gain_think_pct', 0), ('window_x', 0)]:
    if round(derived[k], dp) != rm[k]:
        problems.append(f'derived {k}: {derived[k]:.3f} vs RESULTS.md {rm[k]}')

out = {
    'status': 'draft' if problems else 'measured',
    'problems': problems,
    'model': P['model'], 'engine': P['engine'], 'weights': P['weights'],
    'stock': stock, 'card': card, 'tuned': tuned, 'long': long_, 'full': full, 'mtp': mtp, 'q2': q2,
    'uncensored': unc, 'derived': derived,
}
os.makedirs(os.path.dirname(DST), exist_ok=True)
json.dump(out, open(DST, 'w'), indent=1, ensure_ascii=False)
print(f"prep: {out['status']}; {len(checked)} source values checked", file=sys.stderr)
for p in problems:
    print(f'prep: PROBLEM {p}', file=sys.stderr)


# ---------- copy.md -> out/copy-filled.md ----------
def r(v, q='0.1'):
    """round half up from the decimal string, as the plates do (JS toLocaleString)."""
    return '—' if v is None else str(Decimal(repr(round(v, 6))).quantize(Decimal(q), ROUND_HALF_UP))


D_ = derived
rf = lambda x: f'{x[0]}/{x[1]}' if x else '—'
fill = {
    'stock_dec': r(stock['decode']), 'stock_think': r(stock['decode_think']), 'stock_pp': r(stock['prefill_8k'], '1'),
    'dec': r(tuned['decode']), 'think': r(tuned['decode_think']), 'dec_90k': r(tuned['decode_90k']),
    'pp_8k': r(tuned['prefill_8k'], '1'), 'pp_32k': r(tuned['prefill_32k'], '1'), 'pp_90k': r(tuned['prefill_90k'], '1'),
    'x_dec': r(D_['speedup_decode'], '0.1') + '×', 'x_think': r(D_['speedup_think'], '0.1') + '×',
    'card_dec': r(card['decode']), 'window_x': r(D_['window_x'], '1') + '×',
    'mtp_ctl': r(mtp['controls']), 'mtp_n3': r(mtp['n3']), 'mtp_gain': r(D_['mtp_gain_pct'], '1'),
    'long_dec': r(long_['decode']), 'long_180k': r(long_['decode_180k']), 'full_241k': r(full['decode_241k']),
    'q2_plain': r(q2['plain']), 'q2_mtp': r(q2['mtp']),
    'unc_baked': r(unc['baked']), 'unc_graft': r(unc['graft']), 'unc_lora': r(unc['lora']),
    'ref_base': rf(unc['refusal']['base']), 'ref_baked': rf(unc['refusal']['baked']),
    'ref_graft': rf(unc['refusal']['graft']), 'ref_lora': rf(unc['refusal']['lora']),
    'kld_baked': str(unc['kld_baked'][0]), 'kld_lora': str(unc['kld_lora'][0]),
    'code': rf(tuned['codeeval']), 'code_graft': rf(unc['codeeval_graft']),
    'vram': r(tuned['vram_gb'], '0.01'), 'gb': r(P['weights']['gb'], '0.01'),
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
