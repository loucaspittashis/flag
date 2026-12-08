"""
Build FLAGDungeons/Data.lua for FLAG Dungeons & Attunements.

Sources (all in this folder, collected from wowhead.com/forever in Dec 2026):
  overview.json       - every Forever dungeon: guide, levels, entrance
  wowhead_guides.json - each dungeon guide's quest IDs
  quest_sides.json    - each of those quests' faction
  attunements.json    - attunement / key chains and the Cozy Sleeping Bag chain
Bosses: BOSSES below, in the order you meet them. Checked against Wowhead's
Forever guides and zone NPC lists (classic dungeons) and the overview guide's
boss lists (Forever's new dungeons).

    python tools/dungeons/build_data.py
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from routes import ROUTES  # noqa: E402

HERE = Path(__file__).parent
OUT = HERE.parent.parent / "FLAGDungeons" / "Data.lua"

# key: (names the game uses for the instance, [ (npcID, name, wing or None), ... ])
# A "wing" splits dungeons with several parts (Scarlet Monastery, Dire Maul...).
BOSSES = {
    "Hall of Thanes": (["The Hall of Thanes", "Hall of Thanes"], [
        (261306, "Faldrim Anvilmar", None), (261316, "Magmatus", None), (261311, "Plunder", None),
        (261319, "Durgen Dirgehammer", None)]),
    "Ragefire Chasm": (["Ragefire Chasm"], [
        (11517, "Oggleflint", None), (11520, "Taragaman the Hungerer", None), (11518, "Jergosh the Invoker", None),
        (11519, "Bazzalan", None)]),
    "Ruins of Lordaeron": (["Ruins of Lordaeron"], [
        (250483, "Witherfang", None), (250660, "The Baron", None), (256035, "Viktor the Vile", None),
        (250631, "The Abandoned", None), (256097, "Bjork", None), (250657, "Rath'mael", None)]),
    "Wailing Caverns": (["Wailing Caverns"], [
        (3653, "Kresh", None), (3671, "Lady Anacondra", None), (3669, "Lord Cobrahn", None),
        (5912, "Deviate Faerie Dragon (rare)", None), (3670, "Lord Pythas", None), (3674, "Skum", None),
        (3673, "Lord Serpentis", None), (5775, "Verdan the Everliving", None), (3654, "Mutanus the Devourer", None)]),
    "The Deadmines": (["The Deadmines", "Deadmines"], [
        (644, "Rhahk'Zor", None), (3586, "Miner Johnson (rare)", None), (642, "Sneed's Shredder", None),
        (643, "Sneed", None), (1763, "Gilnid", None), (646, "Mr. Smite", None), (647, "Captain Greenskin", None),
        (639, "Edwin VanCleef", None), (645, "Cookie", None)]),
    "Shadowfang Keep": (["Shadowfang Keep"], [
        (3914, "Rethilgore", None), (3886, "Razorclaw the Butcher", None), (3887, "Baron Silverlaine", None),
        (4278, "Commander Springvale", None), (4279, "Odo the Blindwatcher", None),
        (3872, "Deathsworn Captain (rare)", None), (4274, "Fenrus the Devourer", None),
        (3927, "Wolf Master Nandos", None), (4275, "Archmage Arugal", None)]),
    "The Stockade": (["The Stockade", "Stormwind Stockade"], [
        (1696, "Targorr the Dread", None), (1666, "Kam Deepfury", None), (1717, "Hamhock", None),
        (1716, "Bazil Thredd", None), (1663, "Dextren Ward", None), (1720, "Bruegal Ironknuckle (rare)", None)]),
    "Excavation Site": (["Excavation Site: Wetlands", "Excavation Site"], [
        (260322, "Saltspine", None), (260325, "Shadetooth", None), (260326, "Relic Guardian", None)]),
    "Blackfathom Deeps": (["Blackfathom Deeps"], [
        (4887, "Ghamoo-ra", None), (4831, "Lady Sarevess", None), (6243, "Gelihast", None),
        (4832, "Twilight Lord Kelris", None), (4830, "Old Serra'kis", None), (4829, "Aku'mai", None)]),
    "City of Dalaran": (["City of Dalaran"], [
        (247126, "Atrexis the Grave Knight", None), (247032, "Lyn the Ignored (secret, Tome of Dalaran)", None),
        (245999, "Arcane Anomaly", None), (246016, "Arcanic Enigma", None), (246017, "Unstable Sentinel", None),
        (246008, "Mana Devourer", None), (246003, "Fel Ancient", None), (246020, "Shade of the Archmage", None)]),
    "Scarlet Monastery": (["Scarlet Monastery"], [
        (3983, "Interrogator Vishas", "Graveyard"), (4543, "Bloodmage Thalnos", "Graveyard"),
        (3974, "Houndmaster Loksey", "Library"), (6487, "Arcanist Doan", "Library"),
        (3975, "Herod", "Armory"),
        (4542, "High Inquisitor Fairbanks", "Cathedral"), (3976, "Scarlet Commander Mograine", "Cathedral"),
        (3977, "High Inquisitor Whitemane", "Cathedral")]),
    "Gnomeregan": (["Gnomeregan"], [
        (7361, "Grubbis", None), (7079, "Viscous Fallout", None), (6235, "Electrocutioner 6000", None),
        (6229, "Crowd Pummeler 9-60", None), (6228, "Dark Iron Ambassador (rare)", None),
        (7800, "Mekgineer Thermaplugg", None)]),
    "Razorfen Kraul": (["Razorfen Kraul"], [
        (6168, "Roogug", None), (4424, "Aggem Thorncurse", None), (4428, "Death Speaker Jargba", None),
        (4420, "Overlord Ramtusk", None), (4438, "Razorfen Spearhide (rare)", None),
        (4422, "Agathelos the Raging", None), (4425, "Blind Hunter (rare)", None),
        (4842, "Earthcaller Halmgar", None), (4421, "Charlga Razorflank", None)]),
    "The Drowned City": (["The Drowned City", "Drowned City"], [
        (258905, "Zul'Alai", None), (258924, "Var'Taka", None), (263886, "Primeval Elemental", None),
        (260042, "Captain Dreadrise", None), (269586, "Deathless Marrow", None), (260243, "Min'loth the Serpent", None)]),
    "Razorfen Downs": (["Razorfen Downs"], [
        (7355, "Tuten'kash", None), (7357, "Mordresh Fire Eye", None), (8567, "Glutton", None),
        (7354, "Ragglesnout (rare)", None), (7358, "Amnennar the Coldbringer", None)]),
    "Krol'dok Stronghold": (["Krol'dok Stronghold"], [
        (258966, "Slavecrusher Grox", None), (258972, "Twilight Commander Zarmok", None),
        (259281, "War Handler Ashka", None), (258964, "Nar'gurk", None), (264773, "Bossman Toof", None),
        (258968, "Overlord Mugg", None)]),
    "Uldaman": (["Uldaman"], [
        (6906, "The Lost Dwarves (Baelog, Eric, Olaf)", None), (6910, "Revelosh", None), (7228, "Ironaya", None),
        (7023, "Obsidian Sentinel", None), (7206, "Ancient Stone Keeper", None), (7291, "Galgann Firehammer", None),
        (4854, "Grimlok", None), (2748, "Archaedas", None)]),
    "Zul'Farrak": (["Zul'Farrak"], [
        (8127, "Antu'sul", None), (7272, "Theka the Martyr", None), (7271, "Witch Doctor Zum'rah", None),
        (7795, "Hydromancer Velratha", None), (7273, "Gahz'rilla", None),
        (7796, "Nekrum Gutchewer & Shadowpriest Sezz'ziz (pyramid)", None), (7267, "Chief Ukorz Sandscalp", None)]),
    "Maraudon": (["Maraudon"], [
        (13282, "Noxxion", "Orange"), (12258, "Razorlash", "Orange"),
        (12236, "Lord Vyletongue", "Purple"), (12237, "Meshlok the Harvester (rare)", "Purple"),
        (12225, "Celebras the Cursed", "Inner"), (12203, "Landslide", "Inner"), (13601, "Tinkerer Gizlock", "Inner"),
        (13596, "Rotgrip", "Inner"), (12201, "Princess Theradras", "Inner")]),
    "Alcaz Prison": (["Alcaz Prison"], [
        (255997, "Tidemistress Ca'zass", None), (255391, "Overseer Wrex", None), (256236, "The Questioner", None),
        (257016, "Katerina the Cleaner", None), (255707, "Zarla Ober", None)]),
    "Sunken Temple": (["The Temple of Atal'Hakkar", "Sunken Temple", "Temple of Atal'Hakkar"], [
        (8580, "Atal'alarion", None), (5713, "The six troll minibosses (balconies)", None),
        (5710, "Jammal'an the Prophet", None), (5711, "Ogom the Wretched", None),
        (5721, "Dreamscythe", None), (5720, "Weaver", None), (8443, "Avatar of Hakkar", None),
        (5719, "Morphaz", None), (5722, "Hazzas", None), (5709, "Shade of Eranikus", None)]),
    "Blackrock Depths": (["Blackrock Depths"], [
        (9018, "High Interrogator Gerstahn", None), (9025, "Lord Roccor", None), (9319, "Houndmaster Grebmar", None),
        (9027, "Ring of Law (arena)", None), (9024, "Pyromancer Loregrain", None), (9056, "Fineous Darkvire", None),
        (9016, "Bael'Gar", None), (9017, "Lord Incendius", None), (9476, "Watchman Doomgrip", None),
        (9041, "Warder Stilgiss", None), (9042, "Verek", None), (9033, "General Angerforge", None),
        (8983, "Golem Lord Argelmach", None), (9537, "Hurley Blackbreath", None), (9543, "Ribbly Screwspigot", None),
        (9502, "Phalanx", None), (9499, "Plugger Spazzring", None), (9156, "Ambassador Flamelash", None),
        (8923, "Panzor the Invincible (rare)", None), (9034, "The Seven", None), (9938, "Magmus", None),
        (9019, "Emperor Dagran Thaurissan", None)]),
    "Blackmaw Hold": (["Blackmaw Hold"], [
        (247195, "Withermaw", None), (247206, "Impaan the Imprisoner", None), (247198, "Bonesnout the Unbroken", None),
        (247231, "Unbound Spirit", None), (247996, "Clawbert", None), (247209, "Elder Shaman Bloodmane", None),
        (247234, "Varrox Bleakhoof", None), (269104, "Moontouched Wanderer", None), (247412, "Mopes", None),
        (269111, "Gortek the Apprentice", None)]),
    "Lower Blackrock Spire": (["Blackrock Spire", "Lower Blackrock Spire"], [
        (9196, "Highlord Omokk", "Lower"), (9236, "Shadow Hunter Vosh'gajin", "Lower"),
        (9237, "War Master Voone", "Lower"), (10596, "Mother Smolderweb", "Lower"),
        (10584, "Urok Doomhowl", "Lower"), (9736, "Quartermaster Zigris", "Lower"), (10220, "Halycon", "Lower"),
        (10268, "Gizrul the Slavener", "Lower"), (9568, "Overlord Wyrmthalak", "Lower")]),
    "Shaper's Terrace": (["The Shaper's Terrace", "Shaper's Terrace"], [
        (261974, "Cinder", None), (272561, "Vitrix", None), (262297, "Snowtalon", None), (262081, "Bolt", None),
        (253201, "Titanosaur", None), (261813, "Venomridge", None), (261812, "Thunderhoof", None),
        (253218, "Izha'Rel", None), (261811, "Tor'Rel", None), (262127, "Direhorn Matriarch", None),
        (261809, "Nanaya", None)]),
    "Upper Blackrock Spire": (["Blackrock Spire", "Upper Blackrock Spire"], [
        (9816, "Pyroguard Emberseer", "Upper"), (10264, "Solakar Flamewreath", "Upper"),
        (10899, "Goraluk Anvilcrack", "Upper"), (10429, "Warchief Rend Blackhand (with Gyth)", "Upper"),
        (10430, "The Beast", "Upper"), (10363, "General Drakkisath", "Upper")]),
    "Dire Maul": (["Dire Maul"], [
        (14354, "Pusillin", "East"), (11490, "Zevrim Thornhoof", "East"), (13280, "Hydrospawn", "East"),
        (14327, "Lethtendris", "East"), (11492, "Alzzin the Wildshaper", "East"),
        (11489, "Tendris Warpwood", "West"), (11488, "Illyanna Ravenoak", "West"),
        (11487, "Magister Kalendris", "West"), (11496, "Immol'thar", "West"), (11486, "Prince Tortheldrin", "West"),
        (14326, "Guard Mol'dar", "North"), (14322, "Stomper Kreeg", "North"), (14323, "Guard Slip'kik", "North"),
        (14325, "Captain Kromcrush", "North"), (11501, "King Gordok", "North")]),
    "Scholomance": (["Scholomance"], [
        (10506, "Kirtonos the Herald", None), (10503, "Jandice Barov", None), (11622, "Rattlegore", None),
        (10433, "Marduk Blackpool", None), (10432, "Vectus", None), (10508, "Ras Frostwhisper", None),
        (10505, "Instructor Malicia", None), (11261, "Doctor Theolen Krastinov", None),
        (10901, "Lorekeeper Polkelt", None), (10507, "The Ravenian", None), (10504, "Lord Alexei Barov", None),
        (10502, "Lady Illucia Barov", None), (1853, "Darkmaster Gandling", None)]),
    "Stratholme": (["Stratholme"], [
        (10558, "Hearthsinger Forresten", "Live"), (10516, "The Unforgiven", "Live"), (10808, "Timmy the Cruel", "Live"),
        (11032, "Malor the Zealous", "Live"), (10997, "Cannon Master Willey", "Live"),
        (10811, "Archivist Galford", "Live"), (10813, "Balnazzar", "Live"),
        (10435, "Magistrate Barthilas", "Undead"), (10436, "Baroness Anastari", "Undead"),
        (10437, "Nerub'enkan", "Undead"), (10438, "Maleki the Pallid", "Undead"),
        (10439, "Ramstein the Gorger", "Undead"), (10440, "Baron Rivendare", "Undead")]),
}
# overview name -> BOSSES key (same unless different)
OVERVIEW_KEY = {}


def lua_str(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'


def lvl_range(text):
    import re
    nums = [int(n) for n in re.findall(r"\d+", text)]
    return (min(nums), max(nums)) if nums else (0, 0)


# Wowhead quest maps (tools/dungeons/quest_points.json, from fetch_quest_points in the
# browser): { questID: { "start": [area, x, y, name], "end": [...] } }. Zone area IDs
# become uiMapIDs here; points inside dungeons have no area in this table and are left out.
AREA_TO_UIMAP = {
    1: 1426, 1537: 1455, 1497: 1458, 36: 1416, 267: 1424, 46: 1428, 15: 1445, 618: 1452, 4: 1419,
    361: 1448, 1377: 1451, 400: 1441, 51: 1427, 33: 1434, 8: 1435, 16: 1447, 490: 1449, 357: 1444,
    440: 1446, 1637: 1454, 1638: 1456, 1657: 1457, 406: 1442, 11: 1437, 38: 1432, 10: 1431, 12: 1429,
    44: 1433, 40: 1436, 141: 1438, 148: 1439, 331: 1440, 215: 1412, 14: 1411, 17: 1413, 405: 1443,
    493: 1450, 47: 1425, 45: 1417, 85: 1420, 130: 1421, 28: 1422, 139: 1423, 3: 1418, 41: 1430,
    1519: 1453, 16591: 2548,
}
def load_quest_points():
    f = HERE / "quest_points.json"
    if not f.exists(): return {}
    out, skipped = {}, set()
    for qid, pts in json.loads(f.read_text(encoding="utf-8")).items():
        o = {}
        for key, pt in pts.items():
            area, x, y, name = pt
            m = AREA_TO_UIMAP.get(int(area))
            if m and (x or y): o[key] = (m, x, y, name)
            elif not (x or y): pass
            else: skipped.add(area)
        if o: out[qid] = o
    if skipped: print("quest points: no uiMap for areas", sorted(skipped))
    return out


# Wowhead's guides list some quests under the wrong dungeon (found while
# writing the how-to notes): questID -> the one dungeon it belongs to
MISFILED = {
    92422: "Ruins of Lordaeron", 92401: "Ruins of Lordaeron",   # also on Alcaz, Krol'dok, Blackmaw, Shaper's, Drowned City
    1200: "Blackfathom Deeps", 6561: "Blackfathom Deeps", 971: "Blackfathom Deeps",   # also on City of Dalaran
    6565: "Blackfathom Deeps", 6922: "Blackfathom Deeps",
}
# how-to notes left out: the quest id was matched to its name only by a guess
HOW_SKIP = {"86746", "92070"}


def main():
    global QUEST_POINTS
    QUEST_POINTS = load_quest_points()
    ov = json.loads((HERE / "overview.json").read_text(encoding="utf-8"))
    guides = json.loads((HERE / "wowhead_guides.json").read_text(encoding="utf-8"))["GD"]
    sides = json.loads((HERE / "quest_sides.json").read_text(encoding="utf-8"))["side"]
    att = json.loads((HERE / "attunements.json").read_text(encoding="utf-8"))["chains"]
    a2m = {int(k): v for k, v in ov["areaToUiMap"].items()}

    L = ["-- GENERATED by tools/dungeons/build_data.py - do not edit by hand.",
         "-- Dungeons, bosses, quests and attunement chains for WoW: Forever, from Wowhead's",
         "-- Forever dungeon guides and quest pages (Dec 2026).",
         "local ADDON, ns = ...", "", "ns.Dungeons = {"]
    for d in ov["dungeons"]:
        name = d["name"]
        names, bosses = BOSSES[name]
        lo, hi = lvl_range(d["levels"])
        route = ROUTES.get(name, [])
        # entrance: the route's last step with coordinates that's for everyone
        # (else the overview's), so Forever's new dungeons get one too
        ent_pt = None
        for side, _, pt in route:
            if pt and side == 3: ent_pt = pt
        ent = d.get("entrance")
        if ent_pt: entrance = f"{{ {ent_pt[0]}, {ent_pt[1]}, {ent_pt[2]} }}"
        elif ent and ent[0] in a2m: entrance = f"{{ {a2m[ent[0]]}, {ent[1]}, {ent[2]} }}"
        else: entrance = "nil"
        qs = [q for q in guides.get(name, {}).get("quests", []) if MISFILED.get(q, name) == name]
        qtxt = ", ".join(f"[{q}] = {sides.get(str(q), 3)}" for q in qs)
        L.append(f"    {{ name = {lua_str(name)}, guide = {d['guide']}, min = {lo}, max = {hi}, levels = {lua_str(d['levels'])},"
                 f" new = {'true' if d.get('new') else 'false'}, entrance = {entrance},")
        L.append("      names = { " + ", ".join(lua_str(n) for n in names) + " },")
        L.append("      bosses = {")
        for npc, bname, wing in bosses:
            L.append(f"        {{ {npc}, {lua_str(bname)}" + (f", {lua_str(wing)}" if wing else "") + " },")
        L.append("      },")
        L.append(f"      quests = {{ {qtxt} }},  -- questID = side (1 Alliance, 2 Horde, 3 both)")
        L.append("      route = {")
        for side, text, pt in route:
            where = f", where = {{ {pt[0]}, {pt[1]}, {pt[2]} }}" if pt else ""
            L.append(f"        {{ side = {side}, text = {lua_str(text)}{where} }},")
        L.append("      },")
        L.append("    },")
    L.append("}")
    L.append("")
    L.append("-- Attunement / key chains. side: 1 Alliance, 2 Horde, 3 both. where = { uiMapID, x, y }")
    L.append("ns.Chains = {")
    order = ["onyxia_alliance", "onyxia_horde", "ubrs_seal", "scholomance_key_alliance", "scholomance_key_horde",
             "dalaran_key_alliance", "dalaran_key_horde", "kroldok_compound_key", "molten_core", "sleeping_bag"]
    side_of = {"onyxia_alliance": 1, "onyxia_horde": 2, "scholomance_key_alliance": 1, "scholomance_key_horde": 2,
               "dalaran_key_alliance": 1, "dalaran_key_horde": 2}
    for key in order:
        c = att[key]
        cs = side_of.get(key, 3)
        L.append(f"    {{ key = {lua_str(key)}, name = {lua_str(c['name'])}, side = {cs},"
                 + (f" req = {c['req']}, suggestFrom = {c['suggestFrom']}, suggestion = true," if c.get("type") == "suggestion" else "")
                 + (f" note = {lua_str(c['note'])}," if c.get("note") else "")
                 + (f" short = {lua_str(c['short'])}," if c.get("short") else ""))
        L.append("      steps = {")
        for s in c["steps"]:
            side = {"alliance": 1, "horde": 2}.get(s.get("side"), 3)
            parts = [f"id = {s['id']}" if s.get("id") else "id = nil", f"n = {lua_str(s.get('n') or '?')}", f"side = {side}"]
            if s.get("req"): parts.append(f"req = {s['req']}")
            if s.get("do"): parts.append(f"todo = {lua_str(s['do'])}")
            if s.get("from"): parts.append(f"from = {lua_str(s['from'])}")
            if s.get("to"): parts.append(f"to = {lua_str(s['to'])}")
            # where the quest giver / hand-in NPC stands (Wowhead quest map), outside dungeons only
            qp = QUEST_POINTS.get(str(s.get("id")), {}) if s.get("id") else {}
            for key, lua_key in (("start", "giver"), ("end", "turnin")):
                pt = qp.get(key)
                if pt: parts.append(f"{lua_key} = {{ {pt[0]}, {pt[1]}, {pt[2]} }}, {lua_key}Name = {lua_str(pt[3])}")
            # an object or board that starts the quest (no NPC on Wowhead's map)
            pk = s.get("pickup")
            if pk and not qp.get("start"):
                parts.append(f"giverName = {lua_str(pk['name'])}")
                if pk.get("at"): parts.append("giver = { " + ", ".join(str(v) for v in pk["at"]) + " }")
                if pk.get("atSide"):
                    parts.append("giverSide = { " + ", ".join(
                        f"[{ {'alliance': 1, 'horde': 2}[k] }] = {{ " + ", ".join(str(v) for v in pt) + " }"
                        for k, pt in sorted(pk["atSide"].items())) + " }")
            if s.get("dungeon"): parts.append(f"dungeon = {lua_str(s['dungeon'])}")
            if isinstance(s.get("where"), list): parts.append("where = { " + ", ".join(str(v) for v in s["where"]) + " }")
            elif s.get("where"): parts.append(f"place = {lua_str(s['where'])}")
            if s.get("alt"): parts.append("alt = { " + ", ".join(str(v) for v in s["alt"]) + " }")
            if s.get("optional"): parts.append("optional = true")
            if s.get("verified") is False: parts.append("unchecked = true")
            L.append("        { " + ", ".join(parts) + " },")
        L.append("      },")
        L.append("    },")
    L.append("}")
    # How to do each dungeon quest (tools/dungeons/howto/out_*.json, written in
    # our own words from Wowhead's Forever guides and quest pages)
    how = {}
    for f in sorted((HERE / "howto").glob("out_*.json")):
        for qid, e in json.loads(f.read_text(encoding="utf-8")).items():
            if qid not in HOW_SKIP and e.get("how") and (qid not in how or (e.get("sure") and not how[qid].get("sure"))):
                how[qid] = e
    L.append("")
    L.append("-- How to do a dungeon quest (short notes). unsure = not confirmed on Wowhead's Forever pages")
    L.append("ns.QuestHow = {")
    for qid in sorted(how, key=int):
        e = how[qid]
        L.append(f"    [{int(qid)}] = {{ {lua_str(' '.join(e['how'].split()))}" + ("" if e.get("sure") else ", unsure = true") + " },")
    L.append("}")
    OUT.parent.mkdir(exist_ok=True)
    OUT.write_text("\n".join(L) + "\n", encoding="utf-8")
    print(f"Wrote {OUT}: {len(how)} quest notes, {len(ov['dungeons'])} dungeons, {sum(len(b[1]) for b in BOSSES.values())} bosses, {len(order)} chains")


if __name__ == "__main__":
    main()
