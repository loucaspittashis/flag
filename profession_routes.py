"""
Cheapest leveling route for each crafting profession, at your AH prices.

For every skill point 1 -> 300 it picks the trainer recipe with the lowest
expected cost per skill-up:
    chance of a skill-up = 100% while orange, then drops linearly from yellow
    to grey: (grey - skill) / (grey - yellow)
    cost = materials (cheapest of: AH market price, vendor price, crafting
    the material yourself) minus what a vendor pays for the result.
Consecutive points using the same recipe become one step.
"""
import json
import math
from pathlib import Path

DB_FILE = Path(__file__).parent / "sync_data" / "profession_db.json"
MAX_SKILL = 300
MIN_CHANCE = 0.3        # don't plan recipes that rarely give a point (near grey)
RANK_COSTS = {75: 500, 150: 5000, 225: 10000}   # Journeyman/Expert/Artisan training (copper, approx.)


def load_db():
    try:
        return json.loads(DB_FILE.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None


def _mine(vendors, letter):
    """Your faction's vendors (friendly 'A', 'H' or 'AH'); None = no vendor data at all."""
    if vendors is None:
        return None
    return [v for v in vendors if letter in (v[2] or "")]


def _make_pricer(db, ah_prices, letter="H"):
    items, recipes = db["items"], db["recipes"]
    makers = {}
    for sid, r in recipes.items():
        if r["makes"]:
            makers.setdefault(r["makes"], []).append(r)
    memo = {}

    def price(item_id, depth=0):
        """(copper each, how: 'ah'|'vendor'|'craft') or (None, None)."""
        if item_id in memo:
            return memo[item_id]
        best, how = None, None
        ah = ah_prices.get(item_id)
        if ah:
            best, how = ah, "ah"
        info = items.get(str(item_id)) or {}
        # a vendor price only counts when a vendor of YOUR faction sells it (Forever data)
        mine = _mine(info.get("vendors"), letter)
        sold_to_me = info.get("vendor") and (mine is None or len(mine) > 0)
        if sold_to_me and info.get("buy"):
            if best is None or info["buy"] < best:
                best, how = info["buy"], "vendor"
        if depth < 3:
            for r in makers.get(item_id, []):
                total = 0
                for mat, n in r["mats"]:
                    p, _ = price(mat, depth + 1)
                    if p is None:
                        total = None
                        break
                    total += p * n
                if total is not None:
                    each = total / max(1, r["count"])
                    if best is None or each < best:
                        best, how = each, "craft"
        memo[item_id] = (best, how)
        return best, how
    return price


def build_routes(ah_prices, db=None, faction="Horde"):
    """ah_prices = {itemID: market price in copper}; faction = 'Horde' or 'Alliance'
    (recipes and materials only count as vendor-bought when a vendor of that
    faction sells them). Returns {profession: route}."""
    db = db or load_db()
    if not db:
        return {}
    letter = "A" if str(faction).lower().startswith("a") else "H"
    price = _make_pricer(db, ah_prices, letter)
    items = db["items"]
    by_prof = {}
    for sid, r in db["recipes"].items():
        by_prof.setdefault(r["prof"], []).append((int(sid), r))

    routes = {}
    for prof, recipes in by_prof.items():
        # cost of one craft, net of what a vendor pays for the result
        craft_cost = {}
        for sid, r in recipes:
            total = 0
            for mat, n in r["mats"]:
                p, _ = price(mat)
                if p is None:
                    total = None
                    break
                total += p * n
            if total is None:
                continue
            refund = (items.get(str(r["makes"])) or {}).get("sell", 0) * r["count"] if r["makes"] else 0
            craft_cost[sid] = (total, max(0, total - refund))

        # what it costs to GET each recipe (trainer: counted separately)
        acquire = {}
        for sid, r in recipes:
            mine = _mine(r.get("vendors"), letter)
            if r.get("src") == "vendor" and (mine is None or mine):
                acquire[sid] = (r.get("recipeBuy") or 0, "vendor")
            elif r.get("src") in ("vendor", "drop"):
                # a drop, or sold only to the other faction: only if it's on your AH
                p = ah_prices.get(r.get("recipeItem"))
                if p:
                    acquire[sid] = (p, "ah")       # someone sells it on your AH
                # not on the AH: can't plan on it
            else:
                acquire[sid] = (0, "trainer")

        steps, gaps = [], []
        for skill in range(1, MAX_SKILL):
            best = None
            for sid, r in recipes:
                if sid not in craft_cost or sid not in acquire or r["learn"] > skill or skill >= r["grey"]:
                    continue
                chance = 1.0 if skill < r["yellow"] else (r["grey"] - skill) / max(1, r["grey"] - r["yellow"])
                if chance < MIN_CHANCE:
                    continue
                exp = craft_cost[sid][1] / chance
                # spread the recipe's price over the points it will roughly give
                if acquire[sid][0] and not (steps and steps[-1]["spell"] == sid):
                    exp += acquire[sid][0] / max(5, (r["yellow"] + r["grey"]) / 2 - skill)
                if best is None or exp < best[0] - 0.01:
                    best = (exp, sid, r, chance)
            if not best:
                gaps.append(skill)
                continue
            exp, sid, r, chance = best
            if steps and steps[-1]["spell"] == sid and steps[-1]["to"] == skill:
                st = steps[-1]
            else:
                st = {"from": skill, "to": skill, "spell": sid, "name": r["name"], "makes": r["makes"],
                      "crafts": 0.0, "cost": 0.0, "train": r["train"], "mats": r["mats"],
                      "src": acquire[sid][1], "recipeItem": r.get("recipeItem") or 0,
                      "recipeCost": acquire[sid][0] if acquire[sid][1] != "trainer" else 0,
                      # where to buy the recipe: your faction's vendors (name, zone, map, x, y)
                      "vendors": (_mine(r.get("vendors"), letter) or [])[:6] if acquire[sid][1] == "vendor" else []}
                steps.append(st)
            st["to"] = skill + 1
            st["crafts"] += 1 / chance
            st["cost"] += craft_cost[sid][0] / chance

        # tidy numbers + material totals per step
        trained = set()
        total_cost, total_train, total_recipes = 0, 0, 0
        for st in steps:
            st["crafts"] = int(math.ceil(st["crafts"]))
            st["cost"] = int(st["crafts"] * craft_cost[st["spell"]][0])
            st["matsText"] = ",".join(f"{m}:{n * st['crafts']}" for m, n in st["mats"])
            if st["spell"] not in trained:
                trained.add(st["spell"])
                total_train += st["train"]
                total_recipes += st["recipeCost"]
            total_cost += st["cost"]
        total_train += sum(RANK_COSTS.values())
        routes[prof] = {"steps": steps, "gaps": _ranges(gaps), "cost": total_cost, "train": total_train,
                        "recipes": total_recipes}
    return routes


def _ranges(points):
    """[5,6,7,10] -> '5-7, 10'"""
    out, start, prev = [], None, None
    for p in points:
        if start is None:
            start = prev = p
        elif p == prev + 1:
            prev = p
        else:
            out.append(f"{start}-{prev}" if start != prev else str(start))
            start = prev = p
    if start is not None:
        out.append(f"{start}-{prev}" if start != prev else str(start))
    return ", ".join(out)


if __name__ == "__main__":
    # quick look with the last synced prices
    import re
    text = (Path(__file__).parent / "ForeverGoldRouter" / "MarketTrends.lua").read_text(encoding="utf-8")
    prices = {int(m.group(1)): int(m.group(2)) for m in re.finditer(r"\[(\d+)\] = \{ price = (\d+)", text)}
    for prof, route in build_routes(prices).items():
        print(f"\n## {prof}: recipes to buy {route['recipes'] / 10000:.1f}g")
        print(f"\n== {prof}: {route['cost'] / 10000:.1f}g materials + {route['train'] / 10000:.1f}g training; gaps: {route['gaps'] or 'none'}")
        for st in route["steps"]:
            print(f"  {st['from']:>3}-{st['to']:<3} {st['name']:<35} x{st['crafts']:<4} {st['cost'] / 10000:7.2f}g  [{st['src']} {st['recipeCost'] / 10000:.2f}g]")
