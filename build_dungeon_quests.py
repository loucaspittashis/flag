"""
Build FLAG/DungeonQuests.lua: every dungeon quest and every quest that leads
up to one (its pre-quest chain), with where each one is picked up, so FLAG can
tell you when you walk past a dungeon quest you can take.
Source: the installed QuestieDB addon (GPL), read as data (build_farm_db.QuestieStore).

    python build_dungeon_quests.py
"""
from pathlib import Path

import build_farm_db as farm

HERE = Path(__file__).parent
OUT = HERE / "FLAG" / "DungeonQuests.lua"

Q_END, Q_OBJECTIVES = 3, 10
Q_NAME, Q_START, Q_REQLVL, Q_LVL, Q_RACES, Q_CLASSES = 1, 2, 4, 5, 6, 7
Q_PREGROUP, Q_PRESINGLE, Q_ZONE, Q_SKILL, Q_MAXLVL = 12, 13, 17, 18, 32
Q_BREADCRUMB_FOR, Q_BREADCRUMBS = 27, 28
OBJ_NAME, OBJ_SPAWNS = 1, 4
# NPCs WoW: Forever renamed (QuestieDB has the Classic name; the Target
# button needs the in-game one). Checked in game.
FOREVER_NPC_NAMES = {
    8479: "Velarok Windblade",   # Classic: Kalaran Windblade (Searing Gorge)
}
MAX_SPAWNS = 4          # per quest giver (some NPCs have many spawn points)
SKIP_INSTANCES = {"Alterac Valley", "Warsong Gulch", "Arathi Basin", "Deeprun Tram",
                  # raids (dungeons only) and places that aren't dungeons
                  "Naxxramas", "Zul'Gurub", "Temple of Ahn'Qiraj", "Ruins of Ahn'Qiraj", "Molten Core",
                  "Blackwing Lair", "Onyxia's Lair", "Ruins of Lordaeron", "City of Dalaran"}
# WoW: Forever's new dungeons aren't in QuestieDB's dungeon list (yet): their area IDs
FOREVER_DUNGEONS = {16620: "Alcaz Prison", 16554: "Blackmaw Hold", 16550: "The Drowned City",
                    16842: "Krol'dok Stronghold", 17780: "Krol'dok Stronghold",
                    16667: "The Shaper's Terrace", 16985: "The Shaper's Terrace"}


def lua_str(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ").replace("\r", " ") + '"'


def as_list(v):
    if v is None:
        return []
    if isinstance(v, dict):
        return [v[k] for k in sorted(v)]
    return list(v)


def spots(spawns, ui_maps, instances, name, is_object=False):
    out = []
    for zone, pts in (farm.as_zone_map(spawns) or {}).items():
        zone = int(zone)
        if zone in instances or zone not in ui_maps:
            continue
        for p in as_list(pts):
            p = as_list(p)
            if len(p) >= 2 and p[0] is not None and p[0] >= 0:
                out.append((ui_maps[zone], round(float(p[0]), 1), round(float(p[1]), 1), name, is_object))
            if len(out) >= MAX_SPAWNS:
                return out
    return out


def build():
    store = farm.QuestieStore(farm.QUESTIE_TOC)
    names, ui_maps, instances = farm.load_zone_info()
    for area, name in FOREVER_DUNGEONS.items():
        instances.add(area)
        names[area] = name
    quests = {}
    for qid in store.ids("Quest"):
        r = store.row("Quest", qid)
        quests[qid] = {
            "name": r.get(Q_NAME), "zone": r.get(Q_ZONE), "req": r.get(Q_REQLVL) or 0,
            "lvl": r.get(Q_LVL) or 0, "races": r.get(Q_RACES) or 0, "classes": r.get(Q_CLASSES) or 0,
            "maxlvl": r.get(Q_MAXLVL) or 0,
            "skill": store.table("Quest", qid, Q_SKILL),
            "start": store.table("Quest", qid, Q_START),
            "preS": [int(x) for x in as_list(store.table("Quest", qid, Q_PRESINGLE))],
            "preG": [int(x) for x in as_list(store.table("Quest", qid, Q_PREGROUP))],
            "crumbFor": r.get(Q_BREADCRUMB_FOR) or 0,
            "end": store.table("Quest", qid, Q_END),
            "objectives": store.table("Quest", qid, Q_OBJECTIVES),
            "crumbs": [int(x) for x in as_list(store.table("Quest", qid, Q_BREADCRUMBS))],
        }

    # dungeon quests, then every quest before them in their chains
    wanted = {}
    for qid, q in quests.items():
        z = q["zone"]
        if z in instances and names.get(z) not in SKIP_INSTANCES and q["name"]:
            wanted[qid] = names.get(z, "a dungeon")
    # breadcrumbs ("go and see X", e.g. The Missing Kor'kron sending you to
    # Dustwallow) lead up to a quest too
    crumbs_of = {}
    for qid, q in quests.items():
        if q["crumbFor"]:
            crumbs_of.setdefault(int(q["crumbFor"]), []).append(qid)
    # "go and speak with X" quests that aren't marked as breadcrumbs: a quest
    # that ends at the NPC who starts the FIRST quest of a chain, at about the
    # same level (The Missing Kor'kron: Eitrigg in Orgrimmar -> Nazeer Bloodspike)
    def npcs(field):
        f = as_list(field)
        return {int(x) for x in as_list(f[0] if f else None)}
    ends_at = {}
    for qid, q in quests.items():
        for n in npcs(q["end"]):
            ends_at.setdefault(n, []).append(qid)

    def has_objectives(q):
        obj = q["objectives"]
        if not obj:
            return False
        return any(as_list(part) for part in as_list(obj))

    def talk_to(qid):
        q = quests[qid]
        if q["preS"] or q["preG"]:
            return []
        out = []
        for n in npcs(q["start"]):
            for other in ends_at.get(n, []):
                o = quests[other]
                # a real "go and speak with X": started by SOMEONE ELSE (you travel)
                # and nothing to kill or collect - not just any quest handed in to X
                if (other != qid and abs((o["lvl"] or 0) - (q["lvl"] or 0)) <= 3 and not o["skill"]
                        and not (npcs(o["start"]) & {n}) and not has_objectives(o)):
                    out.append(other)
        return out

    todo = list(wanted)
    while todo:
        qid = todo.pop()
        for pre in (quests[qid]["preS"] + quests[qid]["preG"] + quests[qid]["crumbs"]
                    + crumbs_of.get(qid, [])):
            if pre in quests and pre not in wanted:
                wanted[pre] = wanted[qid]      # leads up to that dungeon
                todo.append(pre)
        # one "go and speak with" step only: not followed further back, or
        # every quest that ends at a quest giver would be pulled in
        for pre in talk_to(qid):
            if pre in quests and pre not in wanted:
                wanted[pre] = wanted[qid]

    npc_cache, obj_cache = {}, {}

    def npc_spots(nid):
        if nid not in npc_cache:
            row = store.row("Npc", nid)
            npc_cache[nid] = spots(store.table("Npc", nid, farm.NPC_SPAWNS), ui_maps, instances,
                                   FOREVER_NPC_NAMES.get(nid) or row.get(farm.NPC_NAME) or f"NPC {nid}")
        return npc_cache[nid]

    def obj_spots(oid):
        if oid not in obj_cache:
            row = store.row("Object", oid)
            obj_cache[oid] = spots(store.table("Object", oid, OBJ_SPAWNS), ui_maps, instances,
                                   row.get(OBJ_NAME) or f"Object {oid}", True)
        return obj_cache[oid]

    lines, kept, chain = [], 0, 0
    for qid in sorted(wanted):
        q = quests[qid]
        if q["skill"]:
            continue                      # profession quests: not for everyone
        start = as_list(q["start"])
        at = []
        for nid in as_list(start[0] if len(start) > 0 else None):
            at += npc_spots(int(nid))
        for oid in as_list(start[1] if len(start) > 1 else None):
            at += obj_spots(int(oid))
        if not at:
            continue                      # started by an item, or no known place
        is_dungeon = q["zone"] in instances
        kept += 1
        chain += 0 if is_dungeon else 1
        races = int(q["races"]) & 0xFFFFFFFF
        races = 0 if races in (0, 0xFFFFFFFF) else races
        pre_s = ",".join(str(x) for x in q["preS"] if x in quests)
        pre_g = ",".join(str(x) for x in q["preG"] if x in quests)
        # 5th value true = an object (a chest, a sign...): can't be targeted
        at_txt = ",".join(f"{{{m},{x},{y},{lua_str(n)}{',true' if o else ''}}}" for m, x, y, n, o in at)
        lines.append(
            f"    [{qid}] = {{ n = {lua_str(q['name'])}, d = {lua_str(wanted[qid])}, "
            f"step = {'false' if is_dungeon else 'true'}, req = {int(q['req'])}, lvl = {int(q['lvl'])}, "
            f"max = {int(q['maxlvl'])}, r = {races}, c = {int(q['classes'])}, "
            f"pre = {{{pre_s}}}, preAll = {{{pre_g}}}, at = {{{at_txt}}} }},")
    head = [
        "-- Generated by build_dungeon_quests.py from QuestieDB (GPL) - do not edit by hand.",
        "-- Dungeon quests and the quests that lead up to them, with where they're picked up.",
        "-- d = the dungeon, step = a quest earlier in the chain, pre = any one of these first,",
        "-- preAll = all of these first, at = {uiMapID, x, y, giver name, isObject}, r/c = race/class masks.",
        "local ADDON, ns = ...",
        "ns.DungeonQuests = {",
    ]
    OUT.write_text("\n".join(head + lines + ["}", ""]), encoding="utf-8", newline="\n")
    print(f"{kept} quests written ({kept - chain} dungeon quests, {chain} chain steps) -> {OUT}")


if __name__ == "__main__":
    build()
