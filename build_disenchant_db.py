"""
Forever Gold Router - build_disenchant_db.py

Builds sync_data/disenchant_db.json: what each item turns into when you
disenchant it (materials, chance, average amount) and the Enchanting skill
needed. Data comes from the open-source VMaNGOS database that
build_farm_db.py already downloaded (vanilla 1.12 rules, GPL).

Output:
{
  "groups": { "<disenchantId>": [[materialItemId, chancePercent, avgCount], ...] },
  "items":  { "<itemId>": [disenchantId, requiredSkill] }
}
Run once (and after big patches):  python build_disenchant_db.py
"""
import json
from pathlib import Path

import build_farm_db as farm  # reuse the VMaNGOS download + SQL parsing

OUTPUT_FILE = Path(__file__).resolve().parent / "sync_data" / "disenchant_db.json"


def required_skill(item_level):
    """Classic rule of thumb: Enchanting skill needed to disenchant by item level."""
    steps = [(20, 1), (25, 25), (30, 50), (35, 75), (40, 100), (45, 125),
             (50, 150), (55, 175), (60, 200), (65, 225)]
    for max_level, skill in steps:
        if item_level <= max_level:
            return skill
    return 250


def build():
    zip_path = farm.get_vmangos_zip()
    farm.log("Reading disenchant tables from VMaNGOS...")
    t = farm.read_vmangos_tables(zip_path, ["disenchant_loot_template", "item_template"])
    items = farm.latest_patch_rows(t["item_template"], "entry")
    loot = farm.group_loot_rows(t["disenchant_loot_template"])

    groups = {}
    for de_id, rows in loot.items():
        chances = farm.loot_probabilities(rows, {})
        mats = []
        for r in rows:
            if r["mincountOrRef"] < 0 or r["item"] not in chances:
                continue
            avg = (max(1, r["mincountOrRef"]) + max(1, r["maxcount"])) / 2
            mats.append([r["item"], round(chances[r["item"]] * 100, 2), avg])
        if mats:
            groups[str(de_id)] = mats

    item_map = {}
    for item_id, r in items.items():
        de_id = r.get("disenchant_id") or 0
        if de_id and str(de_id) in groups:
            item_map[str(item_id)] = [de_id, required_skill(r.get("item_level") or 0)]

    OUTPUT_FILE.parent.mkdir(exist_ok=True)
    OUTPUT_FILE.write_text(json.dumps({"groups": groups, "items": item_map}, separators=(",", ":")), encoding="utf-8")
    farm.log(f"Wrote {OUTPUT_FILE}: {len(groups)} disenchant groups, {len(item_map)} items")


if __name__ == "__main__":
    build()
