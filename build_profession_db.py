"""
Build sync_data/profession_db.json: every trainer-taught crafting recipe with
its skill colors and materials, for the profession leveling guides.

Data: the open-source VMaNGOS database (GPL, vanilla 1.12 rules) that
build_farm_db.py already downloaded. Run once (and after big game patches):

    python build_profession_db.py

WoW: Forever may have added recipes or moved skill levels; those are not in here.
"""
import json
from pathlib import Path

import build_farm_db as farm  # VMaNGOS download + SQL parsing

OUTPUT_FILE = Path(__file__).parent / "sync_data" / "profession_db.json"
MAX_BUILD = 5875   # patch 1.12.1

# skill line id -> profession name (crafting only)
PROFESSIONS = {171: "Alchemy", 164: "Blacksmithing", 333: "Enchanting", 202: "Engineering",
               165: "Leatherworking", 197: "Tailoring", 185: "Cooking", 129: "First Aid"}
EFFECT_CREATE_ITEM = 24
EFFECT_LEARN_SPELL = 36


def latest_by_build(rows, key):
    best = {}
    for r in rows:
        if (r.get("build") or 0) <= MAX_BUILD:
            k = r[key]
            if k not in best or r["build"] > best[k]["build"]:
                best[k] = r
    return best


ITEM_VENDORS = 14   # QuestieDB itemMeta: NPC ids of the vendors that sell it
MAX_VENDORS = 6     # per item and faction, the ones we ship to the addon


def forever_vendor_lookup():
    """(vendors_of(item) -> list or None if QuestieDB doesn't know the item).
    Each vendor: [npcId, name, friendly 'A'/'H'/'AH', zone name, uiMapID or 0, x, y]."""
    store = farm.QuestieStore(farm.QUESTIE_TOC)
    npcs = farm.load_questie_npcs(store)
    zone_names, ui_maps, _ = farm.load_zone_info()
    known = set(store.ids("Item"))

    def vendors_of(item_id):
        if item_id not in known:
            return None
        out = []
        for npc_id in store.table("Item", item_id, ITEM_VENDORS) or []:
            n = npcs.get(npc_id)
            if not n or not n.get("friendly"):
                continue          # hostile to both factions: nobody can buy from it
            zone, x, y = 0, None, None
            for z, pts in (n.get("spawns") or {}).items():
                if pts:
                    zone, (x, y) = z, pts[0][:2]
                    break
            out.append([npc_id, n["name"], n["friendly"], zone_names.get(zone, ""), ui_maps.get(zone) or 0,
                        round(x, 1) if x is not None else None, round(y, 1) if y is not None else None])
        return out
    return vendors_of


def both_factions(vendors):
    """Up to MAX_VENDORS per faction, so neither side loses all its vendors."""
    out, n = [], {"A": 0, "H": 0}
    for v in vendors:
        sides = [f for f in ("A", "H") if f in (v[2] or "")]
        if any(n[f] < MAX_VENDORS for f in sides):
            out.append(v)
            for f in sides:
                n[f] += 1
    return out


def apply_forever_vendors(recipes, item_info, items, limited_items=()):
    try:
        vendors_of = forever_vendor_lookup()
    except Exception as err:        # no QuestieDB installed: keep the classic data
        farm.log(f"  Forever vendors skipped ({err})")
        return
    changed = {"toVendor": 0, "toDrop": 0, "unknown": 0}
    for r in recipes.values():
        if r["src"] == "trainer":
            continue
        v = vendors_of(r["recipeItem"])
        if v is None:
            changed["unknown"] += 1
            continue                # not in QuestieDB: keep what VMaNGOS says
        if v:
            if r["src"] != "vendor":
                changed["toVendor"] += 1
                r["recipeBuy"] = (items.get(r["recipeItem"]) or {}).get("buy_price") or 0
            r["src"] = "vendor"
        elif r["src"] == "vendor":
            changed["toDrop"] += 1
            r["src"], r["recipeBuy"] = "drop", 0
        r["vendors"] = both_factions(v)
    for item_id, info in item_info.items():
        v = vendors_of(int(item_id))
        if v is not None:
            # QuestieDB has no stock numbers: classic limited-stock items stay "not a vendor material"
            info["vendor"] = bool(v) and int(item_id) not in limited_items
            info["vendorFactions"] = "".join(sorted(set("".join(x[2] for x in v))))
            info["vendors"] = both_factions(v)
    farm.log(f"  Forever vendors (QuestieDB): {changed['toVendor']} recipes now vendor-sold, "
             f"{changed['toDrop']} no longer sold, {changed['unknown']} not in QuestieDB (kept)")


def build():
    zip_path = farm.get_vmangos_zip()
    farm.log("Reading recipe tables from VMaNGOS (takes a minute)...")
    t = farm.read_vmangos_tables(zip_path, ["skill_line_ability", "spell_template", "npc_trainer",
                                            "npc_vendor", "item_template"])
    spells = latest_by_build(t["spell_template"], "entry")
    abilities = latest_by_build(t["skill_line_ability"], "id")
    items = farm.latest_patch_rows(t["item_template"], "entry")

    # Recipes a trainer teaches (the trainer row may name the "teach" spell
    # that triggers the real recipe, so both are accepted). Keep the cheapest cost.
    trainer_cost = {}
    for r in t["npc_trainer"]:
        if (r.get("build_max") or MAX_BUILD) < MAX_BUILD and r.get("build_max"):
            continue
        sid, cost, need = r["spell"], r.get("spellcost") or 0, r.get("reqskillvalue") or 1
        targets = [sid]
        sp = spells.get(sid)
        if sp and sp.get("effect1") == EFFECT_LEARN_SPELL and sp.get("effectTriggerSpell1"):
            targets.append(sp["effectTriggerSpell1"])
        for s in targets:
            if s not in trainer_cost or cost < trainer_cost[s][0]:
                trainer_cost[s] = (cost, need)

    # Items any vendor sells (thread, vials, flux, ...): their buy price is fixed
    vendor_items = {r["item"] for r in t["npc_vendor"]}
    # ...but a MATERIAL only counts as vendor-bought when some vendor has it in
    # unlimited stock: herb vendors hold 1-3 Peacebloom / Silverleaf, not the
    # 76 a route needs. (Recipes are different: you need one, limited is fine.)
    unlimited_items = {r["item"] for r in t["npc_vendor"] if not (r.get("maxcount") or 0)}

    # Recipe items ("Pattern: ...", "Recipe: ..."): the item's spell teaches the recipe
    recipe_item = {}   # recipe spell -> (item id, learn skill, vendor sells it?, vendor price)
    for iid, it in items.items():
        if it.get("class") != 9:
            continue
        for i in range(1, 6):
            sid = it.get(f"spellid_{i}") or 0
            sp = spells.get(sid)
            if not sp:
                continue
            target = sp.get("effectTriggerSpell1") if sp.get("effect1") == EFFECT_LEARN_SPELL else sid
            if target:
                prev = recipe_item.get(target)
                cand = (iid, it.get("required_skill_rank") or 1, iid in vendor_items, it.get("buy_price") or 0)
                # prefer a vendor-sold copy
                if not prev or (cand[2] and not prev[2]):
                    recipe_item[target] = cand

    recipes = {}
    used_items = set()
    for a in abilities.values():
        prof = PROFESSIONS.get(a["skill_id"])
        if not prof:
            continue
        sp = spells.get(a["spell_id"])
        auto = (a.get("learn_on_get_skill") or 0) > 0     # learned with the profession itself
        ritem = recipe_item.get(a["spell_id"])
        if not sp or (a["spell_id"] not in trainer_cost and not auto and not ritem):
            continue      # no known way to learn it
        cost, need = trainer_cost.get(a["spell_id"], (0, 1))
        src = "trainer"
        if a["spell_id"] not in trainer_cost and not auto:
            src = "vendor" if ritem[2] else "drop"
            need = ritem[1]
        grey, yellow = a.get("max_value") or 0, a.get("min_value") or 0
        if grey <= 0:
            continue
        mats = []
        for i in range(1, 9):
            item, count = sp.get(f"reagent{i}") or 0, sp.get(f"reagentCount{i}") or 0
            if item > 0 and count > 0:
                mats.append([item, count])
                used_items.add(item)
        if not mats:
            continue
        makes, makes_count = 0, 1
        if sp.get("effect1") == EFFECT_CREATE_ITEM and sp.get("effectItemType1"):
            makes = sp["effectItemType1"]
            makes_count = max(1, (sp.get("effectBasePoints1") or 0) + 1)
            used_items.add(makes)
        recipes[str(a["spell_id"])] = {
            "prof": prof, "name": sp.get("name") or "?", "learn": max(1, need),
            "yellow": yellow, "grey": grey, "mats": mats, "makes": makes, "count": makes_count,
            "train": cost, "src": src,
        }
        if src != "trainer":
            recipes[str(a["spell_id"])]["recipeItem"] = ritem[0]
            recipes[str(a["spell_id"])]["recipeBuy"] = ritem[3] if ritem[2] else 0
            used_items.add(ritem[0])

    item_info = {}
    for item_id in used_items:
        r = items.get(item_id)
        if r:
            item_info[str(item_id)] = {"name": r.get("name"), "buy": r.get("buy_price") or 0,
                                       "sell": r.get("sell_price") or 0, "vendor": item_id in unlimited_items,
                                       "limited": item_id in vendor_items and item_id not in unlimited_items}

    # WoW: Forever vendors (QuestieDB Forever): who REALLY sells each recipe and
    # material on Forever, for which faction, and where. VMaNGOS is classic data -
    # Forever moved and removed vendors (e.g. Orgrimmar's fishing supplier doesn't
    # sell Recipe: Brilliant Smallfish; Undercity's does).
    apply_forever_vendors(recipes, item_info, items, vendor_items - unlimited_items)

    OUTPUT_FILE.parent.mkdir(exist_ok=True)
    OUTPUT_FILE.write_text(json.dumps({"recipes": recipes, "items": item_info}, separators=(",", ":")), encoding="utf-8")
    per = {}
    for r in recipes.values():
        k = r["prof"] + "/" + r["src"]
        per[k] = per.get(k, 0) + 1
    farm.log(f"Wrote {OUTPUT_FILE.name}: {len(recipes)} recipes {per}, {len(item_info)} items")


if __name__ == "__main__":
    build()
