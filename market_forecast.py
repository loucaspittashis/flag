"""
Price forecasts: where will an item's price be in 24 hours?

A small model learned from each auction house's own hourly history (no AI
service, no cost). Every sync it re-learns three effects from the last days:

  1. pull to normal - prices far from their usual (7-day median) level tend
     to move back towards it
  2. supply         - fewer units listed than usual pushes the price up,
     a flood of units pushes it down
  3. momentum       - how the price moved in the last 24 hours

It then checks itself: on the history it did NOT learn from, how often did
it get the direction right? Only forecasts in a range where it was right
often enough are shown in game, with that hit rate as "how sure".

    python market_forecast.py sync_data/price_history_eu_1_113.json   # backtest report
"""
import json
import math
import random
import sys

DAY = 86400
MIN_HISTORY = 2 * DAY        # need 2 days of points before an item can be forecast
MIN_QTY = 5                  # thin markets (a few listings) are random - skip them
CLIP = 1.0                   # log-change limits (x2.7): ignore troll prices
SHOW_MIN_PCT = 5             # only forecasts of at least +-5% are shown
SHOW_MIN_HIT = 0.6           # ...and only if that size of forecast was right 60%+ of the time
BUCKETS = [(0.05, 0.15), (0.15, 0.30), (0.30, 9.0)]   # |forecast| ranges for the hit rates


def _clip(x):
    return max(-CLIP, min(CLIP, x))


def _median(vals):
    s = sorted(vals)
    n = len(s)
    if not n:
        return None
    return s[n // 2] if n % 2 else (s[n // 2 - 1] + s[n // 2]) / 2


def _point_at(points, ts, tolerance=3 * 3600):
    """The point closest to time ts (within tolerance), or None."""
    best = None
    for p in points:
        d = abs(p[0] - ts)
        if d <= tolerance and (best is None or d < abs(best[0] - ts)):
            best = p
    return best


def features(points, i):
    """Features at point i (or None): deviation from the 7-day median price,
    supply vs usual, 24h momentum. points = [[ts, price, qty, ...], ...]."""
    now = points[i]
    ts, price, qty = now[0], now[1], now[2]
    if price <= 0 or qty < MIN_QTY or ts - points[0][0] < MIN_HISTORY:
        return None
    week = [p for p in points[:i + 1] if ts - p[0] <= 7 * DAY and p[1] > 0]
    if len(week) < 24:
        return None
    med_price = _median([p[1] for p in week])
    med_qty = _median([p[2] for p in week]) or 1
    ago = _point_at(points[:i], ts - DAY)
    if not ago or ago[1] <= 0:
        return None
    return [
        _clip(math.log(med_price / price)),            # 1. below normal -> positive
        _clip(math.log(max(qty, 1) / max(med_qty, 1))),  # 2. more supply than usual -> positive
        _clip(math.log(price / ago[1])),               # 3. momentum
    ]


def samples(history, step=6):
    """(features, actual 24h log change) pairs from a whole house's history."""
    out = []
    for points in history.values():
        if len(points) < 60:
            continue
        for i in range(0, len(points), step):
            x = features(points, i)
            if not x:
                continue
            later = _point_at(points[i + 1:], points[i][0] + DAY)
            if not later or later[1] <= 0:
                continue
            out.append((x, _clip(math.log(later[1] / points[i][1]))))
    return out


def fit(data):
    """Least squares y = w . x (no intercept: no change is the baseline)."""
    n = 3
    xtx = [[0.0] * n for _ in range(n)]
    xty = [0.0] * n
    for x, y in data:
        for a in range(n):
            xty[a] += x[a] * y
            for b in range(n):
                xtx[a][b] += x[a] * x[b]
    for a in range(n):
        xtx[a][a] += 1e-6 + 0.01 * len(data) / 1000   # a little ridge: keeps weights sane
    # solve 3x3 with Gaussian elimination
    m = [row[:] + [xty[k]] for k, row in enumerate(xtx)]
    for c in range(n):
        piv = max(range(c, n), key=lambda r: abs(m[r][c]))
        m[c], m[piv] = m[piv], m[c]
        if abs(m[c][c]) < 1e-12:
            return [0.0] * n
        for r in range(n):
            if r != c:
                f = m[r][c] / m[c][c]
                for k in range(c, n + 1):
                    m[r][k] -= f * m[c][k]
    return [m[k][n] / m[k][k] for k in range(n)]


def predict(w, x):
    return sum(a * b for a, b in zip(w, x))


def hit_rates(w, data):
    """For each |forecast| bucket: (count, share where the direction was right)."""
    rates = []
    for lo, hi in BUCKETS:
        n = right = 0
        for x, y in data:
            p = predict(w, x)
            if lo <= abs(p) < hi:
                n += 1
                if (p > 0) == (y > 0) and abs(y) > 0.01:
                    right += 1
        rates.append((n, right / n if n else 0.0))
    return rates


def train(history, seed=1):
    """Learn on 70% of the items, measure on the other 30%.
    Returns (weights, hit rates per bucket, number of test samples)."""
    keys = sorted(history)
    random.Random(seed).shuffle(keys)
    cut = int(len(keys) * 0.7)
    train_h = {k: history[k] for k in keys[:cut]}
    test_h = {k: history[k] for k in keys[cut:]}
    tr, te = samples(train_h), samples(test_h)
    if len(tr) < 500 or len(te) < 200:
        return None, None, 0
    w = fit(tr)
    return w, hit_rates(w, te), len(te)


def forecast_all(history, model):
    """{itemID: (forecast %, hit rate %)} for items worth showing."""
    w, rates, _ = model
    if not w:
        return {}
    out = {}
    for key, points in history.items():
        if not points:
            continue
        x = features(points, len(points) - 1)
        if not x:
            continue
        p = predict(w, x)
        for (lo, hi), (n, hit) in zip(BUCKETS, rates):
            if lo <= abs(p) < hi and n >= 30 and hit >= SHOW_MIN_HIT:
                pct = round((math.exp(p) - 1) * 100)
                if abs(pct) >= SHOW_MIN_PCT:
                    out[int(key)] = (pct, round(hit * 100))
                break
    return out


def naive_rate(data):
    """How often 'the price goes back toward normal' alone gets the direction right."""
    n = right = 0
    for x, y in data:
        if abs(x[0]) >= 0.05 and abs(y) > 0.01:
            n += 1
            right += (x[0] > 0) == (y > 0)
    return right / n if n else 0


if __name__ == "__main__":
    hist = json.load(open(sys.argv[1], encoding="utf-8"))
    w, rates, n = train(hist)
    if not w:
        print("not enough history to train")
        sys.exit()
    print("weights (pull to normal, supply, momentum):", [round(v, 3) for v in w])
    print("test samples:", n)
    for (lo, hi), (cnt, hit) in zip(BUCKETS, rates):
        print(f"  forecast {lo*100:.0f}-{min(hi, 9)*100:.0f}%: {cnt} cases, direction right {hit*100:.0f}%")
    keys = sorted(hist)
    random.Random(1).shuffle(keys)
    test = samples({k: hist[k] for k in keys[int(len(keys) * 0.7):]})
    print(f"  (rule 'back to normal' alone: {naive_rate(test)*100:.0f}%)")
    fc = forecast_all(hist, (w, rates, n))
    print("items with a forecast shown:", len(fc))
