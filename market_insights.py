"""
Forever Gold Router - market_insights.py

Extra analyses run by sync_trends.py on the downloaded auction data.
Each function is independent; tweak the numbers in the SETTINGS block.

  ladder()        how many units are listed below a given price ("undercut wall")
  expiring_pct()  share of an item's supply that expires within ~2 hours
  best_hour()     hour of the day when an item's price is usually highest
  find_gaps()     price gaps between your faction AH and Blackwater (neutral)
  find_snipes()   gear listed far below what that version really sells for
  best_to_farm()  items that sell the most gold per day
  find_crafts()   profitable crafts (materials cost vs crafted item price)
"""
import time
from statistics import median

# =====================================================================
#  SETTINGS
# =====================================================================
LADDER_STEPS = (1.00, 1.05, 1.10, 1.20, 1.50)  # price levels vs market price
EXPIRING_ALERT = 40          # % of supply expiring soon that counts as "supply dropping"
EXPIRING_MIN_QTY = 20        # ignore tiny markets

FACTION_CUT = 0.05           # Horde/Alliance AH cut
NEUTRAL_CUT = 0.15           # Blackwater AH cut
GAP_MIN_MARGIN = 0.15        # gap must earn at least 15% on what you spend...
GAP_MIN_PROFIT = 10000       # ...and at least 1 gold in total
GAP_MIN_TARGET_QTY = 5       # the selling side must have real listings
GAP_MAX_UNITS = 200          # never count more than this many units
GAP_SALES_SHARE = 0.5        # buy at most half a day of the selling AH's sales
GAP_UNKNOWN_UNITS = 20       # until sales are measured (12h of syncs), assume at most this many sell per day
GAP_MAX_RATIO = 2.5          # ignore "gaps" where one side is >2.5x the other (troll asking prices)

SNIPE_MAX_RATIO = 0.5        # listed at <= 50% of what the same version really sells for
SNIPE_MIN_SAVING = 10000     # at least 1 gold below usual

FARM_MIN_SOLD = 10           # sold at least this many units in 24h

CRAFT_MIN_PROFIT = 5000      # 50 silver per craft
CRAFT_MIN_MARGIN = 0.15      # 15% over material cost
CRAFT_MIN_LISTED = 3         # crafted item must actually be on the AH
RECIPE_CACHE_DAYS = 7        # re-download the recipe list weekly

LIST_SIZE = 12               # entries per list shown in-game

FARM_PER_BRACKET = 12        # best open-world mobs kept per 5-level bracket
FARM_RARES_PER_BRACKET = 6   # best rare spawns kept per 5-level bracket (separate list)
FARM_INSTANCE_SPOTS = 30     # best dungeon/raid mobs kept
FARM_DROPS_PER_MOB = 8       # drops sent to the addon per mob


# =====================================================================
#  Real sale prices
#  The sync sees which auctions sold each hour (sync_trends.estimate_sold).
#  Their prices are kept for SALE_DAYS, per item and per version, so lists
#  compare with what an item really SELLS for - never with asking prices
#  that sit on the AH unsold, and never one version with another.
# =====================================================================
SALE_DAYS = 14               # sales older than this are forgotten
SALE_MIN_SALES = 3           # fewer sales than this = price not known (item left out)
SALE_KEEP = 80               # newest sales kept per key


def version_key(item_id, variant):
    """Ledger key of one version: "itemID:bonus.bonus" ("itemID:" = no bonus list)."""
    return f"{item_id}:{variant or ''}"


def update_sale_ledger(ledger, sales, now):
    """sales = [(itemID, variant or None, unit price, units)], variant None =
    version not known (older snapshot): then only the all-versions key.
    Returns the ledger, trimmed to SALE_DAYS and SALE_KEEP."""
    for item_id, variant, price, units in sales:
        if not price or units <= 0:
            continue
        rec = [int(now), int(price), int(units)]
        ledger.setdefault(str(item_id), []).append(rec)
        if variant is not None:
            ledger.setdefault(version_key(item_id, variant), []).append(rec)
    cutoff = now - SALE_DAYS * 86400
    out = {}
    for key, recs in ledger.items():
        recs = [r for r in recs if r[0] >= cutoff][-SALE_KEEP:]
        if recs:
            out[key] = recs
    return out


def sale_price(ledger, key, now=None):
    """(typical sale price, number of sales) from the ledger, or None when
    fewer than SALE_MIN_SALES were seen - unknown, never guessed.
    Typical = the unit-weighted median: half the units sold at or below it."""
    recs = ledger.get(key) if ledger else None
    if not recs:
        return None
    if now:
        recs = [r for r in recs if r[0] >= now - SALE_DAYS * 86400]
    if len(recs) < SALE_MIN_SALES:
        return None
    recs = sorted(recs, key=lambda r: r[1])
    total = sum(r[2] for r in recs)
    seen = 0
    for _, price, units in recs:
        seen += units
        if seen * 2 >= total:
            return price, len(recs)
    return recs[-1][1], len(recs)


def _name(cache, item_id):
    return (cache.get(str(item_id)) or {}).get("name")


# =====================================================================
#  Per-item extras
# =====================================================================
def ladder(entries, market):
    """Units listed strictly below market * step, for each LADDER_STEPS."""
    return [sum(q for p, q, _, _ in entries if p < market * step) for step in LADDER_STEPS]


def expiring_pct(entries):
    total = sum(q for _, q, _, _ in entries)
    if total < EXPIRING_MIN_QTY:
        return None
    soon = sum(q for _, q, _, tl in entries if tl in ("SHORT", "MEDIUM"))
    pct = round(soon / total * 100)
    return pct if pct >= EXPIRING_ALERT else None


def best_hour(points):
    """points = [[ts, price, qty, sold], ...]. Needs 3+ days of history.
    Returns the local hour (0-23) with the highest average price relative to
    that day's average, or None if there is no clear pattern (< 5%)."""
    if not points or points[-1][0] - points[0][0] < 3 * 86400:
        return None
    by_day = {}
    for ts, price, *_ in points:
        lt = time.gmtime(ts)          # UTC: the addon converts to the player's clock
        by_day.setdefault((lt.tm_year, lt.tm_yday), []).append((lt.tm_hour, price))
    ratios = {}
    for day in by_day.values():
        avg = sum(p for _, p in day) / len(day)
        if avg <= 0:
            continue
        for hour, price in day:
            ratios.setdefault(hour, []).append(price / avg)
    if len(ratios) < 6:
        return None
    hour_avg = {h: sum(r) / len(r) for h, r in ratios.items()}
    best = max(hour_avg, key=hour_avg.get)
    return best if hour_avg[best] >= 1.05 else None


SHOCK_MIN_USUAL = 20        # only markets with real supply (20+ units usually listed)
SHOCK_FLOOD = 2.5           # 2.5x the usual supply = flooded
SHOCK_BUYOUT = 0.35         # a third of the usual supply or less = bought out


def supply_shock(points, now):
    """Sudden supply change vs the last 24 hours, from the newest point:
    ("buyout", usual qty) / ("flood", usual qty) / None.
    points = [[ts, price, qty, ...], ...] - the last point is "now"."""
    if len(points) < 6:
        return None
    qty = points[-1][2]
    before = [p[2] for p in points[:-1] if now - p[0] <= 86400]
    if len(before) < 5:
        return None
    usual = sorted(before)[len(before) // 2]
    if usual < SHOCK_MIN_USUAL:
        return None
    if qty >= usual * SHOCK_FLOOD and qty - usual >= 20:
        return "flood", int(usual)
    if qty <= usual * SHOCK_BUYOUT:
        return "buyout", int(usual)
    return None


def best_day(points):
    """Day of the week (1 = Sunday ... 7 = Saturday, like Lua's date) when the item
    sells best: most units sold per snapshot, weighted by price vs the week's
    average. Needs 6+ different days of history; None if no clear winner (< 8%)."""
    if not points or points[-1][0] - points[0][0] < 6 * 86400:
        return None
    prices = [p[1] for p in points if p[1] > 0]
    if not prices:
        return None
    avg_price = sum(prices) / len(prices)
    days = {}
    for pt in points:
        ts, price = pt[0], pt[1]
        sold = pt[3] if len(pt) > 3 else 0
        wd = (time.gmtime(ts).tm_wday + 1) % 7 + 1      # Monday=0 -> 2 ... Sunday=6 -> 1
        d = days.setdefault(wd, [0.0, 0])
        d[0] += (sold or 0) * (price / avg_price if avg_price else 1)
        d[1] += 1
    if len(days) < 6:
        return None
    rate = {wd: v[0] / v[1] for wd, v in days.items() if v[1]}
    mean = sum(rate.values()) / len(rate)
    if mean <= 0:
        return None
    best = max(rate, key=rate.get)
    return best if rate[best] >= mean * 1.08 else None


# =====================================================================
#  Blackwater (neutral) price gaps
# =====================================================================
def _gap(buy_entries, buy_market, sell_market, sell_qty, sell_cut, sell_daily, buy_qty, buy_daily=None):
    """Buy the cheap units on one AH, sell at the other AH's market price.
    sell_daily = units the selling AH sells per day (None = not known yet):
    we only count as many units as that market can absorb in a day."""
    if sell_qty < GAP_MIN_TARGET_QTY:
        return None
    if buy_market <= 0 or sell_market > buy_market * GAP_MAX_RATIO:
        return None  # one side is a fantasy price - nobody will pay it
    if sell_daily == 0:
        return None  # nobody is buying it on the selling side
    # What the selling AH can really take: half a day of its sales, and never more
    # than half of what is listed there now (more would crash the price).
    # Until sales are measured: at most GAP_UNKNOWN_UNITS.
    room = max(1, -(-sell_qty // 2))
    if sell_daily is not None:
        max_units = min(GAP_MAX_UNITS, max(1, int(sell_daily * GAP_SALES_SHARE)), room)
    else:
        max_units = min(GAP_MAX_UNITS, GAP_UNKNOWN_UNITS, room)
    net_sell = sell_market * (1 - sell_cut)
    max_buy = net_sell / (1 + GAP_MIN_MARGIN)
    cheap = sorted((p, q) for p, q, _, _ in buy_entries if p <= max_buy)
    units, cost, profit = 0, 0, 0
    for p, q in cheap:
        take = min(q, max_units - units)
        if take <= 0:
            break
        units += take
        cost += p * take
        profit += (net_sell - p) * take
    if units == 0 or profit < GAP_MIN_PROFIT:
        return None
    return {"buy": int(cost / units), "sell": int(sell_market), "qty": units, "profit": int(profit),
            "buyListed": buy_qty, "sellListed": sell_qty,
            "sellSold": sell_daily if sell_daily is not None else -1,   # -1 = not known yet
            "buySold": buy_daily if buy_daily is not None else -1}


def _has_versions(entries, variants):
    """True when the listings are of more than one version (random suffix
    "of the Monkey" / "of the Eagle", item level...). The Blizzard API gives
    each version its own bonus list on the same item ID."""
    return len({variants.get(e[2]) for e in entries}) > 1


def find_gaps(home, home_market, neutral, neutral_market, home_name, cache, home_sales=None, neutral_sales=None,
              variants=None, ledger=None, now=None):
    """home/neutral = listings dicts; *_market = {itemID: (price, qty)};
    *_sales = {itemID: units sold per day or None};
    variants = {auction id: bonus list} (versions of the same item ID).
    Gear that comes in versions is left out: its prices mix versions, so a
    cheap "of the Monkey" on Blackwater looked like a gap against an
    "of the Eagle" price at home - a price you can't sell at."""
    home_sales, neutral_sales = home_sales or {}, neutral_sales or {}
    variants = variants or {}
    gaps = []
    for item_id in set(home) & set(neutral):
        if _has_versions(home[item_id] + neutral[item_id], variants):
            continue
        hp, hq = home_market[item_id]
        # the sell side never counts on more than the item really sold for at
        # home lately; not enough sales seen = price not known, left out
        if ledger is not None:
            known = sale_price(ledger, str(item_id), now)
            if not known:
                continue
            hp = min(hp, known[0])
        np_, nq = neutral_market[item_id]
        g = _gap(neutral[item_id], np_, hp, hq, FACTION_CUT, home_sales.get(item_id), nq,
                 neutral_sales.get(item_id))    # buy Blackwater -> sell home
        if g:
            g.update(itemID=item_id, buyAt="Blackwater", sellAt=home_name)
            gaps.append(g)
        # (no "buy here, sell on Blackwater": few players buy on Blackwater)
    for g in gaps:
        g["name"] = _name(cache, g["itemID"])
    gaps.sort(key=lambda g: g["profit"], reverse=True)
    return gaps[:LIST_SIZE]


# =====================================================================
#  Gear snipes
# =====================================================================
def find_snipes(listings, commodity_ids, cache, variants=None, ledger=None, now=None):
    """Gear listed at half (or less) of what THAT version really sells for.
    The price to beat is the typical SALE price of the same version over the
    last two weeks (and never more than the other listings of that version
    ask now). An item with too few recorded sales is left out: an asking
    price nobody pays, or another version's price, is not a deal."""
    variants, ledger = variants or {}, ledger or {}
    snipes = []
    for item_id, entries in listings.items():
        if item_id in commodity_ids:
            continue
        groups = {}
        for e in entries:
            key = ".".join(str(b) for b in variants.get(e[2], ()))
            groups.setdefault(key, []).append(e[0])
        best = None
        for key, prices in groups.items():
            known = sale_price(ledger, version_key(item_id, key), now)
            if not known:
                continue
            sells, n = known
            prices = sorted(prices)
            cheapest, others = prices[0], prices[1:]
            usual = min(sells, median(others)) if len(others) >= 2 else sells
            if cheapest <= usual * SNIPE_MAX_RATIO and usual - cheapest >= SNIPE_MIN_SAVING:
                s = {"itemID": item_id, "name": _name(cache, item_id), "price": int(cheapest),
                     "usual": int(usual), "saving": int(usual - cheapest), "sold": n}
                if not best or s["saving"] > best["saving"]:
                    best = s
        if best:
            snipes.append(best)
    snipes.sort(key=lambda s: s["saving"], reverse=True)
    return snipes[:LIST_SIZE]


# =====================================================================
#  AH flips: cheap units of a fast-selling item, resold at its usual price
# =====================================================================
FLIP_MIN_HISTORY = 12        # need this many hourly points (about half a day)
FLIP_MIN_SOLD = 10           # stackable items must sell at least this many per day
FLIP_MIN_SOLD_GEAR = 2       # gear and other single items: at least this many per day
FLIP_MARGIN = 0.20           # buy only units that still earn 20%+ after the AH cut
FLIP_MIN_PROFIT = 5000       # at least 50 silver in total
FLIP_SALES_SHARE = 0.5       # never buy more than half a day's sales
FLIP_DEPTH = 0.25            # "normal" price = price at 25% of the listed units
AH_CUT = 0.05


FLIP_GEAR_MIN_SAME = 5       # gear: at least this many listings of the SAME version


def _flip(entries, usual, max_units):
    """Cheap units below the resell price -> (sell, maxBuy, units, cost, profit)."""
    entries = sorted(entries, key=lambda e: e[0])
    total = sum(q for _, q, _, _ in entries)
    depth, seen = None, 0
    for price, qty, _, _ in entries:
        seen += qty
        if seen >= total * FLIP_DEPTH:
            depth = price
            break
    sell = int(min(usual, depth) if usual else depth)
    net = sell * (1 - AH_CUT)
    max_buy = net / (1 + FLIP_MARGIN)
    units, cost, profit = 0, 0, 0
    for price, qty, _, _ in entries:
        if price > max_buy or units >= max_units:
            break
        take = min(qty, max_units - units)
        units += take
        cost += price * take
        profit += (net - price) * take
    return sell, max_buy, units, cost, profit


def find_ah_flips(listings, items, history, commodity_ids, cache, now, variants=None, ledger=None):
    """Units listed well below the item's normal price, on items that sell
    every day. Resell price = the LOWER of the 3-day median and the price
    where a quarter of today's listings start (so a market that simply
    crashed is not mistaken for a bargain).
    Gear: the same item ID comes in versions (suffixes, item levels) with very
    different prices, so each version is only compared with itself."""
    variants = variants or {}
    flips = []
    for item_id, entries in listings.items():
        d = items.get(item_id)
        commodity = item_id in commodity_ids
        need = FLIP_MIN_SOLD if commodity else FLIP_MIN_SOLD_GEAR
        if not entries or not d or (d.get("sold") or 0) < need:
            continue
        max_units = int(min(d["sold"] * FLIP_SALES_SHARE, 200))
        if commodity:
            points = [p for p in history.get(str(item_id), []) if now - p[0] <= 3 * 86400]
            if len(points) < FLIP_MIN_HISTORY:
                continue
            groups = {None: entries}
            usual = median(p[1] for p in points)
            if ledger is not None:      # never resell above what it really sold for
                known = sale_price(ledger, str(item_id), now)
                if not known:
                    continue
                usual = min(usual, known[0])
        else:
            groups = {}
            for e in entries:
                groups.setdefault(variants.get(e[2]), []).append(e)
            usual = None   # history mixes all versions: use today's listings of that version only
        best = None
        for key, group in groups.items():
            if not commodity and len(group) < FLIP_GEAR_MIN_SAME:
                continue
            resell = usual
            if not commodity and ledger is not None:
                # this version's real sale price; too few sales = not known, skip it
                known = sale_price(ledger, version_key(item_id, ".".join(str(b) for b in (key or ()))), now)
                if not known:
                    continue
                resell = known[0]
            sell, max_buy, units, cost, profit = _flip(group, resell, max_units)
            if units and profit >= FLIP_MIN_PROFIT and (not best or profit > best["profit"]):
                best = {"itemID": item_id, "name": _name(cache, item_id), "buy": int(cost / units),
                        "maxBuy": int(max_buy), "sell": sell, "qty": units, "profit": int(profit),
                        "sold": int(d["sold"]), "gear": 0 if commodity else 1}
        if best:
            flips.append(best)
    flips.sort(key=lambda f: f["profit"], reverse=True)
    return flips[:LIST_SIZE]


# =====================================================================
#  Best items to farm
# =====================================================================
def best_to_farm(items, history, commodity_ids, cache, now):
    farm = []
    for item_id, d in items.items():
        if item_id not in commodity_ids or d["velocity"] == "UNKNOWN":
            continue
        points = history.get(str(item_id), [])
        sold = sum(p[3] for p in points if now - p[0] <= 86400 and len(p) > 3)
        if sold < FARM_MIN_SOLD:
            continue
        farm.append({"itemID": item_id, "name": _name(cache, item_id), "price": d["price"],
                     "sold": sold, "gold": d["price"] * sold})
    farm.sort(key=lambda f: f["gold"], reverse=True)
    return farm[:LIST_SIZE]


# =====================================================================
#  Crafting profit
# =====================================================================
def load_recipes(api, path, load_json, save_json):
    """All recipes with their materials, cached for RECIPE_CACHE_DAYS."""
    cached = load_json(path, {})
    if cached.get("time", 0) > time.time() - RECIPE_CACHE_DAYS * 86400 and cached.get("recipes"):
        return cached["recipes"]
    print("  downloading recipe list (first run / weekly, takes a few minutes)...")
    recipes = {}
    index = api.get("/data/wow/profession/index", namespace=api.static_ns)
    for prof in index.get("professions", []):
        detail = api.get(f"/data/wow/profession/{prof['id']}", namespace=api.static_ns, allow_404=True) or {}
        for tier in detail.get("skill_tiers", []):
            t = api.get(f"/data/wow/profession/{prof['id']}/skill-tier/{tier['id']}",
                        namespace=api.static_ns, allow_404=True) or {}
            for cat in t.get("categories", []):
                for r in cat.get("recipes", []):
                    data = api.get(f"/data/wow/recipe/{r['id']}", namespace=api.static_ns, allow_404=True)
                    if not data or not data.get("crafted_item") or not data.get("reagents"):
                        continue
                    made = data.get("crafted_quantity", {})
                    recipes[str(r["id"])] = {
                        "profession": prof["name"],
                        "item": data["crafted_item"]["id"],
                        "name": data["crafted_item"].get("name"),
                        "made": made.get("value") or made.get("minimum") or 1,
                        "reagents": [[x["reagent"]["id"], x["quantity"]] for x in data["reagents"]],
                    }
        print(f"    {prof['name']}: done ({len(recipes)} recipes so far)")
    save_json(path, {"time": int(time.time()), "recipes": recipes})
    return recipes


def vendor_buy_price(api, cache, item_id):
    """NPC purchase price for materials that are not on the AH (thread, vials...)."""
    entry = cache.setdefault(str(item_id), {})
    if "buy" not in entry:
        data = api.get(f"/data/wow/item/{item_id}", namespace=api.static_ns, allow_404=True) or {}
        entry["buy"] = data.get("purchase_price", 0)
        entry.setdefault("name", data.get("name"))
        entry.setdefault("sell", data.get("sell_price", 0))
    return entry["buy"]


def find_crafts(api, recipes, market, cache, sales=None):
    """market = {itemID: (price, qty)} for your AH; sales = {itemID: sold per day or None}."""
    sales = sales or {}
    crafts = []
    for r in recipes.values():
        out = market.get(r["item"])
        if not out or out[1] < CRAFT_MIN_LISTED:
            continue
        cost, ok, mats = 0, True, []
        for reagent_id, qty in r["reagents"]:
            if reagent_id in market:
                unit = market[reagent_id][0]
            else:
                unit = vendor_buy_price(api, cache, reagent_id)   # sold by NPC vendors
                if not unit:
                    ok = False
                    break
            cost += unit * qty
            mats.append(f"{reagent_id}:{qty}:{int(unit)}")
        if not ok or cost <= 0:
            continue
        value = out[0] * r["made"] * (1 - FACTION_CUT)
        profit = value - cost
        if profit >= CRAFT_MIN_PROFIT and profit >= cost * CRAFT_MIN_MARGIN:
            sold = sales.get(r["item"])
            crafts.append({"itemID": r["item"], "name": r["name"], "profession": r["profession"],
                           "cost": int(cost), "value": int(value), "profit": int(profit),
                           "made": r["made"], "listed": out[1],
                           "sold": sold if sold is not None else -1,     # -1 = not measured yet
                           "mats": ",".join(mats)})                      # "itemID:qty:unitPrice,..."
    best = {}  # several recipes can make the same item - keep the most profitable
    for c in crafts:
        if c["itemID"] not in best or c["profit"] > best[c["itemID"]]["profit"]:
            best[c["itemID"]] = c
    crafts = sorted(best.values(), key=lambda c: c["profit"], reverse=True)
    return crafts[:LIST_SIZE]


# =====================================================================
#  Farming spots: gold per kill for every mob
# =====================================================================
def item_value(item_id, market, cache):
    """What one item is worth to you: AH price after the cut, or vendor if higher."""
    ah = market[item_id][0] * (1 - FACTION_CUT) if item_id in market else 0
    vendor = (cache.get(str(item_id)) or {}).get("sell", 0) or 0
    return max(ah, vendor)


def is_rare(n):
    """A rare spawn, or a mob with one single spawn point in the world (a named
    mob such as Baron Charr, a world boss or a quest target): never a farm spot."""
    if n.get("rare"):
        return True
    return not n.get("instance") and len(n.get("spawns") or []) == 1


def farm_spots(farm_db, market, cache):
    """farm_db = output of build_farm_db.py. Returns the best mobs to farm,
    a dozen per 5-level bracket plus the best dungeon/raid mobs."""
    spots = []
    for npc_id, n in (farm_db.get("npcs") or {}).items():
        drops = []
        for item_id, chance in (n.get("drops") or {}).items():
            if not chance:
                continue
            value = item_value(int(item_id), market, cache) * chance / 100
            drops.append((value, int(item_id), chance))
        drops.sort(reverse=True)
        gpk = (n.get("gold") or 0) + sum(v for v, _, _ in drops)
        if gpk <= 0:
            continue
        spawn = (n.get("spawns") or [[None, None]])[0]
        spots.append({
            "npcID": int(npc_id), "name": n.get("name"), "zoneName": n.get("zoneName"),
            "uiMapID": n.get("uiMapID"), "x": spawn[0], "y": spawn[1],
            "minLevel": n.get("minLevel"), "maxLevel": n.get("maxLevel"),
            "elite": bool(n.get("elite")), "instance": bool(n.get("instance")), "rare": is_rare(n),
            "gold": int(n.get("gold") or 0), "gpk": int(gpk),
            "drops": [{"itemID": i, "chance": round(c, 2)} for _, i, c in drops[:FARM_DROPS_PER_MOB]],
        })
    spots.sort(key=lambda s: s["gpk"], reverse=True)
    keep, per_bracket, instances = [], {}, 0
    for s in spots:
        if s["instance"]:
            if instances < FARM_INSTANCE_SPOTS:
                keep.append(s); instances += 1
            continue
        # rare spawns are counted separately so they don't push normal mobs out
        bracket = (s["rare"], ((s["maxLevel"] or 1) - 1) // 5)
        limit = FARM_RARES_PER_BRACKET if s["rare"] else FARM_PER_BRACKET
        if per_bracket.get(bracket, 0) < limit:
            keep.append(s); per_bracket[bracket] = per_bracket.get(bracket, 0) + 1
    return keep


# =====================================================================
#  Gathering: mining veins and herbs, value per node at your AH prices
# =====================================================================
GATHER_DROPS_PER_NODE = 6    # drops sent to the addon per node


def gather_spots(gather_db, market, cache):
    """One row per (node type, zone): how much one node is worth and how many
    spawn points the zone has. Instance spots are left out."""
    nodes = gather_db.get("nodes") or {}
    rows = []
    for spot in gather_db.get("spots") or []:
        if spot.get("instance") or not spot.get("points"):
            continue
        node = nodes.get(str(spot["node"]))
        if not node or not node.get("drops"):
            continue
        loots = node.get("loots") or 1
        drops = []
        for item_id, d in node["drops"].items():
            chance, avg = d[0], d[1]
            if len(d) > 2 and d[2]:
                continue   # only drops under special conditions - leave out
            value = item_value(int(item_id), market, cache) * chance / 100 * avg * loots
            drops.append((value, int(item_id), chance, avg))
        drops.sort(reverse=True)
        per_node = sum(v for v, _, _, _ in drops)
        if per_node <= 0:
            continue
        x, y = spot["points"][0]
        rows.append({
            "node": spot["node"], "name": node["name"], "kind": node["kind"], "skill": node.get("skill"),
            "zoneName": spot.get("zoneName"), "uiMapID": spot.get("uiMapID"), "count": spot.get("count", 0),
            "x": x, "y": y, "loots": loots, "value": int(per_node),
            "drops": [{"itemID": i, "chance": c, "avg": a} for _, i, c, a in drops[:GATHER_DROPS_PER_NODE]],
        })
    rows.sort(key=lambda r: r["value"], reverse=True)
    return rows


def add_skinning(spots, gather_db):
    """Attach skinning loot (if the mob can be skinned) to farming spots."""
    skins = (gather_db or {}).get("skinning") or {}
    for s in spots:
        skin = skins.get(str(s["npcID"]))
        if skin:
            s["skin"] = [{"itemID": int(i), "chance": d[0], "avg": d[1]} for i, d in skin.items()]
    return spots


# =====================================================================
#  Where to get an item (for the "Best to farm" list)
# =====================================================================
def item_sources(farm_db, gather_db, recipes, de_db):
    """{itemID: {"text", "uiMapID", "x", "y"}} - the best place to get each item.
    Preference: gathering node (most spawns) > skinning > mob drop > crafted > disenchant."""
    src = {}

    def offer(item_id, score, text, umap=None, x=None, y=None):
        cur = src.get(item_id)
        if not cur or score > cur["score"]:
            src[item_id] = {"score": score, "text": text, "uiMapID": umap, "x": x, "y": y}

    nodes = (gather_db or {}).get("nodes") or {}
    for spot in (gather_db or {}).get("spots") or []:
        if spot.get("instance") or not spot.get("points"):
            continue
        node = nodes.get(str(spot["node"])) or {}
        verb = "Mine" if node.get("kind") == "mining" else "Herb"
        x, y = spot["points"][0]
        for item_id, d in (node.get("drops") or {}).items():
            main = d[0] >= 5            # main product vs a rare find (gems, Arcane Crystal)
            note = f"{spot.get('count', 0)} spawns" + ("" if main else f", {d[0]:g}% per node")
            offer(int(item_id), (3000 if main else 1500) + spot.get("count", 0),
                  f"{verb}: {node.get('name')} - {spot.get('zoneName')} ({note})",
                  spot.get("uiMapID"), x, y)

    npcs = (farm_db or {}).get("npcs") or {}
    for npc_id, items in ((gather_db or {}).get("skinning") or {}).items():
        n = npcs.get(str(npc_id))
        if not n or n.get("instance") or not n.get("spawns"):
            continue
        x, y = n["spawns"][0]
        for item_id, d in items.items():
            if d[0] >= 10:
                offer(int(item_id), 2000 + d[0], f"Skin: {n.get('name')} - {n.get('zoneName')} ({d[0]:.0f}%)",
                      n.get("uiMapID"), x, y)

    for npc_id, n in npcs.items():
        if n.get("instance") or is_rare(n) or not n.get("spawns"):
            continue
        x, y = n["spawns"][0]
        for item_id, chance in (n.get("drops") or {}).items():
            if chance and chance >= 3:
                offer(int(item_id), 1000 + chance, f"Drops: {n.get('name')} - {n.get('zoneName')} ({chance:.0f}%)",
                      n.get("uiMapID"), x, y)

    for r in (recipes or {}).values():
        offer(int(r["item"]), 500, f"Crafted ({r.get('profession')})")

    for mats in ((de_db or {}).get("groups") or {}).values():
        for m in mats:
            offer(int(m[0]), 100, "Disenchant green/blue gear")
    return src


def add_farm_sources(farm, farm_db, gather_db, recipes, de_db):
    sources = item_sources(farm_db, gather_db, recipes, de_db)
    for f in farm:
        s = sources.get(f["itemID"])
        if s:
            f["source"], f["uiMapID"], f["x"], f["y"] = s["text"], s["uiMapID"], s["x"], s["y"]
    return farm
