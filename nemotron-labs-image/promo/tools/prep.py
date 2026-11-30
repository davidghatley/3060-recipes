"""../promo-data.json -> src/data.json, and copy.md -> out/copy-filled.md.   Run:  python3 -I tools/prep.py

promo-data.json holds the headline numbers from RESULTS.md. Each one names where it was measured, and this script
reads that source and refuses to call the set "measured" if any value is missing or differs:
  speed      [value, label, field] -> runs/ledger.jsonl: median of the label's gen rows (no -warm rows, as
                                      tools/summ.py), field decode_tps or wall_s; decode_s -> q09-decode decode rows
  card line  mib                   -> runs/server-s00-card-line.log (the "allocating N MiB" line)
  images     [key, defect]         -> the PNG exists in runs/images/q09-tuned/, the defect is in RESULTS.md
  text       statement             -> RESULTS.md (word for word; keys starting readme_ -> README.md)
  licence    clauses               -> NVIDIA's LICENSE file (word for word, if the file is on this machine)
Derived numbers (speed-up, lever gains) are computed here, never typed, and compared with the rounded figures
RESULTS.md states. A missing value stays null: the plates print a dash and their headers say DRAFT.
"""
import json, os, re, shutil, statistics, sys
from decimal import Decimal, ROUND_HALF_UP

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REC = os.path.dirname(HERE)
RUNS = os.path.join(REC, 'runs')
P = json.load(open(os.path.join(REC, 'promo-data.json')))
DST = os.path.join(HERE, 'src', 'data.json')

rows = [json.loads(l) for l in open(os.path.join(RUNS, 'ledger.jsonl')) if l.strip()]
problems, checked = [], []


def m(ref):
    """[value, label, field]: the median of that label's rows for the field, compared at the stated precision."""
    if ref is None:
        problems.append('missing value')
        return None
    v, label, field = ref
    if field == 'decode_s':
        xs = [r['decode_s'] for r in rows if r.get('label') == label and r.get('case') == 'decode']
    else:
        xs = [r[field] for r in rows if r.get('label') == label and r.get('case') == 'gen' and r.get(field) is not None]
    if not xs:
        problems.append(f'{label} {field}: not in ledger')
        return None
    got = statistics.median(xs)
    dp = len(repr(v).split('.')[1]) if '.' in repr(v) else 0
    if abs(got - v) > 0.5 * 10 ** -dp + 1e-9:
        problems.append(f'{label} {field}: promo-data says {v}, ledger median says {got:.4f}')
    checked.append(f'{label}/{field}')
    return v


ms = lambda refs: [m(r) for r in refs]
S_, T_, L_ = P['stock'], P['tuned'], P['levers']
stock = {'decode': m(S_['decode']), 'wall': m(S_['wall']), 'n_prompts': S_['n_prompts']}
tuned = {'decode': m(T_['decode']), 'wall': m(T_['wall']), 'decoder_s': m(T_['decoder_s']), 'n_prompts': T_['n_prompts'],
         'cache_mib': T_['cache_mib'], 'vram_gb': T_['vram_gb'], 'rss_gb': T_['rss_gb']}
lev = {'cache_controls': ms(L_['cache_controls']), 'cache': m(L_['cache']),
       'bs_controls': ms(L_['bs_controls']), 'bs': m(L_['bs']),
       'c7000_controls': ms(L_['c7000_controls']), 'c7000': m(L_['c7000']), 'cpumoe_nocache': m(L_['cpumoe_nocache']),
       'cache_mib_tuning': L_['cache_mib_tuning']}

# the card line: the CUDA allocation that fails, in MiB
log = open(os.path.join(REC, P['card_line']['log'])).read()
mm = re.search(r'allocating ([0-9.]+) MiB on device 0: cudaMalloc failed', log)
card_mib = round(float(mm.group(1))) if mm else None
if card_mib != P['card_line']['mib']:
    problems.append(f"card line: promo-data says {P['card_line']['mib']} MiB, log says {card_mib}")
checked.append('card-line/log')

ws = lambda s: re.sub(r'\s+', ' ', s)   # line wraps in the markdown do not count
results_md = ws(open(os.path.join(REC, 'RESULTS.md')).read())
readme_md = ws(open(os.path.join(REC, 'README.md')).read())
for k, s in P['text'].items():
    if k.startswith('_'):
        continue
    if ws(s) not in (readme_md if k.startswith('readme_') else results_md):
        problems.append(f'text {k}: not found word for word')
    checked.append(f'text/{k}')

# the images: each PNG must exist, each defect note must be RESULTS.md's own words; copy them into public/img
IM = P['images']
img_dir = os.path.join(HERE, 'public', 'img')
os.makedirs(img_dir, exist_ok=True)
images = []
for key, defect in IM['list']:
    src = os.path.join(REC, IM['dir'], f'{key}-1024x1024-s42.png')
    if not os.path.exists(src):
        problems.append(f'image {key}: no file')
        continue
    if ws(defect) not in results_md:
        problems.append(f'image {key}: defect note not in RESULTS.md')
    dst = os.path.join(img_dir, f'{key}.png')
    if not os.path.exists(dst) or os.path.getmtime(dst) < os.path.getmtime(src):
        shutil.copy2(src, dst)
    images.append({'key': key, 'defect': defect, 'file': f'img/{key}.png'})
    checked.append(f'image/{key}')

# the licence clauses, word for word in NVIDIA's LICENSE (skipped with a note if the file is not on this machine)
LIC = P['licence']
licence_checked = os.path.exists(LIC['file'])
if licence_checked:
    lt = ws(open(LIC['file'], encoding='utf-8').read())
    for k in ('clause_3_3', 'clause_2_1'):
        if ws(LIC[k]) not in lt:
            problems.append(f'licence {k}: not found word for word')
        checked.append(f'licence/{k}')
else:
    print('prep: note: licence file not on this machine, clauses not re-checked', file=sys.stderr)

best = lambda xs: max(xs) if xs and all(x is not None for x in xs) else None
g = lambda a, b: (a / b - 1) * 100 if (a and b) else None
derived = {
    'speedup_wall': stock['wall'] / tuned['wall'],
    'speedup_tps': tuned['decode'] / stock['decode'],
    'cache_gain_pct': g(lev['cache'], best(lev['cache_controls'])),
    'bs_gain_pct': g(lev['bs'], best(lev['bs_controls'])),
    'c7000_gain_pct': g(lev['c7000'], best(lev['c7000_controls'])),
    'saved_s': stock['wall'] - tuned['wall'],
}
rm = P['results_md']
for k, rk, dp in [('speedup_wall', 'speedup', 2), ('speedup_tps', 'speedup', 2), ('cache_gain_pct', 'cache_gain_pct', 0),
                  ('bs_gain_pct', 'bs_gain_pct', 0), ('c7000_gain_pct', 'c7000_gain_pct', 1)]:
    if float(Decimal(repr(derived[k])).quantize(Decimal(1).scaleb(-dp), ROUND_HALF_UP)) != rm[rk]:
        problems.append(f'derived {k}: {derived[k]:.4f} vs RESULTS.md {rm[rk]}')
if round(tuned['decoder_s'], 2) != rm['decoder_s']:
    problems.append(f"decoder: {tuned['decoder_s']} vs README {rm['decoder_s']}")

out = {
    'status': 'draft' if problems else 'measured',
    'problems': problems,
    'model': P['model'], 'engine': P['engine'], 'weights': P['weights'], 'image': P['image'],
    'stock': stock, 'tuned': tuned, 'levers': lev, 'derived': derived, 'images': images,
    'card_line': {'flags': P['card_line']['flags'], 'mib': card_mib},
    'licence': LIC['name'],
}
os.makedirs(os.path.dirname(DST), exist_ok=True)
json.dump(out, open(DST, 'w'), indent=1, ensure_ascii=False)
print(f"prep: {out['status']}; {len(checked)} source values checked", file=sys.stderr)
for p in problems:
    print(f'prep: PROBLEM {p}', file=sys.stderr)


# ---------- copy.md -> out/copy-filled.md ----------
def r(v, q='0.1'):
    """round half up from the decimal string, as the plates do."""
    return '—' if v is None else str(Decimal(repr(round(v, 6))).quantize(Decimal(q), ROUND_HALF_UP))


D_ = derived
fill = {
    'stock_wall': r(stock['wall']), 'wall': r(tuned['wall']), 'x': r(D_['speedup_wall'], '0.01') + '×',
    'stock_tps': r(stock['decode']), 'tps': r(tuned['decode']),
    'cache_gain': r(D_['cache_gain_pct'], '1'), 'bs_gain': r(D_['bs_gain_pct'], '1'),
    'ctl': r(best(lev['cache_controls']), '0.01'), 'cache': r(lev['cache'], '0.01'),
    'bs_ctl': r(best(lev['bs_controls']), '0.01'), 'bs': r(lev['bs'], '0.01'),
    'decoder': r(tuned['decoder_s'], '0.01'), 'card_mib': f'{card_mib:,}' if card_mib else '—',
    'cache_mib': str(tuned['cache_mib']), 'tokens': f"{P['image']['tokens']:,}",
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
