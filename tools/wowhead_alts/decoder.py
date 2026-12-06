import json, os, re
_tal = _wh = None
def _slug(n): return re.sub(r'[^a-z0-9]+', '-', n.lower().replace("'", '')).strip('-')
def decode(cls, code, root='.'):
    """Wowhead build code -> {talent: rank}; bad = problems (unknown talent, rank over max, extra digit)"""
    global _tal, _wh
    if _tal is None:
        _tal = json.load(open(os.path.join(root, 'tools/talent_data/baseline.json'), encoding='utf-8'))['data']['wowforever.gg']
        _wh = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'wh_order.json'), encoding='utf-8'))
    C = cls.capitalize(); names = {_slug(n): n for n in _tal[C]}
    out, bad = {}, []
    for t, digits in enumerate(code.replace('_t0', '').split('-'), 1):
        order = _wh[cls.lower()][t - 1]
        for i, ch in enumerate(digits):
            if i >= len(order): bad.append(f't{t} extra digit'); continue
            slug, mx = order[i].rsplit(':', 1)
            r = int(ch)
            if not r: continue
            n = names.get(slug)
            if not n: bad.append(f'unknown {slug}'); continue
            if r > int(mx): bad.append(f'{n} {r}>{mx}')
            out[n] = r
    return out, bad
