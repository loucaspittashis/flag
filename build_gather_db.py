"""
build_gather_db.py - build sync_data/gather_db.json for the WoW: Forever gold addon:
mining nodes, herb nodes (what they drop, where they are) and skinning loot.

Where the data comes from
-------------------------
* WHERE nodes are:  QuestieDB (local addon, read-only).  QuestieDB stores game objects
  ("X-Object-..." lines in QuestieDB_Forever.toc) including every mining vein and herb,
  with spawn points already converted to zone map coordinates (0-100 %) per AreaId.
  That is Forever-specific data, so we do NOT need any world->map conversion.
  AreaId -> UiMapID comes from QuestieDB's support/Forever/Zones/areaIdToUiMapId.lua.
* WHAT nodes / skinning drop:  VMaNGOS world database (same cached zip that
  build_farm_db.py uses): gameobject_template (data1 = loot id of a type-3 "chest"),
  gameobject_loot_template, skinning_loot_template (creature_template.skinning_loot_id),
  reference_loot_template (shared gem / leather tables) and item_template (names).
* Required gathering skill:  not in the SQL dump (it lives in Lock.dbc), so it comes from
  the small hand-written NODE_SKILL table below (classic 1.12 values).

All the heavy lifting (TOC decoding, SQL parsing, loot maths) is imported from
build_farm_db.py, nothing is downloaded if the VMaNGOS zip is already cached.

Run:  python build_gather_db.py      (safe to re-run; only writes gather_db.json)
"""

import json
import re
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path

import build_farm_db as farm   # QuestieStore, VMaNGOS reader, loot maths, zone names ...

# =====================================================================================
# SETTINGS
# =====================================================================================
OUTPUT_FILE = Path(__file__).resolve().parent / "sync_data" / "gather_db.json"

MAX_POINTS_PER_SPOT = 6     # representative map points kept per (node, zone)
MIN_DROP_CHANCE = 0.1       # percent; rarer drops are left out
INCLUDE_INSTANCE_SPOTS = True   # nodes inside dungeons (no map points, only a count)

# Gathering nodes we know about: name -> (kind, required skill).
# "Ooze Covered ..." veins use the same skill as the normal vein (prefix is stripped).
# Names that are NOT listed here are ignored (e.g. quest objects like "Laden Mushroom").
# Skill None = node exists in Forever but the requirement is unknown to us.
NODE_SKILL = {
    # ---- Mining ----
    "Copper Vein": ("mining", 1),
    "Poor Copper Vein": ("mining", None),         # Forever-only object
    "Tin Vein": ("mining", 65),
    "Incendicite Mineral Vein": ("mining", 65),
    "Silver Vein": ("mining", 75),
    "Lesser Bloodstone Deposit": ("mining", 75),
    "Iron Deposit": ("mining", 125),
    "Cold Iron Deposit": ("mining", None),        # Forever-only object
    "Indurium Mineral Vein": ("mining", 150),
    "Gold Vein": ("mining", 155),
    "Fool's Gold Vein": ("mining", None),         # Forever-only object
    "Mithril Deposit": ("mining", 175),
    "Truesilver Deposit": ("mining", 230),
    "Dark Iron Deposit": ("mining", 230),
    "Starsilver Vein": ("mining", None),          # Forever-only object
    "Small Thorium Vein": ("mining", 245),
    "Rich Thorium Vein": ("mining", 275),
    "Hakkari Thorium Vein": ("mining", 275),
    "Small Obsidian Chunk": ("mining", 305),
    "Large Obsidian Chunk": ("mining", 305),
    # ---- Herbalism ----
    "Peacebloom": ("herb", 1),
    "Silverleaf": ("herb", 1),
    "Wilted Peacebloom": ("herb", None),          # Forever-only object
    "Stunted Silverleaf": ("herb", None),         # Forever-only object
    "Earthroot": ("herb", 15),
    "Mageroyal": ("herb", 50),
    "Briarthorn": ("herb", 70),
    "Stranglekelp": ("herb", 85),
    "Bruiseweed": ("herb", 100),
    "Wild Steelbloom": ("herb", 115),
    "Grave Moss": ("herb", 120),
    "Kingsblood": ("herb", 125),
    "Liferoot": ("herb", 150),
    "Fadeleaf": ("herb", 160),
    "Goldthorn": ("herb", 170),
    "Khadgar's Whisker": ("herb", 185),
    "Wintersbite": ("herb", 195),
    "Firebloom": ("herb", 205),
    "Purple Lotus": ("herb", 210),
    "Arthas' Tears": ("herb", 220),
    "Sungrass": ("herb", 230),
    "Blindweed": ("herb", 235),
    "Ghost Mushroom": ("herb", 245),
    "Gromsblood": ("herb", 250),
    "Golden Sansam": ("herb", 260),
    "Dreamfoil": ("herb", 270),
    "Mountain Silversage": ("herb", 280),
    "Plaguebloom": ("herb", 285),
    "Icecap": ("herb", 290),
    "Black Lotus": ("herb", 300),
    "Bloodvine": ("herb", 300),
}

OBJECT_NAME, OBJECT_SPAWNS = 1, 4    # field numbers from QuestieDB/src/meta/objectMeta.lua

# =====================================================================================
# Helpers
# =====================================================================================


def node_info(name):
    """(kind, skill) for a node name, or None if it is not a gathering node."""
    if not name:
        return None
    return NODE_SKILL.get(re.sub(r"^Ooze Covered ", "", name))


def average_counts(rows, references, depth=0):
    """{itemId: average stack size} for the item rows (references are followed)."""
    counts = {}
    for r in rows:
        if r["mincountOrRef"] < 0:
            if depth < 5:
                for item, avg in average_counts(references.get(-r["mincountOrRef"], []),
                                                references, depth + 1).items():
                    counts.setdefault(item, avg)
        else:
            counts.setdefault(r["item"], (max(1, r["mincountOrRef"]) + max(1, r["maxcount"])) / 2)
    return counts


def without_conditions(rows):
    """Loot rows that need no special condition (quest, zone, event ...)."""
    return [r for r in rows if not r.get("condition_id")]


def drop_table(loot_rows, references, plain_references):
    """{"itemId": [chancePercent, avgCount]} per loot, sorted by chance.

    Items that can only drop under a VMaNGOS condition (e.g. a quest is active or a
    special zone) get a third element 1: [chance, avgCount, 1]."""
    plain = farm.loot_probabilities(without_conditions(loot_rows), plain_references)
    every = farm.loot_probabilities(loot_rows, references)
    counts = average_counts(loot_rows, references)
    out = {}
    for item, p in sorted(every.items(), key=lambda kv: -plain.get(kv[0], kv[1] / 1000)):
        conditional = item not in plain
        p = every[item] if conditional else plain[item]
        if p * 100 >= MIN_DROP_CHANCE:
            entry = [farm.round_chance(p * 100), round(counts.get(item, 1), 2)]
            if conditional:
                entry.append(1)
            out[str(item)] = entry
    return out


# =====================================================================================
# Build
# =====================================================================================


def build():
    started = datetime.now(timezone.utc)

    # ---- 1. QuestieDB: which gathering objects exist in Forever, and where ----------
    farm.log(f"Reading QuestieDB objects from {farm.QUESTIE_TOC.name} ...")
    store = farm.QuestieStore(farm.QUESTIE_TOC)
    zone_names, ui_maps, instance_areas = farm.load_zone_info()
    questie_nodes = {}                       # entry -> (name, {zone: [[x, y], ...]})
    for obj_id in store.ids("Object"):
        name = store.row("Object", obj_id).get(OBJECT_NAME)
        if node_info(name):
            questie_nodes[obj_id] = (name, farm.as_zone_map(store.table("Object", obj_id, OBJECT_SPAWNS)))
    farm.log(f"  {len(questie_nodes)} gathering objects in QuestieDB")

    # ---- 2. VMaNGOS: templates, loot tables, skinning ---------------------------------
    zip_path = farm.get_vmangos_zip()
    farm.log("Parsing VMaNGOS tables (gameobjects, loot, skinning, items) ...")
    t = farm.read_vmangos_tables(zip_path, [
        "gameobject_template", "gameobject_loot_template", "skinning_loot_template",
        "reference_loot_template", "creature_template", "item_template"])
    templates = farm.latest_patch_rows(t["gameobject_template"], "entry")
    creatures = farm.latest_patch_rows(t["creature_template"], "entry")
    item_names = {i: r["name"] for i, r in farm.latest_patch_rows(t["item_template"], "entry").items()}
    go_loot = farm.group_loot_rows(t["gameobject_loot_template"])
    skin_loot = farm.group_loot_rows(t["skinning_loot_template"])
    references = farm.group_loot_rows(t["reference_loot_template"])
    plain_refs = {k: without_conditions(v) for k, v in references.items()}

    # ---- 3. Nodes: Questie objects + VMaNGOS type-3 templates with a known name ------
    node_ids = set(questie_nodes)
    node_ids |= {e for e, r in templates.items() if r["type"] == 3 and node_info(r["name"])}

    def loot_of(tpl):
        """(drops per loot, average loots per node) for a type-3 template.
        Type-3 'chest' fields: data1 = loot id, data4/data5 = min/max times it can be
        looted before it despawns (mining veins: often 2-4, herbs: 1)."""
        if not tpl or tpl["type"] != 3 or not tpl["data1"]:
            return {}, None
        drops = drop_table(go_loot.get(tpl["data1"], []), references, plain_refs)
        uses = (max(1, tpl["data4"]) + max(1, tpl["data5"], tpl["data4"])) / 2
        return drops, uses

    # Canonical template per name (the most common classic one) for Forever-only copies
    # that have no VMaNGOS loot of their own (e.g. object 657382 'Peacebloom').
    by_name = {}
    for e in sorted(templates):
        tpl = templates[e]
        if node_info(tpl["name"]) and loot_of(tpl)[0]:
            by_name.setdefault(tpl["name"], e)

    nodes, used_items = {}, set()
    for entry in sorted(node_ids):
        tpl = templates.get(entry)
        name = questie_nodes[entry][0] if entry in questie_nodes else tpl["name"]
        kind, skill = node_info(name)
        drops, uses = loot_of(tpl)
        node = {"name": name, "kind": kind, "skill": skill}
        if not drops and name in by_name:                 # borrow from same-named node
            drops, uses = loot_of(templates[by_name[name]])
            node["dropsFrom"] = by_name[name]
        node["loots"] = uses        # average number of loot rolls per node (None = unknown)
        node["drops"] = drops
        used_items.update(int(i) for i in drops)
        nodes[str(entry)] = node

    # ---- 4. Spots: one per (node, zone) from Questie spawn points ---------------------
    spots, instance_spots, nodes_without_spawns = [], 0, []
    for entry in sorted(node_ids):
        spawns = questie_nodes.get(entry, (None, {}))[1]
        if not spawns:
            nodes_without_spawns.append(entry)
            continue
        for zone, points in sorted(spawns.items()):
            coords = [p[:2] for p in points if len(p) >= 2 and p[0] >= 0 and p[1] >= 0]
            is_instance = zone in instance_areas or not coords   # -1,-1 = inside an instance
            if is_instance and not INCLUDE_INSTANCE_SPOTS:
                continue
            spot = {
                "node": entry,
                "zone": zone,
                "zoneName": zone_names.get(zone),
                "uiMapID": ui_maps.get(zone) or None,
                "count": len(points),
                "points": farm.representative_points(coords, MAX_POINTS_PER_SPOT),
            }
            if is_instance:
                spot["instance"] = True
                instance_spots += 1
            spots.append(spot)

    # ---- 5. Skinning: every creature with a skinning loot table -----------------------
    skinning = {}
    for cid in sorted(creatures):
        loot_id = creatures[cid].get("skinning_loot_id") or 0
        if loot_id and loot_id in skin_loot:
            drops = drop_table(skin_loot[loot_id], references, plain_refs)
            if drops:
                skinning[str(cid)] = drops
                used_items.update(int(i) for i in drops)

    # ---- 6. Item names (VMaNGOS, then QuestieDB for anything missing) ----------------
    items = {}
    for item in sorted(used_items):
        name = item_names.get(item) or store.row("Item", item).get(farm.ITEM_NAME)
        items[str(item)] = name

    stats = {
        "nodes": len(nodes),
        "miningNodes": sum(1 for n in nodes.values() if n["kind"] == "mining"),
        "herbNodes": sum(1 for n in nodes.values() if n["kind"] == "herb"),
        "nodesWithoutDrops": sum(1 for n in nodes.values() if not n["drops"]),
        "nodesWithoutQuestieSpawns": len(nodes_without_spawns),
        "spots": len(spots),
        "instanceSpots": instance_spots,
        "spotsWithoutUiMap": sum(1 for s in spots if s["uiMapID"] is None and not s.get("instance")),
        "skinningCreatures": len(skinning),
        "items": len(items),
    }
    zip_name = Path(zip_path).name
    source = {
        "generated": started.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "generator": "build_gather_db.py",
        "questie": {"toc": farm.QUESTIE_TOC.name, "buildCommit": store.meta.get("X-BUILD-COMMIT"),
                    "buildTime": store.meta.get("X-BUILD-TIME"), "license": "GPL-3.0"},
        "vmangos": {"file": zip_name, "patch": farm.VMANGOS_PATCH, "license": "GPL-2.0",
                    "url": f"https://github.com/vmangos/core/releases/download/db_latest/{zip_name}"},
        "notes": [
            "nodes: key = gameobject entry. drops = {itemId: [percent chance per loot, average count]}.",
            "loots = average times one node can be looted (VMaNGOS data4/data5; veins 1-4, herbs 1).",
            "Expected items per node = chance/100 * avgCount * loots.",
            "A third element 1 in a drop = only drops under a VMaNGOS condition (quest/zone/event).",
            "dropsFrom = Forever-only object without own loot data; drops copied from that same-named entry.",
            "skill = required Mining/Herbalism skill from a hand-written classic table (null = unknown).",
            "spots: QuestieDB (Forever) spawn points; zone = AreaId, points = map percent (0-100) on uiMapID.",
            "count = number of spawn points of that node in that zone; points = up to %d representative ones."
            % MAX_POINTS_PER_SPOT,
            "instance spots have no points (inside a dungeon), only a count.",
            "Several entries can share one name (e.g. many 'Copper Vein' objects); sum them per name.",
            "skinning: key = creature entry, same [percent, avgCount] format.",
            "Drops below %.2f%% omitted. Loot data is VMaNGOS patch 1.12, not Forever-verified." % MIN_DROP_CHANCE,
        ],
        "nodesWithoutQuestieSpawns": nodes_without_spawns,
        "stats": stats,
    }
    write_json(OUTPUT_FILE, {"source": source, "items": items, "nodes": nodes,
                             "skinning": skinning, "spots": spots})
    farm.log(f"Wrote {OUTPUT_FILE} ({OUTPUT_FILE.stat().st_size / 1e6:.2f} MB)")
    for k, v in stats.items():
        farm.log(f"  {k}: {v}")


def write_json(path, data):
    """Compact JSON, one node / creature / spot per line (small but grep-able)."""
    def dump(obj):
        return json.dumps(obj, ensure_ascii=False, separators=(",", ":"))

    lines = ["{", f'"source":{json.dumps(data["source"], ensure_ascii=False, indent=1)},']
    sections = ["items", "nodes", "skinning", "spots"]
    for n, section in enumerate(sections):
        value = data[section]
        end = "," if n < len(sections) - 1 else ""
        if isinstance(value, dict):
            body = [f"{dump(k)}:{dump(v)}" for k, v in value.items()]
            lines += [f'"{section}":{{', ",\n".join(body), "}" + end]
        else:
            lines += [f'"{section}":[', ",\n".join(dump(v) for v in value), "]" + end]
    lines.append("}")
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text("\n".join(lines) + "\n", encoding="utf-8")
    tmp.replace(path)
    json.loads(path.read_text(encoding="utf-8"))   # sanity check: output is valid JSON


if __name__ == "__main__":
    build()
