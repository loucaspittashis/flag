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
                                       "sell": r.get("sell_price") or 0, "vendor": item_id in vendor_items}

    OUTPUT_FILE.parent.mkdir(exist_ok=True)
    OUTPUT_FILE.write_text(json.dumps({"recipes": recipes, "items": item_info}, separators=(",", ":")), encoding="utf-8")
    per = {}
    for r in recipes.values():
        k = r["prof"] + "/" + r["src"]
        per[k] = per.get(k, 0) + 1
    farm.log(f"Wrote {OUTPUT_FILE.name}: {len(recipes)} recipes {per}, {len(item_info)} items")


if __name__ == "__main__":
    build()
