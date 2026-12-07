#!/usr/bin/env python3
"""
Forever Gold Router - sync_trends.py

Downloads your Auction House from Blizzard's official Web API, works out
24h price trends, estimated sales speed and below-vendor flips, and writes
the result to FLAG/MarketTrends.lua for the addon to read.

The addon itself never scans the AH in-game - all the heavy work happens
here, on your PC, so the addon stays light.

Usage:
    set BLIZZARD_CLIENT_ID=...      (Windows)   /  export BLIZZARD_CLIENT_ID=...
    set BLIZZARD_CLIENT_SECRET=...
    python sync_trends.py --list-houses
    python sync_trends.py --ruleset 2 --house 2

Run it every hour or so (Blizzard refreshes AH data about once an hour),
then /reload in-game.
"""
import argparse
import json
import os
import sys
import time
from pathlib import Path

try:
    import requests
except ImportError:
    sys.exit("This script needs 'requests'. Install it with:  pip install requests")

sys.path.insert(0, str(Path(__file__).resolve().parent))
import market_insights as mi
import market_forecast as mf   # 24h price forecasts learned from this house's history
import profession_routes as pr  # profession leveling routes at your AH prices  # noqa: E402  (extra analyses: gaps, crafting, ...)
import desktop_alerts          # noqa: E402  (Windows notifications for price alerts)

# =====================================================================
#  SETTINGS - edit these if Blizzard changes something
# =====================================================================
HERE = Path(__file__).resolve().parent

DEFAULT_REGION = "eu"                       # "eu" or "us"
DEFAULT_RULESET = 1                         # 1 = PvP (see --list-houses)
DEFAULT_HOUSE = 113                         # your Horde AH (found by matching in-game prices)
# Blackwater (neutral) AH that belongs with each faction AH. Blizzard lists
# the houses in groups of three (Alliance, Horde, Blackwater), so this is
# inferred from that order - confirm it in game like we did for 113.
NEUTRAL_HOUSE_FOR = {110: 116, 113: 116, 111: 117, 114: 117, 112: 118, 115: 118,
                     119: 121, 120: 121, 123: 125, 124: 125}
# Faction of each house (from Blizzard's house names, see --list-houses)
FACTION_OF = {110: "Alliance", 111: "Alliance", 112: "Alliance", 119: "Alliance", 123: "Alliance",
              113: "Horde", 114: "Horde", 115: "Horde", 120: "Horde", 124: "Horde"}
OAUTH_URL = "https://oauth.battle.net/token"
API_BASE = "https://{region}.api.blizzard.com"

# WoW: Forever namespaces. NOTE: not yet publicly documented by Blizzard;
# if requests return 404, check https://develop.battle.net and update here
# (or pass --namespace / --static-namespace on the command line).
DYNAMIC_NAMESPACE = "dynamic-forever-{region}"
STATIC_NAMESPACE = "static-forever-{region}"

# Endpoint paths
RULESET_INDEX_PATH = "/data/wow/ruleset/index"
HOUSE_INDEX_PATH = "/data/wow/ruleset/{ruleset}/auctions/index"
AUCTIONS_PATH = "/data/wow/ruleset/{ruleset}/auctions/{house}"
COMMODITIES_PATH = "/data/wow/ruleset/{ruleset}/auctions/{house}/commodities"
ITEM_PATH = "/data/wow/item/{item_id}"

OUTPUT_LUA = HERE / "FLAG" / "MarketTrends.lua"

# House detection in the addon: busy materials every house lists. Their exact
# listings (price + quantity) are a fingerprint of one auction house.
FINGERPRINT_ITEMS = [2589, 2592, 4306, 4338, 14047,        # cloth
                     2447, 765, 785, 2449, 2450, 3820,     # herbs
                     2770, 2771, 2772, 10620, 2840,         # ores, copper bar
                     2318, 2319, 4234, 4304, 8170,          # leather
                     10940, 11083, 11137]                   # enchanting dust
FINGERPRINT_ROWS = 15          # cheapest price levels per item
SLIM_PRICES = 2500             # most-traded items whose price ships inside the addon
# Your installed addon - the script also writes here so /reload picks it up.
# Set to None to skip.
GAME_ADDON_DIR = Path(os.environ.get("FLAG_GAME_DIR",
                      r"C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\FLAG"))
DATA_DIR = HERE / "sync_data"                   # history + caches live here
ITEM_CACHE_FILE = DATA_DIR / "item_cache.json"  # names + vendor prices (shared)
RECIPE_CACHE_FILE = DATA_DIR / "recipes.json"   # all recipes + materials (weekly)
FARM_DB_FILE = DATA_DIR / "farm_db.json"        # mobs, locations, drop rates (build_farm_db.py)
DISENCHANT_DB_FILE = DATA_DIR / "disenchant_db.json"  # disenchant materials (build_disenchant_db.py)
GEAR_DB_FILE = DATA_DIR / "gear_db.json"              # wearable items (build_gear_db.py), for the upgrade finder
GEAR_VARIANTS = 4          # cheapest versions (suffixes) kept per gear item
GATHER_DB_FILE = DATA_DIR / "gather_db.json"    # mining/herb nodes + skinning (build_gather_db.py)
# Per auction house, so different houses never mix:
HISTORY_FILE = "price_history_{region}_{ruleset}_{house}.json"   # rolling price snapshots
LAST_SNAPSHOT_FILE = "last_snapshot_{region}_{ruleset}_{house}.json"  # auction IDs, for velocity
SALES_FILE = "sale_prices_{region}_{ruleset}_{house}.json"   # what items really sold for (14 days)

HISTORY_DAYS = 14              # keep this many days of snapshots (2 weeks: best day of the week)
MARKET_PCT = 0.15              # "market price" = average of the cheapest 15% of units
MAX_ITEM_LOOKUPS = 1500        # new item lookups per run (Blizzard allows 36,000/hour)
MAX_FLIPS = 25
MIN_FLIP_MARGIN = 0.10         # flip must pay at least 10% over the AH price...
MIN_FLIP_PROFIT = 5000         # ...and at least 50 silver in total
VELOCITY_HIGH = 0.50           # sold in 24h / listed  >= this -> HIGH
VELOCITY_NORMAL = 0.10         # >= this -> NORMAL, else SLOW
VELOCITY_HIGH_MIN_SOLD = 20    # ...and HIGH also needs at least this many sold per day
VELOCITY_NORMAL_MIN_SOLD = 5   # ...NORMAL at least this many (tiny markets are always SLOW)
TREND_MIN_QTY = 10             # trends only count with this many listed now AND 24h ago
TREND_MAX_PCT = 300            # bigger "rises" are troll prices - capped
MIN_VELOCITY_HISTORY = 12 * 3600  # seconds of history needed before judging speed
TIMEOUT = 60

# =====================================================================
#  Blizzard API client
# =====================================================================
class Blizzard:
    def __init__(self, region, client_id, client_secret, dyn_ns, static_ns):
        self.region = region
        self.base = API_BASE.format(region=region)
        self.dyn_ns = dyn_ns.format(region=region)
        self.static_ns = static_ns.format(region=region)
        self.session = requests.Session()
        self.session.headers["User-Agent"] = "ForeverGoldRouter-sync/1.0"
        self.token = self._get_token(client_id, client_secret)
        self.session.headers["Authorization"] = f"Bearer {self.token}"

    def _get_token(self, client_id, client_secret):
        r = requests.post(OAUTH_URL, data={"grant_type": "client_credentials"},
                          auth=(client_id, client_secret), timeout=TIMEOUT)
        if r.status_code != 200:
            sys.exit(f"Login to Blizzard API failed ({r.status_code}). Check your client ID/secret.")
        return r.json()["access_token"]

    def get(self, path, namespace=None, allow_404=False):
        url = self.base + path
        params = {"namespace": namespace or self.dyn_ns, "locale": "en_US"}
        for attempt in range(4):
            r = self.session.get(url, params=params, timeout=TIMEOUT)
            if r.status_code == 429:               # rate limited - wait and retry
                time.sleep(2 ** attempt)
                continue
            if r.status_code == 404 and allow_404:
                return None
            if r.status_code != 200:
                raise RuntimeError(f"{r.status_code} for {path} (namespace={params['namespace']})")
            return r.json()
        raise RuntimeError(f"Rate limited too many times on {path}")


# =====================================================================
#  Helpers
# =====================================================================
def load_json(path, default):
    try:
        return json.loads(Path(path).read_text(encoding="utf-8"))
    except (FileNotFoundError, json.JSONDecodeError):
        return default


def save_json(path, data):
    tmp = Path(str(path) + ".tmp")
    tmp.write_text(json.dumps(data, separators=(",", ":")), encoding="utf-8")
    tmp.replace(path)


def vendor_text(vendors):
    """Vendors for the addon: 'name|zone|uiMapID|x|y;...' (x/y empty when unknown)."""
    out = []
    for v in vendors or []:
        _, name, _, zone, ui_map, x, y = v
        clean = lambda t: str(t or "").replace("|", "/").replace(";", ",")
        out.append(f"{clean(name)}|{clean(zone)}|{int(ui_map or 0)}|{'' if x is None else x}|{'' if y is None else y}")
    return ";".join(out)


def lua_string(s):
    s = str(s).replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ")
    return f'"{s}"'


def find_id(obj, *keys):
    """Pull an id out of {id: 5} or {key: {href...}, id: 5} shaped JSON."""
    for k in keys:
        v = obj.get(k)
        if isinstance(v, dict) and "id" in v:
            return v["id"]
        if v is not None:
            return v
    return None


# =====================================================================
#  --list-houses
# =====================================================================
def list_houses(api):
    print(f"\nNamespace: {api.dyn_ns}\n")
    data = api.get(RULESET_INDEX_PATH, allow_404=True)
    if data is None:
        print("Ruleset index not found (404). Blizzard may use a different path/namespace.")
        print("Check https://develop.battle.net and update the SETTINGS block in this script.")
        return
    rulesets = data.get("rulesets") or data.get("results") or []
    if not rulesets:
        print("Unexpected response - raw data below so you can find the IDs:\n")
        print(json.dumps(data, indent=2)[:4000])
        return
    for rs in rulesets:
        rid = find_id(rs, "id")
        name = rs.get("name")
        if not name:  # the index only has ids; the detail page has the name
            name = (api.get(f"/data/wow/ruleset/{rid}", allow_404=True) or {}).get("name")
        if isinstance(name, dict):
            name = name.get("en_US")
        print(f"Ruleset {rid}: {name or rs.get('type', '')}")
        houses = api.get(HOUSE_INDEX_PATH.format(ruleset=rid), allow_404=True) or {}
        for h in houses.get("auctions", houses.get("houses", [])):
            hname = h.get("name")
            if isinstance(hname, dict):
                hname = hname.get("en_US")
            print(f"    house {find_id(h, 'id')}: {hname}")
    print("\nThen run:  python sync_trends.py --ruleset <ruleset id> --house <house id>")


# =====================================================================
#  Market analysis
# =====================================================================
AUCTION_VARIANT = {}   # auction id -> bonus list tuple (same item ID, different version/suffix)


def collect_listings(api, ruleset, house):
    """Return ({itemID: [(unit_price, quantity, auction_id, time_left), ...]},
               set of itemIDs that are stackable commodities)."""
    listings, commodity_ids = {}, set()

    def add(a, unit_price):
        item = a.get("item", {})
        item_id = item.get("id")
        if not item_id or not unit_price:
            return
        listings.setdefault(item_id, []).append(
            (int(unit_price), int(a.get("quantity", 1)), a.get("id"), a.get("time_left", "")))
        if item.get("bonus_lists") and a.get("id"):
            AUCTION_VARIANT[a["id"]] = tuple(item["bonus_lists"])

    auctions = api.get(AUCTIONS_PATH.format(ruleset=ruleset, house=house))
    for a in auctions.get("auctions", []):
        qty = max(1, int(a.get("quantity", 1)))
        price = a.get("unit_price") or (a.get("buyout") and a["buyout"] / qty)
        add(a, price)

    commodities = api.get(COMMODITIES_PATH.format(ruleset=ruleset, house=house), allow_404=True)
    for a in (commodities or {}).get("auctions", []):
        add(a, a.get("unit_price"))
        if a.get("item", {}).get("id"):
            commodity_ids.add(a["item"]["id"])
    return listings, commodity_ids


def variant_of(aid):
    """An auction's version ("bonus.bonus", "" = plain item), kept in the snapshot
    so a sale can be booked on the right version of gear."""
    return ".".join(str(b) for b in AUCTION_VARIANT.get(aid, ()))


def market_price(entries):
    """Average unit price of the cheapest MARKET_PCT of listed units.
    Ignores a single troll-cheap listing better than a plain minimum."""
    entries = sorted(entries, key=lambda e: e[0])
    total = sum(q for _, q, _, _ in entries)
    target = max(1, int(total * MARKET_PCT))
    taken, cost = 0, 0
    for price, qty, _, _ in entries:
        use = min(qty, target - taken)
        taken += use
        cost += price * use
        if taken >= target:
            break
    return int(cost / max(1, taken)), total


def price_24h_ago(points, now):
    """points = [[ts, price, qty, sold], ...]. Pick the snapshot closest to 24h ago."""
    best = None
    for p in points:
        age = now - p[0]
        if 6 * 3600 <= age <= 36 * 3600:
            if best is None or abs(age - 86400) < abs((now - best[0]) - 86400):
                best = p
    return best


CANCEL_PRICE_RATIO = 1.15   # vanished auctions above market x this were probably cancelled (to undercut)
REPOST_PRICE_LOW = 0.85     # a new auction of the same item and quantity at 85-99.9% of a vanished one's
REPOST_PRICE_HIGH = 0.999   # price is the seller reposting it cheaper (cancel + undercut), not a sale.
                            # Same-price stacks are left alone: on busy markets they're usually other sellers.


def estimate_sold(prev_snapshot, listings, prev_prices=None, cancelled_out=None, gap_hours=1.0,
                  commodity_ids=None, sales_out=None):
    """Units sold since the last snapshot, per item:
      * auctions that vanished (not about to expire anyway), and
      * stacks that got smaller (part of them was bought).
    Not sales:
      * vanished auctions priced well above the market (cancelled to undercut),
      * the same stack reposted a bit cheaper (cancel + repost),
      * COMMODITIES (herbs, ore, essences...): buyers always get the cheapest
        units first, so a vanished auction that was dearer than one still
        listed was cancelled, not bought.
    sales_out (a list): gets (itemID, version or None, unit price, units) of
    every sale counted, for the real-sale-price record."""
    prev_prices = prev_prices or {}
    commodity_ids = commodity_ids or set()
    current_qty = {aid: qty for entries in listings.values() for _, qty, aid, _ in entries if aid}
    current_ids = set(current_qty)
    prev_ids = {int(a) for a in prev_snapshot}
    # cheapest auction of each item that is STILL listed (it existed last time too)
    survivor_min = {}
    for aid, rec in prev_snapshot.items():
        if int(aid) in current_ids and len(rec) > 3 and rec[3]:
            item = int(rec[0])
            if item not in survivor_min or rec[3] < survivor_min[item]:
                survivor_min[item] = rec[3]
    # NEW auctions per item: (price, qty) - used to spot reposts
    fresh = {}
    for item_id, entries in listings.items():
        for price, qty, aid, _ in entries:
            if aid and aid not in prev_ids:
                fresh.setdefault(int(item_id), []).append([price, qty, False])

    def is_repost(item_id, price, qty):
        """A vanished auction that came back (same item, same quantity, about the
        same or a bit lower price) was cancelled and reposted - not sold."""
        if not price:
            return False
        for cand in fresh.get(item_id, ()):
            if not cand[2] and cand[1] == qty and price * REPOST_PRICE_LOW <= cand[0] <= price * REPOST_PRICE_HIGH:
                cand[2] = True     # each new auction explains one vanished auction
                return True
        return False

    sold = {}

    def book(rec, units):
        if sales_out is not None and len(rec) > 3 and rec[3]:
            sales_out.append((int(rec[0]), rec[4] if len(rec) > 4 else None, rec[3], units))

    for aid, rec in prev_snapshot.items():
        item_id, qty, time_left = rec[0], rec[1], rec[2]
        price = rec[3] if len(rec) > 3 else None
        # still listed: a smaller stack now = that part was bought
        if int(aid) in current_ids:
            left = current_qty.get(int(aid), qty)
            if left < qty:
                sold[int(item_id)] = sold.get(int(item_id), 0) + (qty - left)
                book(rec, qty - left)
            continue
        # listings that were about to run out (under 2h left) may have expired,
        # so they are not counted as sales
        if time_left in ("SHORT", "MEDIUM"):
            continue
        # commodities sell cheapest-first: if a cheaper one is still there, this was cancelled
        cheapest_left = survivor_min.get(int(item_id))
        if int(item_id) in commodity_ids and price and cheapest_left and price > cheapest_left * 1.001:
            if cancelled_out is not None:
                cancelled_out[int(item_id)] = cancelled_out.get(int(item_id), 0) + qty
            continue
        # after a long gap (PC off, API outage) 2-12h auctions may have expired too
        if gap_hours > 2.5 and time_left == "LONG":
            continue
        ref = prev_prices.get(int(item_id))
        if price and ref and price > ref * CANCEL_PRICE_RATIO:
            if cancelled_out is not None:
                cancelled_out[int(item_id)] = cancelled_out.get(int(item_id), 0) + qty
            continue
        if is_repost(int(item_id), price, qty):
            if cancelled_out is not None:
                cancelled_out[int(item_id)] = cancelled_out.get(int(item_id), 0) + qty
            continue
        sold[int(item_id)] = sold.get(int(item_id), 0) + qty
        book(rec, qty)
    return sold


def estimate_added(prev_snapshot, listings, prev_prices):
    """New auctions since last run, per item: (units, units priced at or below
    the previous market price). Shows how fast competitors post - and how many
    of them undercut - so Sure sell can expect newcomers to jump ahead of you."""
    prev_ids = {int(aid) for aid in prev_snapshot}
    added = {}
    for item_id, entries in listings.items():
        ref = prev_prices.get(item_id)
        units = low = 0
        for price, qty, aid, _ in entries:
            if aid and aid not in prev_ids:
                units += qty
                if ref and price <= ref:
                    low += qty
        if units:
            added[item_id] = (units, low)
    return added


def added_rate(points, now):
    """(new units posted per day, share of them at/below market) or (None, None).
    Measured only over the time we have new-listing data (needs 3h+)."""
    idx = next((i for i, p in enumerate(points) if len(p) > 5), None)
    if idx is None:
        return None, None
    if idx == 0:
        # the first point has no "before" to compare with: count from it, not including it
        if len(points) < 2:
            return None, None
        idx, since = 1, max(points[0][0], now - 86400)
    else:
        since = max(points[idx - 1][0], now - 86400)   # data covers the time after the point before
    window = now - since
    if window < 3 * 3600:
        return None, None
    recent = [p for p in points[idx:] if p[0] > since]
    units = sum(p[4] for p in recent)
    low = sum(p[5] for p in recent)
    share = round(low / units, 2) if units else 0.0
    return round(units * 86400 / window, 1), share


def velocity_label(points, now, listed_now):
    # Not enough history yet to judge sales speed honestly.
    if not points or now - points[0][0] < MIN_VELOCITY_HISTORY:
        return "UNKNOWN"
    sold_24h = sum(p[3] for p in points if now - p[0] <= 86400 and len(p) > 3)
    ratio = sold_24h / max(1, listed_now)
    if ratio >= VELOCITY_HIGH and sold_24h >= VELOCITY_HIGH_MIN_SOLD:
        return "HIGH"
    if ratio >= VELOCITY_NORMAL and sold_24h >= VELOCITY_NORMAL_MIN_SOLD:
        return "NORMAL"
    return "SLOW"


def sales_rate(points, now, min_hours=3):
    """(units sold per day, hours of data) from one item's history, or (None, hours)
    if there is less than min_hours of data. Under 12h it is an early estimate."""
    if not points:
        return None, 0
    span = now - points[0][0]
    hours = round(span / 3600, 1)
    if span < min_hours * 3600:
        return None, hours
    window = min(86400, span)
    sold = sum(p[3] for p in points if now - p[0] <= window and len(p) > 3)
    return round(sold * 86400 / window, 1), hours


def daily_sales(history, now):
    """{itemID: estimated units sold per day, or None if < 12h of history}."""
    out = {}
    for key, points in history.items():
        if not points:
            continue
        span = now - points[0][0]
        if span < MIN_VELOCITY_HISTORY:
            out[int(key)] = None
            continue
        window = min(86400, span)
        sold = sum(p[3] for p in points if now - p[0] <= window and len(p) > 3)
        out[int(key)] = round(sold * 86400 / window)
    return out


def track_house_sales(listings, snapshot_file, history_file, now, commodity_ids=None):
    """Update a house's snapshot + price/sales history; return daily_sales().
    Used for the Blackwater house (your own house is tracked in main)."""
    prev = load_json(snapshot_file, {})
    old_history = load_json(history_file, {})
    prev_prices = {int(k): v[-1][1] for k, v in old_history.items() if v}
    sold = estimate_sold(prev.get("auctions", {}), listings, prev_prices, commodity_ids=commodity_ids) if prev else {}
    save_json(snapshot_file, {"time": now, "auctions": {
        str(aid): [item_id, qty, tl, int(price), variant_of(aid)]
        for item_id, entries in listings.items() for price, qty, aid, tl in entries if aid
    }})
    history = load_json(history_file, {})
    cutoff = now - HISTORY_DAYS * 86400
    for item_id, entries in listings.items():
        price, qty = market_price(entries)
        points = [pt for pt in history.get(str(item_id), []) if pt[0] >= cutoff]
        points.append([now, price, qty, sold.get(item_id, 0)])
        history[str(item_id)] = points
    history = {k: v for k, v in history.items() if v and v[-1][0] >= cutoff}
    save_json(history_file, history)
    return daily_sales(history, now)


def update_item_cache(api, cache, item_ids, limit):
    missing = [i for i in item_ids if str(i) not in cache]
    for n, item_id in enumerate(missing[:limit]):
        try:
            data = api.get(ITEM_PATH.format(item_id=item_id), namespace=api.static_ns, allow_404=True)
        except RuntimeError as err:
            print(f"  item {item_id}: {err}")
            continue
        if data:
            name = data.get("name")
            if isinstance(name, dict):
                name = name.get("en_US")
            cache[str(item_id)] = {"name": name, "sell": data.get("sell_price", 0)}
        else:
            cache[str(item_id)] = {"name": None, "sell": 0}
        if n % 50 == 49:
            print(f"  looked up {n + 1}/{min(limit, len(missing))} new items...")
    if len(missing) > limit:
        print(f"  {len(missing) - limit} items still unknown - they'll be looked up on the next runs.")


# =====================================================================
#  Lua output
# =====================================================================
def _lua_list(name, rows, fields):
    """Write a list of dicts as a Lua table; fields = [(key, kind), ...]."""
    out = [f"    {name} = {{"]
    for r in rows:
        parts = []
        for key, kind in fields:
            v = r.get(key)
            if v is None:
                continue
            if kind == "s":
                parts.append(f"{key} = {lua_string(v)}")
            elif kind == "f":
                parts.append(f"{key} = {float(v):.1f}")
            else:
                parts.append(f"{key} = {int(v)}")
        out.append("        { " + ", ".join(parts) + " },")
    out.append("    },")
    return out


def gear_market(listings, gear_db):
    """Cheapest listing of every VERSION of every wearable item:
    {itemID: [(price, quantity, "bonus.bonus"), ...]} - suffixes like
    "of the Eagle" are separate versions with different stats."""
    out = {}
    for item_id, entries in listings.items():
        if str(item_id) not in gear_db:
            continue
        versions = {}
        for price, qty, aid, _ in entries:
            key = ".".join(str(b) for b in AUCTION_VARIANT.get(aid, ()))
            best = versions.get(key)
            if not best or price < best[0]:
                versions[key] = [int(price), int(qty)]
            elif price == best[0]:
                best[1] += int(qty)
        rows = sorted((v[0], v[1], k) for k, v in versions.items())[:GEAR_VARIANTS]
        out[item_id] = rows
    return out


def write_slim(path, house, data_time, listings, items, gear=None):
    """Small per-house sheet that ships inside the addon: exact cheapest listings
    of the fingerprint items (to recognise the house) + prices of the most
    traded items (so the addon works before the hourly helper is installed)."""
    fp = {}
    for item_id in FINGERPRINT_ITEMS:
        rows = {}
        for price, qty, _, _ in listings.get(item_id, []):
            rows[int(price)] = rows.get(int(price), 0) + int(qty)   # the game groups listings by price
        if rows:
            fp[item_id] = sorted(rows.items())[:FINGERPRINT_ROWS]
    busiest = sorted(items.items(), key=lambda kv: (kv[1].get("sold") or 0, kv[1]["qty"]), reverse=True)[:SLIM_PRICES]
    slim = {"house": int(house), "faction": FACTION_OF.get(int(house), "Horde"),
            "neutral": int(NEUTRAL_HOUSE_FOR.get(int(house), 0)), "time": int(data_time),
            "fp": {str(k): v for k, v in fp.items()},
            "prices": {str(k): [int(v["price"]), (-1 if v.get("sold") is None else int(round(v["sold"])))] for k, v in busiest},
            # cheapest 2 versions of each wearable item (the upgrade finder)
            "gear": {str(k): v[:2] for k, v in (gear or {}).items()}}
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(slim, separators=(",", ":")), encoding="utf-8")


def snapshot_time(api, ruleset, house):
    """When Blizzard last updated this auction house (epoch seconds), read from
    the response headers only - the body is not downloaded."""
    import email.utils
    r = api.session.get(api.base + AUCTIONS_PATH.format(ruleset=ruleset, house=house),
                        params={"namespace": api.dyn_ns}, timeout=TIMEOUT, stream=True)
    lm = r.headers.get("Last-Modified")
    r.close()
    return int(email.utils.parsedate_to_datetime(lm).timestamp()) if lm else None


def write_lua(path, region, ruleset, house, now, items, flips, cache, extras=None):
    extras = extras or {}
    out = [
        "-- =====================================================================",
        "--  Forever Gold Router - MarketTrends.lua",
        "--  AUTO-GENERATED by sync_trends.py. Do not edit - it gets overwritten.",
        "--  Prices are copper per single item (1g = 10000c).",
        "-- =====================================================================",
        "",
        "ForeverGoldRouter_MarketData = {",
        '    source   = "sync",',
        f"    lastSync = {now},",
        f"    dataTime = {int(extras.get('dataTime') or now)},   -- when Blizzard made this AH snapshot",
        f"    region   = {lua_string(region)},",
        f"    ruleset  = {int(ruleset)},",
        f"    house    = {int(house)},",
        f"    faction  = {lua_string(FACTION_OF.get(int(house), 'Horde'))},",
        f"    neutralHouse = {int(NEUTRAL_HOUSE_FOR.get(int(house), 0))},",
    ]
    # newest released versions of the FLAG addons (the workflow reads the tags):
    # FLAG_LATEST="FLAG=1.9.8,TalentCompass=1.3.1" -> latest = { FLAG = "1.9.8", ... }
    latest = [kv.split("=", 1) for kv in os.environ.get("FLAG_LATEST", "").split(",") if "=" in kv]
    latest = [(k.strip(), v.strip()) for k, v in latest if k.strip().isalnum() and all(p.isdigit() for p in v.strip().split("."))]
    if latest:
        out.append("    latest   = { " + ", ".join(f"{k} = {lua_string(v)}" for k, v in latest) + " },   -- newest addon versions")
    out += [
        "",
        "    items = {",
    ]
    for item_id in sorted(items):
        d = items[item_id]
        name = (cache.get(str(item_id)) or {}).get("name")
        name_part = f", name = {lua_string(name)}" if name and d["trend"] >= 25 else ""
        extra = ""
        if d.get("ladder"):
            extra += ", ladder = {" + ", ".join(str(x) for x in d["ladder"]) + "}"
        if d.get("expiring"):
            extra += f", expiring = {d['expiring']}"
        if d.get("sold") is not None:
            extra += f", sold = {d['sold']}, soldHours = {d['soldHours']}"
        if d.get("added") is not None:
            extra += f", added = {d['added']}, addedLow = {d['addedLow']}"
        if d.get("bestHour") is not None:
            extra += f", bestHour = {d['bestHour']}"
        if d.get("bestDay") is not None:
            extra += f", bestDay = {d['bestDay']}"
        if d.get("fc") is not None:
            extra += f", fc = {d['fc']}, fcHit = {d['fcHit']}"
        if d.get("shock"):
            extra += f", shock = \"{d['shock']}\", shockUsual = {d['shockUsual']}"
        comment = f" -- {name}" if name else ""
        out.append(f'        [{item_id}] = {{ price = {d["price"]}, trend = {d["trend"]:.1f}, '
                   f'velocity = "{d["velocity"]}", qty = {d["qty"]}{name_part}{extra} }},{comment}')
    out += ["    },", "", "    flips = {"]
    for f in flips:
        out.append(f'        {{ itemID = {f["itemID"]}, name = {lua_string(f["name"] or "")}, '
                   f'price = {f["price"]}, vendor = {f["vendor"]}, qty = {f["qty"]} }},')
    out += ["    },", ""]
    out += _lua_list("gaps", extras.get("gaps", []), [("itemID", "n"), ("name", "s"), ("buyAt", "s"),
                     ("sellAt", "s"), ("buy", "n"), ("sell", "n"), ("qty", "n"), ("profit", "n"),
                     ("buyListed", "n"), ("sellListed", "n"), ("sellSold", "n"), ("buySold", "n")])
    out += _lua_list("farm", extras.get("farm", []), [("itemID", "n"), ("name", "s"), ("price", "n"),
                     ("sold", "n"), ("gold", "n"), ("source", "s"), ("uiMapID", "n"), ("x", "f"), ("y", "f")])
    out += _lua_list("snipes", extras.get("snipes", []), [("itemID", "n"), ("name", "s"), ("price", "n"),
                     ("usual", "n"), ("saving", "n"), ("sold", "n")])
    # Profession leveling routes: professions = { Tailoring = { cost, train, gaps, steps = {...} } }
    # "professions" = this house's faction; "professionsOther" = the other faction's
    # route at the same prices (for players of the other faction who use this file
    # without their own sync), named by "professionsOtherFaction".
    profs = extras.get("professions") or {}
    other = extras.get("professionsOther") or {}
    out.append(f"    professionsFaction = {lua_string(extras.get('professionsFaction') or '')},")
    for block, block_routes in (("professions", profs), ("professionsOther", other)):
      out.append(f"    {block} = {{")
      for prof, route in sorted(block_routes.items()):
        out.append(f"        [{lua_string(prof)}] = {{ cost = {int(route['cost'])}, train = {int(route['train'])}, "
                   f"recipes = {int(route.get('recipes') or 0)}, "
                   f"gaps = {lua_string(route['gaps'])}, steps = {{")
        for st in route["steps"]:
            out.append(f"            {{ from = {st['from']}, to = {st['to']}, spell = {st['spell']}, name = {lua_string(st['name'])}, "
                       f"makes = {int(st['makes'] or 0)}, crafts = {st['crafts']}, cost = {int(st['cost'])}, "
                       f"train = {int(st['train'])}, src = {lua_string(st.get('src') or 'trainer')}, "
                       f"recipeItem = {int(st.get('recipeItem') or 0)}, recipeCost = {int(st.get('recipeCost') or 0)}, "
                       f"mats = {lua_string(st['matsText'])}, vendors = {lua_string(vendor_text(st.get('vendors')))} }},")
        out.append("        } },")
      out.append("    },")
    # names + prices of every material the routes use
    pitems = extras.get("profItems") or {}
    price_of = {i: d["price"] for i, d in items.items()}
    out.append("    profItems = {")
    used = set()
    for route in list(profs.values()) + list(other.values()):
        for st in route["steps"]:
            for m, _ in st["mats"]:
                used.add(m)
            if st.get("recipeItem"):
                used.add(st["recipeItem"])
    for iid in sorted(used):
        info = pitems.get(str(iid)) or {}
        ah = price_of.get(iid)
        vendor = info.get("buy") if info.get("vendor") else None
        best = min(x for x in (ah, vendor) if x) if (ah or vendor) else 0
        # ah / buy / vf let the addon decide for the PLAYER's faction: vf = which
        # factions' vendors sell it ("A", "H", "AH"; "" = not known per faction)
        vf = info.get("vendorFactions") if info.get("vendor") else ""
        out.append(f"        [{iid}] = {{ name = {lua_string(info.get('name') or '')}, price = {int(best)}, "
                   f"vendor = {'true' if vendor and best == vendor else 'false'}, "
                   f"ah = {int(ah or 0)}, buy = {int(vendor or 0)}, vf = {lua_string(vf or '')} }},")
    out.append("    },")
    # Upgrade finder: cheapest versions of every wearable item on this AH
    #   gearMarket[itemID] = "price:qty:bonus.bonus|..."  (slot/type/level: GearInfo.lua in the addon)
    gm = extras.get("gearMarket") or {}
    out.append("    gearMarket = {")
    for iid in sorted(gm):
        rows = "|".join(f"{p}:{q}:{b}" for p, q, b in gm[iid])
        out.append(f"        [{iid}] = {lua_string(rows)},")
    out.append("    },")
    out += _lua_list("ahFlips", extras.get("ahFlips", []), [("itemID", "n"), ("name", "s"), ("buy", "n"),
                     ("maxBuy", "n"), ("sell", "n"), ("qty", "n"), ("profit", "n"), ("sold", "n"), ("gear", "n")])
    out += _lua_list("crafts", extras.get("crafts", []), [("itemID", "n"), ("name", "s"), ("profession", "s"),
                     ("cost", "n"), ("value", "n"), ("profit", "n"),
                     ("made", "n"), ("listed", "n"), ("sold", "n"), ("mats", "s")])
    # Disenchant tables: groups = materials per disenchant id, items = item -> {group, skill}
    de = extras.get("disenchant") or {}
    out.append("    disenchant = {")
    out.append("        groups = {")
    for gid, mats in sorted(de.get("groups", {}).items(), key=lambda kv: int(kv[0])):
        mat_txt = ", ".join(f"{{ {m[0]}, {m[1]}, {m[2]} }}" for m in mats)
        out.append(f"            [{int(gid)}] = {{ {mat_txt} }},")
    out.append("        },")
    out.append("        items = {")
    row = []
    for iid, (gid, skill) in sorted(de.get("items", {}).items(), key=lambda kv: int(kv[0])):
        row.append(f"[{int(iid)}]={{{gid},{skill}}}")
        if len(row) == 12:
            out.append("            " + ", ".join(row) + ",")
            row = []
    if row:
        out.append("            " + ", ".join(row) + ",")
    out.append("        },")
    out.append("    },")
    # Farming spots (mobs + estimated drops), nested so written by hand
    out.append("    farmSpots = {")
    for s in extras.get("farmSpots", []):
        parts = [f"npcID = {s['npcID']}"]
        for key in ("name", "zoneName"):
            if s.get(key):
                parts.append(f"{key} = {lua_string(s[key])}")
        for key in ("uiMapID", "minLevel", "maxLevel", "gold"):
            if s.get(key) is not None:
                parts.append(f"{key} = {int(s[key])}")
        for key in ("x", "y"):
            if s.get(key) is not None:
                parts.append(f"{key} = {float(s[key]):.1f}")
        if s.get("elite"):
            parts.append("elite = true")
        if s.get("instance"):
            parts.append("instance = true")
        if s.get("rare"):
            parts.append("rare = true")
        drops = ", ".join(f"{{ itemID = {d['itemID']}, chance = {d['chance']} }}" for d in s["drops"])
        parts.append(f"drops = {{ {drops} }}")
        if s.get("skin"):
            skin = ", ".join(f"{{ itemID = {d['itemID']}, chance = {d['chance']}, avg = {d['avg']} }}" for d in s["skin"])
            parts.append(f"skin = {{ {skin} }}")
        out.append("        { " + ", ".join(parts) + " },")
    out.append("    },")
    # Gathering spots (mining veins + herbs per zone)
    out.append("    gatherSpots = {")
    for g in extras.get("gatherSpots", []):
        drops = ", ".join(f"{{ itemID = {d['itemID']}, chance = {d['chance']}, avg = {d['avg']} }}" for d in g["drops"])
        skill = f", skill = {int(g['skill'])}" if g.get("skill") else ""
        umap = f", uiMapID = {int(g['uiMapID'])}" if g.get("uiMapID") else ""
        out.append(f"        {{ node = {g['node']}, name = {lua_string(g['name'])}, kind = {lua_string(g['kind'])}{skill}, "
                   f"zoneName = {lua_string(g.get('zoneName') or '?')}{umap}, count = {int(g['count'])}, "
                   f"x = {float(g['x']):.1f}, y = {float(g['y']):.1f}, loots = {g['loots']}, value = {g['value']}, "
                   f"drops = {{ {drops} }} }},")
    out += ["    },", "}", ""]
    tmp = Path(str(path) + ".tmp")
    tmp.write_text("\n".join(out), encoding="utf-8")
    tmp.replace(path)


# =====================================================================
#  Main
# =====================================================================
def main():
    p = argparse.ArgumentParser(description="Sync WoW: Forever AH prices into the Forever Gold Router addon.")
    p.add_argument("--region", default=os.environ.get("FGR_REGION", DEFAULT_REGION), choices=["eu", "us"])
    p.add_argument("--ruleset", type=int, default=os.environ.get("FGR_RULESET", DEFAULT_RULESET), help="ruleset ID (see --list-houses)")
    p.add_argument("--house", type=int, default=os.environ.get("FGR_HOUSE", DEFAULT_HOUSE), help="auction house ID (see --list-houses)")
    p.add_argument("--list-houses", action="store_true", help="list rulesets and auction houses, then exit")
    p.add_argument("--namespace", default=DYNAMIC_NAMESPACE, help="override the dynamic namespace")
    p.add_argument("--static-namespace", default=STATIC_NAMESPACE, help="override the static namespace")
    p.add_argument("--out", default=str(OUTPUT_LUA), help="where to write MarketTrends.lua")
    p.add_argument("--max-item-lookups", type=int, default=MAX_ITEM_LOOKUPS)
    p.add_argument("--neutral-house", type=int, default=None, help="Blackwater house for price gaps")
    p.add_argument("--skip-crafting", action="store_true", help="don't calculate crafting profit")
    p.add_argument("--force", action="store_true", help="sync even if Blizzard has no new data yet")
    p.add_argument("--all-houses", metavar="DIR",
                   help="sync every Alliance and Horde house of --region into DIR/<region>/<house>.lua (for the GitHub Action)")
    p.add_argument("--no-game-copy", action="store_true", help="don't write into the game's AddOns folder")
    p.add_argument("--faction", choices=["Alliance", "Horde"], help="faction of --house (normally known)")
    p.add_argument("--slim-out", help="also write the small per-house sheet (JSON) for the addon bundle")
    p.add_argument("--only", help="with --all-houses: comma-separated house ids to sync (default: all)")
    args = p.parse_args()
    if args.faction and args.house:
        FACTION_OF[int(args.house)] = args.faction
    if args.neutral_house and args.house:
        NEUTRAL_HOUSE_FOR[int(args.house)] = args.neutral_house

    if args.all_houses:
        # Ask Blizzard which houses this region has and whose they are
        # ("Alliance/Horde/Blackwater Auction House"); fall back to the known list.
        cid, csec = os.environ.get("BLIZZARD_CLIENT_ID"), os.environ.get("BLIZZARD_CLIENT_SECRET")
        if not cid or not csec:
            sys.exit("Set BLIZZARD_CLIENT_ID and BLIZZARD_CLIENT_SECRET first (see README.md).")
        api = Blizzard(args.region, cid, csec, args.namespace, args.static_namespace)
        found = {}
        index = api.get(HOUSE_INDEX_PATH.format(ruleset=args.ruleset), allow_404=True) or {}
        for h in index.get("auctions", index.get("houses", [])):
            hname = h.get("name")
            if isinstance(hname, dict):
                hname = hname.get("en_US")
            for fac in ("Alliance", "Horde", "Blackwater"):
                if hname and hname.startswith(fac):
                    found[int(find_id(h, "id"))] = fac
        # pair each faction house with its Blackwater house: Blizzard lists them in
        # groups (Alliance n, Horde n, Blackwater n), so the n-th of each belongs together
        groups = {fac: sorted(i for i, f in found.items() if f == fac) for fac in ("Alliance", "Horde", "Blackwater")}
        neutral_for = {}
        for fac in ("Alliance", "Horde"):
            for n, hid in enumerate(groups[fac]):
                if n < len(groups["Blackwater"]):
                    neutral_for[hid] = groups["Blackwater"][n]
        found = {i: f for i, f in found.items() if f != "Blackwater"}
        houses = sorted(found) or sorted(FACTION_OF)
        if args.only:
            wanted = {int(x) for x in args.only.split(",")}
            houses = [h for h in houses if h in wanted]
        FACTION_OF.update(found)
        NEUTRAL_HOUSE_FOR.update(neutral_for)
        print(f"{args.region}: {len(houses)} faction auction houses: {houses}")
        # one run per house (each keeps its own price history in sync_data)
        import subprocess
        failed = []
        for house in houses:
            out = Path(args.all_houses) / args.region / f"{house}.lua"
            out.parent.mkdir(parents=True, exist_ok=True)
            cmd = [sys.executable, str(Path(__file__).resolve()), "--region", args.region,
                   "--ruleset", str(args.ruleset), "--house", str(house), "--out", str(out), "--no-game-copy",
                   "--faction", FACTION_OF.get(house, "Horde"),
                   "--slim-out", str(out.with_suffix(".slim.json"))]
            if NEUTRAL_HOUSE_FOR.get(house):
                cmd += ["--neutral-house", str(NEUTRAL_HOUSE_FOR[house])]
            if args.force:
                cmd.append("--force")
            print(f"===== {args.region} house {house} ({FACTION_OF[house]}) =====", flush=True)
            if subprocess.run(cmd).returncode != 0:
                failed.append(house)
        if failed and len(failed) == len(houses):
            sys.exit(f"All houses failed: {failed}")     # e.g. wrong Blizzard login -> run goes red
        if failed:
            print(f"::warning::Some houses failed this hour (kept last hour's files): {failed}")
        return

    client_id = os.environ.get("BLIZZARD_CLIENT_ID")
    client_secret = os.environ.get("BLIZZARD_CLIENT_SECRET")
    if not client_id or not client_secret:
        sys.exit("Set BLIZZARD_CLIENT_ID and BLIZZARD_CLIENT_SECRET first (see README.md).")

    api = Blizzard(args.region, client_id, client_secret, args.namespace, args.static_namespace)

    if args.list_houses:
        list_houses(api)
        return
    if args.ruleset is None or args.house is None:
        sys.exit("Pass --ruleset and --house (find them with --list-houses).")

    now = int(time.time())
    DATA_DIR.mkdir(exist_ok=True)
    tag = dict(region=args.region, ruleset=args.ruleset, house=args.house)

    # Only sync when Blizzard has published a new snapshot (checked cheaply)
    stamp_file = DATA_DIR / "last_snapshot_time_{region}_{ruleset}_{house}.json".format(**tag)
    data_time = snapshot_time(api, args.ruleset, args.house)
    if data_time and not args.force and load_json(stamp_file, {}).get("time") == data_time:
        print(f"No new AH data from Blizzard yet (snapshot is {(now - data_time) // 60} min old). Nothing to do.")
        return
    history_file = DATA_DIR / HISTORY_FILE.format(**tag)
    snapshot_file = DATA_DIR / LAST_SNAPSHOT_FILE.format(**tag)
    print(f"Downloading auctions: region={args.region} ruleset={args.ruleset} house={args.house} ...")
    listings, commodity_ids = collect_listings(api, args.ruleset, args.house)
    print(f"  {sum(len(v) for v in listings.values())} auctions for {len(listings)} different items")

    neutral_house = args.neutral_house or NEUTRAL_HOUSE_FOR.get(args.house)
    neutral, neutral_commodities = {}, set()
    if neutral_house and neutral_house != args.house:
        print(f"Downloading Blackwater (neutral) house {neutral_house} for price gaps ...")
        try:
            neutral, neutral_commodities = collect_listings(api, args.ruleset, neutral_house)
        except RuntimeError as err:
            print(f"  skipped: {err}")

    # Item names + vendor prices (cached between runs)
    cache = load_json(ITEM_CACHE_FILE, {})
    update_item_cache(api, cache, list(listings), args.max_item_lookups)
    save_json(ITEM_CACHE_FILE, cache)

    # Sales estimate from auctions that disappeared since last run
    prev = load_json(snapshot_file, {})
    # 4. Blizzard sometimes answers with an empty or cut-off auction list: never let
    #    that replace good data (the published file and the snapshot stay as they were)
    prev_count = len(prev.get("auctions", {}))
    now_count = sum(len(v) for v in listings.values())
    if prev_count >= 1000 and now_count < prev_count * 0.3 and not args.force:
        sys.exit(f"Only {now_count} auctions (last time {prev_count}) - looks like a broken answer, keeping the old data")
    gap_hours = (now - prev.get("time", now)) / 3600 if prev else 1.0
    # last known market price per item (from the history), to see who undercuts
    old_history = load_json(history_file, {})
    prev_prices = {int(k): v[-1][1] for k, v in old_history.items() if v}
    cancelled, sales = {}, []
    sold = estimate_sold(prev.get("auctions", {}), listings, prev_prices, cancelled, gap_hours, commodity_ids,
                         sales) if prev else {}
    # what items really sold for (per item and per version), last 14 days
    sales_file = DATA_DIR / SALES_FILE.format(**tag)
    ledger = mi.update_sale_ledger(load_json(sales_file, {}), sales, now)
    save_json(sales_file, ledger)
    print(f"  sale prices: {len(sales)} sales this hour, {sum(1 for k in ledger if ':' not in k)} items on record")
    added = estimate_added(prev.get("auctions", {}), listings, prev_prices) if prev else {}
    # a cancelled auction is usually reposted cheaper: that repost is not a NEW competitor
    for item_id, units in cancelled.items():
        if item_id in added:
            new_units, new_low = added[item_id]
            real = max(0, new_units - units)
            added[item_id] = (real, min(new_low, real))
    save_json(snapshot_file, {"time": now, "auctions": {
        str(aid): [item_id, qty, tl, int(price), variant_of(aid)]
        for item_id, entries in listings.items() for price, qty, aid, tl in entries if aid
    }})

    # History + trends
    history = load_json(history_file, {})
    cutoff = now - HISTORY_DAYS * 86400
    items, flips = {}, []
    for item_id, entries in listings.items():
        price, qty = market_price(entries)
        key = str(item_id)
        points = [pt for pt in history.get(key, []) if pt[0] >= cutoff]
        new_units, new_low = added.get(item_id, (0, 0))
        points.append([now, price, qty, sold.get(item_id, 0), new_units, new_low])
        history[key] = points

        old = price_24h_ago(points, now)
        # Trend only for real markets: enough listings now and 24h ago
        trend = 0.0
        if old and old[1] > 0 and qty >= TREND_MIN_QTY and (old[2] if len(old) > 2 else 0) >= TREND_MIN_QTY:
            trend = max(-95.0, min(TREND_MAX_PCT, (price - old[1]) / old[1] * 100))
        sold_per_day, sold_hours = sales_rate(points, now)
        added_per_day, added_low = added_rate(points, now)
        items[item_id] = {"price": price, "qty": qty, "trend": trend,
                          "sold": sold_per_day, "soldHours": sold_hours,
                          "added": added_per_day, "addedLow": added_low,
                          "velocity": velocity_label(points, now, qty),
                          "expiring": mi.expiring_pct(entries),
                          "bestHour": mi.best_hour(points), "bestDay": mi.best_day(points)}
        shock = mi.supply_shock(points, now)
        if shock:
            items[item_id]["shock"], items[item_id]["shockUsual"] = shock
        if item_id in commodity_ids:
            items[item_id]["ladder"] = mi.ladder(entries, price)

        # Below-vendor flips: cheapest listing under the NPC sell price
        vendor = (cache.get(key) or {}).get("sell", 0)
        cheapest = min(entries, key=lambda e: e[0])
        if vendor and cheapest[0] <= vendor / (1 + MIN_FLIP_MARGIN):
            cheap = [(pr, q) for pr, q, _, _ in entries if pr <= vendor / (1 + MIN_FLIP_MARGIN)]
            cheap_qty = sum(q for _, q in cheap)
            profit = sum((vendor - pr) * q for pr, q in cheap)
            if profit >= MIN_FLIP_PROFIT:
                flips.append({"itemID": item_id, "name": cache[key].get("name"),
                              "price": cheapest[0], "vendor": vendor, "qty": cheap_qty,
                              "profit": profit})

    # drop items no longer listed for over HISTORY_DAYS
    history = {k: v for k, v in history.items() if v and v[-1][0] >= cutoff}
    save_json(history_file, history)

    # 24h price forecasts: learn from this house's own history, check on items
    # it didn't learn from, keep only forecasts that were right often enough
    try:
        model = mf.train(history)
        if model[0]:
            forecasts = mf.forecast_all(history, model)
            for item_id, (pct, hit) in forecasts.items():
                if item_id in items:
                    items[item_id]["fc"], items[item_id]["fcHit"] = pct, hit
            print(f"Forecasts: {len(forecasts)} items (hit rates by size: "
                  + ", ".join(f"{h*100:.0f}%" for _, h in model[1]) + ")")
    except Exception as err:     # a forecast problem must never break the price sync
        print(f"  forecast skipped: {err}")

    flips.sort(key=lambda f: f["profit"], reverse=True)

    # Extra insights (see market_insights.py)
    home_market = {i: (d["price"], d["qty"]) for i, d in items.items()}
    extras = {
        "snipes": mi.find_snipes(listings, commodity_ids, cache, AUCTION_VARIANT, ledger, now),
        "ahFlips": mi.find_ah_flips(listings, items, history, commodity_ids, cache, now, AUCTION_VARIANT, ledger),
        "farm": mi.best_to_farm(items, history, commodity_ids, cache, now),
    }
    home_sales = daily_sales(history, now)
    if neutral:
        ntag = dict(region=args.region, ruleset=args.ruleset, house=neutral_house)
        neutral_sales = track_house_sales(neutral, DATA_DIR / LAST_SNAPSHOT_FILE.format(**ntag),
                                          DATA_DIR / HISTORY_FILE.format(**ntag), now, neutral_commodities)
        neutral_market = {i: market_price(e) for i, e in neutral.items()}
        # Sell side: never more than the TYPICAL price of the last 12 hours.
        # One snapshot can catch a sold-out moment (the cheap units just bought,
        # only expensive ones left) and that is not a price you can sell at:
        # e.g. Large Radiant Shard ~2.5g all day, 5.55g in one snapshot.
        gap_sell_market = {}
        for i, (price, qty) in home_market.items():
            recent = sorted(pt[1] for pt in history.get(str(i), []) if pt[0] >= now - 12 * 3600 and pt[1])
            typical = recent[len(recent) // 2] if len(recent) >= 3 else price
            gap_sell_market[i] = (min(price, typical), qty)
        extras["gaps"] = mi.find_gaps(listings, gap_sell_market, neutral, neutral_market,
                                      FACTION_OF.get(args.house, "Horde") + " AH", cache,
                                      home_sales, neutral_sales, AUCTION_VARIANT, ledger, now)
    recipes = None
    if not args.skip_crafting:
        try:
            recipes = mi.load_recipes(api, RECIPE_CACHE_FILE, load_json, save_json)
            extras["crafts"] = mi.find_crafts(api, recipes, home_market, cache, home_sales)
            save_json(ITEM_CACHE_FILE, cache)  # crafting may have looked up vendor prices
        except RuntimeError as err:
            print(f"  crafting skipped: {err}")
    extras["dataTime"] = data_time
    extras["disenchant"] = load_json(DISENCHANT_DB_FILE, {})
    gear_db = load_json(GEAR_DB_FILE, {})
    extras["gearMarket"] = gear_market(listings, gear_db) if gear_db else {}
    if not extras["disenchant"]:
        print("  disenchant values skipped: run build_disenchant_db.py once")
    farm_db = load_json(FARM_DB_FILE, {})
    gather_db = load_json(GATHER_DB_FILE, {})
    if farm_db:
        extras["farmSpots"] = mi.add_skinning(mi.farm_spots(farm_db, home_market, cache), gather_db)
    else:
        print("  farming spots skipped: run build_farm_db.py once to create sync_data/farm_db.json")
    if gather_db:
        extras["gatherSpots"] = mi.gather_spots(gather_db, home_market, cache)
    else:
        print("  gathering spots skipped: run build_gather_db.py once")
    # where to get each "best to farm" item
    if not recipes:
        recipes = load_json(RECIPE_CACHE_FILE, {}).get("recipes")
    extras["farm"] = mi.add_farm_sources(extras["farm"], farm_db, gather_db, recipes, extras.get("disenchant"))
    # Cheapest way to level each crafting profession at today's prices
    try:
        prof_db = pr.load_db()
        if prof_db:
            mine = FACTION_OF.get(args.house, "Horde")
            theirs = "Alliance" if mine == "Horde" else "Horde"
            prices = {i: d["price"] for i, d in items.items()}
            extras["professions"] = pr.build_routes(prices, prof_db, mine)
            extras["professionsOther"] = pr.build_routes(prices, prof_db, theirs)
            extras["professionsFaction"] = mine
            extras["profItems"] = prof_db["items"]
        else:
            print("  profession guides skipped: run build_profession_db.py once")
    except Exception as err:   # never let the guides break the price sync
        print(f"  profession guides failed: {err}")
    for key in ("gaps", "crafts", "farm", "snipes", "ahFlips", "farmSpots", "gatherSpots"):
        print(f"  {key}: {len(extras.get(key, []))}")

    write_lua(Path(args.out), args.region, args.ruleset, args.house, now, items, flips[:MAX_FLIPS], cache, extras)
    if args.slim_out:
        write_slim(Path(args.slim_out), args.house, data_time or now, listings, items, extras.get("gearMarket"))
    if GAME_ADDON_DIR and GAME_ADDON_DIR.is_dir() and not args.no_game_copy:
        game_file = GAME_ADDON_DIR / "MarketTrends.lua"
        try:
            write_lua(game_file, args.region, args.ruleset, args.house, now, items, flips[:MAX_FLIPS], cache, extras)
            print(f"Also wrote {game_file}")
        except OSError as err:
            print(f"Could not write to the game folder ({err}). Copy MarketTrends.lua there yourself.")

    # Windows notifications for your in-game price alerts
    if GAME_ADDON_DIR and not args.no_game_copy:
        try:
            desktop_alerts.check_alerts(GAME_ADDON_DIR.parents[2], DATA_DIR, items, cache)
        except Exception as err:  # never let notifications break the sync
            print(f"  price alerts skipped: {err}")

    if data_time:
        save_json(stamp_file, {"time": data_time})

    hot = sum(1 for d in items.values() if d["trend"] >= 25)
    print(f"Done: {len(items)} items, {hot} trending, {len(flips[:MAX_FLIPS])} vendor flips.")
    print(f"Wrote {args.out} - type /reload in game to load it.")


if __name__ == "__main__":
    try:
        main()
    except RuntimeError as err:
        sys.exit(f"Blizzard API error: {err}\n"
                 "If this is a 404, the WoW: Forever namespace/paths may differ - see README.md.")
