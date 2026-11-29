"""
build_farm_db.py - build sync_data/farm_db.json, a compact database of farmable mobs
for the WoW: Forever gold addon.

Where the data comes from
-------------------------
1. QuestieDB (local addon, read-only).  It is the authority for WHICH NPCs exist in
   Forever, their names, levels, rank, spawn coordinates, and "which NPC drops which
   quest item".  QuestieDB "baked mode" stores everything inside the metadata lines of
   QuestieDB_Forever.toc:

       ## X-Npc-IDS: ~53~            -> header: value is split into 53 parts
       ## X-Npc-IDS-1: eJwd...       -> part 1 (base64 of zlib-compressed CBOR list of ids)
       ## X-Npc-3-S: pgFL...         -> "scalar row" of NPC 3: base64 of a CBOR map
                                        {fieldIndex: value, "p": bitmask of present tables}
       ## X-Npc-3-7: oQqJ...         -> table field 7 (spawns) of NPC 3: base64 CBOR

   Field numbers are defined in QuestieDB/src/meta/npcMeta.lua and itemMeta.lua.
   Quest-item drop rates come from support/Forever/DropTables/*.lua (plain Lua tables
   that we read with regular expressions), zone -> UiMap ids from
   support/Forever/Zones/areaIdToUiMapId.lua.

2. VMaNGOS world database (github.com/vmangos/core, release "db_latest").  We read the
   MySQL dump straight out of the zip (nothing is extracted or executed) and parse only
   the INSERT rows of: creature_template, creature_loot_template,
   reference_loot_template and item_template (for item names).

Merge rule
----------
* Only NPCs known to QuestieDB are written (names/levels/spawns from QuestieDB).
* Normal loot chances + coin come from VMaNGOS when the NPC id (and name) matches.
* Questie's quest-item rates replace VMaNGOS chances for the same (item, npc) pair.
* Items in Questie's npcDrops without any known chance are kept with chance null.

Run:  python build_farm_db.py      (safe to re-run; downloads are cached)
"""

import base64
import io
import json

import re
import sys
import time
import zipfile
import zlib
from datetime import datetime, timezone
from pathlib import Path

import cbor2      # pip install cbor2   (QuestieDB rows are CBOR encoded)
import requests   # pip install requests

# =====================================================================================
# SETTINGS
# =====================================================================================
SCRIPT_DIR = Path(__file__).resolve().parent

QUESTIE_DIR = Path(r"C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\QuestieDB")
QUESTIE_TOC = QUESTIE_DIR / "QuestieDB_Forever.toc"
QUESTIE_ZONES_DIR = QUESTIE_DIR / "support" / "Forever" / "Zones"
QUESTIE_DROPS_DIR = QUESTIE_DIR / "support" / "Forever" / "DropTables"
QUESTIE_ZONE_ENUM = QUESTIE_DIR / "src" / "corrections" / "enum" / "zones.lua"

OUTPUT_FILE = SCRIPT_DIR / "sync_data" / "farm_db.json"
VMANGOS_DIR = SCRIPT_DIR / "sync_data" / "vmangos_raw"   # downloads go here (cache)

# GitHub release that holds the VMaNGOS database dumps.  We pick the smallest asset
# named "db-<commit>.zip" (the MySQL dump; the "db-sqlite-..." one is bigger).
VMANGOS_RELEASE_API = "https://api.github.com/repos/vmangos/core/releases/tags/db_latest"
VMANGOS_REFRESH = False        # True = ignore the cached zip and download the newest one

VMANGOS_PATCH = 10             # content patch to emulate (10 = 1.12, final classic)

MIN_DROP_CHANCE = 0.1          # percent; smaller chances are left out
MAX_DROPS_PER_NPC = 40         # keep only the N most likely drops per NPC
MAX_SPAWN_POINTS = 5           # representative map points per NPC
REQUIRE_NAME_MATCH = True      # only use VMaNGOS loot if VMaNGOS name == QuestieDB name

# Battleground area ids (treated like instances: no open-world farming)
BATTLEGROUND_AREAS = {2597, 3277, 3358}

USER_AGENT = "farm-db-builder/1.0"

# =====================================================================================
# Small helpers
# =====================================================================================


def log(msg):
    print(f"[{time.strftime('%H:%M:%S')}] {msg}", flush=True)


def to_text(value):
    """CBOR strings from QuestieDB arrive as bytes; turn them into str."""
    if isinstance(value, bytes):
        return value.decode("utf-8", errors="replace")
    return value


def round_chance(p):
    """Percent value with sensible precision (2 significant digits below 1%)."""
    return round(p, 2) if p >= 1 else round(p, 3)


# =====================================================================================
# Part 1: QuestieDB (TOC metadata store)
# =====================================================================================


class QuestieStore:
    """Reads the '## X-...: value' lines of the QuestieDB TOC and decodes entities."""

    def __init__(self, toc_path):
        self.meta = {}
        line_re = re.compile(r"^## (X-[^:]+):\s?(.*)$")
        with open(toc_path, encoding="utf-8") as f:
            for line in f:
                m = line_re.match(line.rstrip("\r\n"))
                if m:
                    self.meta[m.group(1)] = m.group(2)

    def get(self, key):
        """Return a stored value, joining chunked values ('~N~' + key-1..key-N)."""
        value = self.meta.get(key)
        if value is None:
            return None
        m = re.fullmatch(r"~(\d+)~", value)
        if m:
            parts = int(m.group(1))
            value = "".join(self.meta[f"{key}-{i}"] for i in range(1, parts + 1))
        return value

    def ids(self, entity):
        """List of all ids of an entity type ('Npc', 'Item', ...): base64 -> zlib -> CBOR."""
        raw = base64.b64decode(self.get(f"X-{entity}-IDS"))
        return cbor2.loads(zlib.decompress(raw))

    def row(self, entity, entity_id):
        """Scalar fields of one entity: {fieldIndex: value} (base64 -> CBOR)."""
        stored = self.get(f"X-{entity}-{entity_id}-S")
        if stored is None:
            return {}
        decoded = cbor2.loads(base64.b64decode(stored))
        if isinstance(decoded, list):                 # dense Lua table -> CBOR array (1-based)
            decoded = dict(enumerate(decoded, start=1))
        return {k: to_text(v) for k, v in decoded.items() if isinstance(k, int)}

    def table(self, entity, entity_id, field):
        """One table field (spawns, npcDrops, ...) of one entity, or None."""
        stored = self.get(f"X-{entity}-{entity_id}-{field}")
        if stored is None:
            return None
        return cbor2.loads(base64.b64decode(stored))


# Field numbers (from QuestieDB/src/meta/npcMeta.lua and itemMeta.lua)
NPC_NAME, NPC_MINLEVEL, NPC_MAXLEVEL, NPC_RANK, NPC_SPAWNS, NPC_ZONEID, NPC_FRIENDLY = 1, 4, 5, 6, 7, 9, 13
ITEM_NAME, ITEM_NPCDROPS = 1, 2


def load_questie_npcs(store):
    npcs = {}
    for npc_id in store.ids("Npc"):
        row = store.row("Npc", npc_id)
        npcs[npc_id] = {
            "name": row.get(NPC_NAME) or f"NPC {npc_id}",
            "minLevel": row.get(NPC_MINLEVEL),
            "maxLevel": row.get(NPC_MAXLEVEL),
            "rank": row.get(NPC_RANK, 0),
            "zoneID": row.get(NPC_ZONEID),
            "friendly": row.get(NPC_FRIENDLY),         # 'A', 'H', 'AH' or None
            "spawns": as_zone_map(store.table("Npc", npc_id, NPC_SPAWNS)),
        }
    return npcs


def as_zone_map(spawns):
    """Spawns are {zoneId: [[x, y], ...]}.  A Lua table whose only key is 1 (Dun Morogh)
    is encoded as a CBOR array instead of a map, so turn that back into {1: ...}."""
    if not spawns:
        return {}
    if isinstance(spawns, list):
        return dict(enumerate(spawns, start=1))
    return spawns


def load_questie_items(store):
    """Returns ({itemId: name}, {npcId: set(itemIds)} from npcDrops)."""
    names, drops_by_npc = {}, {}
    for item_id in store.ids("Item"):
        names[item_id] = store.row("Item", item_id).get(ITEM_NAME)
        for npc_id in store.table("Item", item_id, ITEM_NPCDROPS) or []:
            drops_by_npc.setdefault(npc_id, set()).add(item_id)
    return names, drops_by_npc


def lua_block(text, start_marker, end_marker):
    """Text between two markers (used to cut one table out of a Lua support file)."""
    start = text.index(start_marker)
    end = text.index(end_marker, start + len(start_marker))
    return text[start:end]


def parse_item_npc_table(lua_text):
    """'[itemId] = { [npcId] = value, ... }' -> {itemId: {npcId: value-string}}."""
    result = {}
    for item_id, body in re.findall(r"\[(\d+)\]\s*=\s*\{(.*?)\}", lua_text, re.S):
        body = re.sub(r"--[^\n]*", "", body)      # strip Lua comments
        result[int(item_id)] = {int(n): v for n, v in re.findall(r"\[(\d+)\]\s*=\s*([\w.]+)", body)}
    return result


def load_questie_drop_rates():
    """Quest-item drop rates: {(itemId, npcId): percent}.

    classicItemDrops.lua has two tables: cmangosData and wowheadData.
    itemDropCorrections.lua (Era section) overrides pairs with a number or with
    DropKeys.WOWHEAD ("use the wowhead value").  Priority: correction > cmangos > wowhead.
    """
    drops_text = (QUESTIE_DROPS_DIR / "classicItemDrops.lua").read_text(encoding="utf-8")
    wowhead = parse_item_npc_table(lua_block(drops_text, "wowheadData = [[", "]]"))
    cmangos = parse_item_npc_table(lua_block(drops_text, "cmangosData = [[", "]]"))
    corr_text = (QUESTIE_DROPS_DIR / "itemDropCorrections.lua").read_text(encoding="utf-8")
    corrections = parse_item_npc_table(lua_block(corr_text, "QuestieItemDropCorrections.Era = {",
                                                 "QuestieItemDropCorrections.Tbc"))

    rates = {}
    for table in (wowhead, cmangos):                       # later table wins
        for item_id, per_npc in table.items():
            for npc_id, value in per_npc.items():
                rates[(item_id, npc_id)] = float(value)
    for item_id, per_npc in corrections.items():
        for npc_id, value in per_npc.items():
            if value == "DropKeys.WOWHEAD":
                if npc_id in wowhead.get(item_id, {}):
                    rates[(item_id, npc_id)] = float(wowhead[item_id][npc_id])
            else:
                rates[(item_id, npc_id)] = float(value)
    return rates


def load_zone_info():
    """Returns (zoneNames {areaId: name}, uiMaps {areaId: uiMapId}, instanceAreas set)."""
    names, ui_maps = {}, {}

    # 1) Symbolic names from the zone enum, e.g. EASTERN_PLAGUELANDS = 139 (fallback)
    enum_text = QUESTIE_ZONE_ENUM.read_text(encoding="utf-8")
    for symbol, area in re.findall(r"^\s*([A-Z0-9_]+)\s*=\s*(\d+),", enum_text, re.M):
        names[int(area)] = symbol.replace("_", " ").title()

    # 2) AreaId -> UiMapId tables; their comments hold proper names ("Un'Goro Crater",
    #    "Ashwood's Fall -> Riverglades").  The override table wins over the main one.
    map_text = (QUESTIE_ZONES_DIR / "areaIdToUiMapId.lua").read_text(encoding="utf-8")
    main = lua_block(map_text, "ZoneDB.private.areaIdToUiMapId = [[", "]]")
    override = lua_block(map_text, "ZoneDB.private.areaIdToUiMapIdOverride = [[", "]]")
    for block in (main, override):
        for area, ui_map, comment in re.findall(r"\[(\d+)\]\s*=\s*(\d+),\s*--\s*([^\n]*)", block):
            ui_maps[int(area)] = int(ui_map)
            label = comment.split("->")[0].strip()
            if block is main and label:
                names[int(area)] = label

    # 3) Dungeons/raids: [areaId] = {"Name", {alternativeAreaIds} or nil, parentZone, ...}
    instances = set(BATTLEGROUND_AREAS)
    dungeon_text = (QUESTIE_ZONES_DIR / "dungeons.lua").read_text(encoding="utf-8")
    for area, name, alternatives in re.findall(r"\[(\d+)\]\s*=\s*\{\"([^\"]+)\",(nil|\{[^}]*\})", dungeon_text):
        instances.add(int(area))
        names[int(area)] = name
        for alt in re.findall(r"\d+", alternatives):
            instances.add(int(alt))
            names.setdefault(int(alt), name)
    return names, ui_maps, instances


# =====================================================================================
# Part 2: VMaNGOS database dump
# =====================================================================================


def get_vmangos_zip():
    """Return path to the cached VMaNGOS db zip, downloading it once if needed."""
    VMANGOS_DIR.mkdir(parents=True, exist_ok=True)
    cached = sorted(VMANGOS_DIR.glob("db-*.zip"), key=lambda p: p.stat().st_mtime)
    cached = [p for p in cached if "sqlite" not in p.name]
    if cached and not VMANGOS_REFRESH:
        log(f"Using cached VMaNGOS dump {cached[-1].name}")
        return cached[-1]

    headers = {"User-Agent": USER_AGENT, "Accept": "application/vnd.github+json"}
    release = requests.get(VMANGOS_RELEASE_API, headers=headers, timeout=30).json()
    assets = [a for a in release["assets"]
              if a["name"].startswith("db-") and a["name"].endswith(".zip") and "sqlite" not in a["name"]]
    asset = min(assets, key=lambda a: a["size"])
    target = VMANGOS_DIR / asset["name"]
    if target.exists() and target.stat().st_size == asset["size"]:
        return target
    log(f"Downloading {asset['browser_download_url']} ({asset['size'] / 1e6:.1f} MB)")
    tmp = target.with_suffix(".part")
    with requests.get(asset["browser_download_url"], headers=headers, stream=True, timeout=60) as r:
        r.raise_for_status()
        with open(tmp, "wb") as f:
            for chunk in r.iter_content(1 << 20):
                f.write(chunk)
    tmp.replace(target)
    return target


# One SQL value: quoted string | NULL | number.  Also matches the "(" and ")" of a row.
SQL_TOKEN = re.compile(r"'((?:[^'\\]|\\.)*)'|(NULL)|(-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?)|(\()|(\))")
SQL_UNESCAPE = {"n": "\n", "r": "\r", "t": "\t", "0": "\0"}


def parse_sql_rows(values_text):
    """Yield each row tuple from the text after 'INSERT INTO `x` VALUES '."""
    row = None
    for m in SQL_TOKEN.finditer(values_text):
        text, null, number, opening, closing = m.groups()
        if opening:
            row = []
        elif closing:
            if row is not None:
                yield row
            row = None
        elif row is not None:
            if text is not None:
                row.append(re.sub(r"\\(.)", lambda e: SQL_UNESCAPE.get(e.group(1), e.group(1)), text))
            elif null:
                row.append(None)
            else:
                row.append(float(number) if ("." in number or "e" in number.lower()) else int(number))


def read_vmangos_tables(zip_path, wanted):
    """Stream mangos.sql out of the zip; return {table: [row dicts]} for wanted tables."""
    tables = {name: [] for name in wanted}
    columns = {}
    current_create = None
    with zipfile.ZipFile(zip_path) as z:
        sql_name = next(n for n in z.namelist() if n.endswith("mangos.sql"))
        with z.open(sql_name) as raw:
            for line in io.TextIOWrapper(raw, encoding="utf-8", errors="replace"):
                # Column names come from the CREATE TABLE statement.
                m = re.match(r"CREATE TABLE `(\w+)`", line)
                if m:
                    current_create = m.group(1) if m.group(1) in tables else None
                    if current_create:
                        columns[current_create] = []
                    continue
                if current_create:
                    col = re.match(r"\s+`(\w+)`", line)
                    if col:
                        columns[current_create].append(col.group(1))
                    elif line.startswith(")"):
                        current_create = None
                    continue
                m = re.match(r"INSERT INTO `(\w+)` VALUES ", line)
                if m and m.group(1) in tables:
                    cols = columns[m.group(1)]
                    for row in parse_sql_rows(line[m.end():]):
                        tables[m.group(1)].append(dict(zip(cols, row)))
    return tables


def latest_patch_rows(rows, key):
    """creature_template/item_template keep one row per patch; take the newest <= PATCH."""
    best = {}
    for r in rows:
        if r.get("patch", 0) <= VMANGOS_PATCH:
            if r[key] not in best or r["patch"] > best[r[key]]["patch"]:
                best[r[key]] = r
    return best


def group_loot_rows(rows):
    """{entry: [rows valid for our patch]}"""
    by_entry = {}
    for r in rows:
        if r["patch_min"] <= VMANGOS_PATCH <= r["patch_max"]:
            by_entry.setdefault(r["entry"], []).append(r)
    return by_entry


def combine(prob_a, prob_b):
    """P(at least one of two independent chances)."""
    return 1 - (1 - prob_a) * (1 - prob_b)


def loot_probabilities(rows, references, depth=0):
    """Turn loot rows into {itemId: probability 0..1 of dropping at least one}.

    Rules (MaNGOS loot system):
      * mincountOrRef < 0  -> reference to reference_loot_template entry -mincountOrRef,
                              rolled with ChanceOrQuestChance, `maxcount` times.
      * ChanceOrQuestChance < 0 -> quest drop; chance is the absolute value.
      * groupid > 0 -> at most one item of the group drops.  Entries with an explicit
        chance keep it; entries with chance 0 share the rest (100 - sum) equally.
      * groupid 0   -> every entry rolls on its own.
    """
    result = {}

    def add(item, p):
        if p > 0:
            result[item] = combine(result.get(item, 0.0), min(p, 1.0))

    groups = {}
    for r in rows:
        if r["mincountOrRef"] < 0:                              # reference
            if depth > 5:
                continue
            ref_items = loot_probabilities(references.get(-r["mincountOrRef"], []), references, depth + 1)
            p_ref = abs(r["ChanceOrQuestChance"]) / 100
            rolls = max(1, r["maxcount"])
            for item, p in ref_items.items():
                add(item, 1 - (1 - p_ref * p) ** rolls)
        elif r["groupid"] == 0:
            add(r["item"], abs(r["ChanceOrQuestChance"]) / 100)
        else:
            groups.setdefault(r["groupid"], []).append(r)

    for group_rows in groups.values():
        explicit = [r for r in group_rows if r["ChanceOrQuestChance"] != 0]
        equal = [r for r in group_rows if r["ChanceOrQuestChance"] == 0]
        explicit_total = sum(abs(r["ChanceOrQuestChance"]) for r in explicit)
        for r in explicit:
            add(r["item"], abs(r["ChanceOrQuestChance"]) / 100)
        if equal:
            share = max(0.0, 100 - explicit_total) / len(equal) / 100
            for r in equal:
                add(r["item"], share)
    return result


def load_vmangos(zip_path):
    log("Parsing VMaNGOS dump (creature_template, loot tables, item_template)...")
    t = read_vmangos_tables(zip_path, ["creature_template", "creature_loot_template",
                                       "reference_loot_template", "item_template"])
    creatures = latest_patch_rows(t["creature_template"], "entry")
    items = latest_patch_rows(t["item_template"], "entry")
    loot = group_loot_rows(t["creature_loot_template"])
    references = group_loot_rows(t["reference_loot_template"])
    log(f"  {len(creatures)} creatures, {len(loot)} loot tables, {len(references)} reference tables, "
        f"{len(items)} items")
    return creatures, loot, references, {i: r["name"] for i, r in items.items()}


# =====================================================================================
# Part 3: spawn point reduction
# =====================================================================================


def representative_points(points, k):
    """Pick up to k real spawn points that represent the spread (tiny k-means).

    Start with farthest-point seeds, run a few k-means steps, then snap each cluster
    centre to the nearest real spawn so the point is always somewhere the mob stands.
    """
    points = [(float(p[0]), float(p[1])) for p in points]
    points = sorted(set(points))
    if len(points) <= k:
        return [[round(x, 1), round(y, 1)] for x, y in points]

    def dist2(a, b):
        return (a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2

    cx = sum(p[0] for p in points) / len(points)
    cy = sum(p[1] for p in points) / len(points)
    centres = [min(points, key=lambda p: dist2(p, (cx, cy)))]
    while len(centres) < k:
        centres.append(max(points, key=lambda p: min(dist2(p, c) for c in centres)))

    for _ in range(8):
        clusters = [[] for _ in centres]
        for p in points:
            clusters[min(range(len(centres)), key=lambda i: dist2(p, centres[i]))].append(p)
        centres = [(sum(p[0] for p in c) / len(c), sum(p[1] for p in c) / len(c)) if c else centres[i]
                   for i, c in enumerate(clusters)]

    # Snap to real spawns, biggest cluster first.
    order = sorted(range(len(centres)), key=lambda i: -len(clusters[i]))
    chosen = []
    for i in order:
        if clusters[i]:
            p = min(clusters[i], key=lambda q: dist2(q, centres[i]))
            chosen.append([round(p[0], 1), round(p[1], 1)])
    return chosen


# =====================================================================================
# Part 4: merge and write
# =====================================================================================


def pick_zone(npc):
    """Zone with the most spawn points (ties -> QuestieDB's own zoneID)."""
    spawns = npc["spawns"]
    if not spawns:
        return npc["zoneID"], []
    zone = max(spawns, key=lambda z: (len(spawns[z]), z == npc["zoneID"]))
    return zone, spawns[zone]


def normalize_name(name):
    return re.sub(r"[^a-z0-9]", "", (name or "").lower())


def build():
    started = datetime.now(timezone.utc)

    log(f"Reading QuestieDB metadata store {QUESTIE_TOC.name} ...")
    store = QuestieStore(QUESTIE_TOC)
    questie_npcs = load_questie_npcs(store)
    item_names, questie_drops = load_questie_items(store)
    questie_rates = load_questie_drop_rates()
    zone_names, ui_maps, instance_areas = load_zone_info()
    log(f"  {len(questie_npcs)} NPCs, {len(item_names)} items, {len(questie_rates)} quest drop rates")

    zip_path = get_vmangos_zip()
    creatures, loot, references, vm_item_names = load_vmangos(zip_path)

    stats = {"questieNpcs": len(questie_npcs), "skippedFriendlyToBoth": 0, "skippedNoLoot": 0,
             "skippedNoLocation": 0, "vmangosNameMismatch": 0, "vmangosMissing": 0}
    out_npcs, used_items, mismatches = {}, set(), []

    for npc_id in sorted(questie_npcs):
        npc = questie_npcs[npc_id]
        if npc["friendly"] == "AH":                  # cannot be attacked by anyone
            stats["skippedFriendlyToBoth"] += 1
            continue

        # ---- drops: VMaNGOS loot, then Questie quest-item rates on top ----
        drops, gold = {}, None
        creature = creatures.get(npc_id)
        if creature is None:
            stats["vmangosMissing"] += 1
        elif REQUIRE_NAME_MATCH and normalize_name(creature["name"]) != normalize_name(npc["name"]):
            stats["vmangosNameMismatch"] += 1
            if len(mismatches) < 15:
                mismatches.append(f"{npc_id}: Questie '{npc['name']}' vs VMaNGOS '{creature['name']}'")
        else:
            gold = round((creature["gold_min"] + creature["gold_max"]) / 2)
            if creature["loot_id"]:
                for item, p in loot_probabilities(loot.get(creature["loot_id"], []), references).items():
                    drops[item] = p * 100

        for item in questie_drops.get(npc_id, ()):
            rate = questie_rates.get((item, npc_id))
            if rate is not None:
                drops[item] = rate
            elif item not in drops:
                drops[item] = None                    # Questie knows it drops, chance unknown

        drops = {i: c for i, c in drops.items() if c is None or c >= MIN_DROP_CHANCE}
        if not drops and not gold:
            stats["skippedNoLoot"] += 1
            continue
        top = sorted(drops.items(), key=lambda kv: -(kv[1] if kv[1] is not None else 0))[:MAX_DROPS_PER_NPC]

        # ---- location ----
        zone, zone_spawns = pick_zone(npc)
        coords = [p[:2] for p in zone_spawns if len(p) >= 2 and p[0] >= 0 and p[1] >= 0]
        is_instance = zone in instance_areas or (zone_spawns and not coords)
        if zone is None or (not coords and not is_instance):
            stats["skippedNoLocation"] += 1
            continue

        entry = {
            "name": npc["name"],
            "minLevel": npc["minLevel"],
            "maxLevel": npc["maxLevel"],
            "elite": npc["rank"] in (1, 2, 3),
            "zone": zone,
            "zoneName": zone_names.get(zone),
            "uiMapID": ui_maps.get(zone) or None,      # 0 in Questie = "no map"
            "spawns": representative_points(coords, MAX_SPAWN_POINTS),
            "gold": gold,
            "drops": {str(i): (round_chance(c) if c is not None else None) for i, c in top},
        }
        if npc["rank"] == 3:
            entry["boss"] = True
        if npc["rank"] in (2, 4):
            entry["rare"] = True
        if is_instance:
            entry["instance"] = True
        other_zones = sorted(z for z in npc["spawns"] if z != zone)
        if other_zones:
            entry["alsoIn"] = other_zones
        out_npcs[str(npc_id)] = entry
        used_items.update(i for i, _ in top)

    items_out = {str(i): item_names.get(i) or vm_item_names.get(i) for i in sorted(used_items)}
    unknown_items = sorted(i for i in used_items if not (item_names.get(i) or vm_item_names.get(i)))

    stats.update({
        "npcsWritten": len(out_npcs),
        "npcsWithDropRates": sum(1 for e in out_npcs.values() if any(v is not None for v in e["drops"].values())),
        "npcsWithSpawns": sum(1 for e in out_npcs.values() if e["spawns"]),
        "instanceNpcs": sum(1 for e in out_npcs.values() if e.get("instance")),
        "npcsWithGold": sum(1 for e in out_npcs.values() if e["gold"]),
        "npcsWithoutUiMap": sum(1 for e in out_npcs.values() if e["uiMapID"] is None),
        "itemsReferenced": len(used_items),
        "itemsWithoutName": len(unknown_items),
    })

    zip_name = Path(zip_path).name
    source = {
        "generated": started.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "generator": "build_farm_db.py",
        "questie": {
            "toc": QUESTIE_TOC.name,
            "version": None,
            "buildCommit": store.meta.get("X-BUILD-COMMIT"),
            "buildTime": store.meta.get("X-BUILD-TIME"),
            "flavor": store.meta.get("X-Flavor"),
            "license": "GPL-3.0",
        },
        "vmangos": {
            "file": zip_name,
            "url": f"https://github.com/vmangos/core/releases/download/db_latest/{zip_name}",
            "patch": VMANGOS_PATCH,
            "license": "GPL-2.0",
        },
        "notes": [
            "Keys of 'npcs' are NPC ids. zone = Questie AreaId; uiMapID = UiMap id for C_Map waypoints.",
            "spawns = up to %d representative QuestieDB spawn points, map percent (0-100) on uiMapID." % MAX_SPAWN_POINTS,
            "drops = {itemId: percent chance per kill}; null = Questie lists the drop but no rate is known.",
            "Drop chances below %.2f%% are omitted; at most %d drops per NPC." % (MIN_DROP_CHANCE, MAX_DROPS_PER_NPC),
            "gold = average coin per kill in copper ((gold_min+gold_max)/2 from VMaNGOS); null if unknown.",
            "Quest-item rates from QuestieDB (Era corrections > cmangos > wowhead) override VMaNGOS.",
        ],
        "stats": stats,
        "nameMismatchExamples": mismatches,
    }
    ver = re.search(r"^## Version:\s*(.+)$", QUESTIE_TOC.read_text(encoding="utf-8")[:4000], re.M)
    source["questie"]["version"] = ver.group(1).strip() if ver else None

    write_json(OUTPUT_FILE, {"source": source, "items": items_out, "npcs": out_npcs})
    log(f"Wrote {OUTPUT_FILE} ({OUTPUT_FILE.stat().st_size / 1e6:.2f} MB)")
    for k, v in stats.items():
        log(f"  {k}: {v}")


def write_json(path, data):
    """Compact JSON with one NPC / item per line (small, but still diff- and grep-able)."""
    def dump(obj):
        return json.dumps(obj, ensure_ascii=False, separators=(",", ":"))

    lines = ["{", f'"source":{json.dumps(data["source"], ensure_ascii=False, indent=1)},']
    for section in ("items", "npcs"):
        entries = list(data[section].items())
        lines.append(f'"{section}":{{')
        for n, (key, value) in enumerate(entries):
            lines.append(f"{dump(key)}:{dump(value)}" + ("," if n < len(entries) - 1 else ""))
        lines.append("}," if section == "items" else "}")
    lines.append("}")
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text("\n".join(lines) + "\n", encoding="utf-8")
    tmp.replace(path)
    json.loads(path.read_text(encoding="utf-8"))      # sanity check: output is valid JSON


if __name__ == "__main__":
    try:
        build()
    except KeyboardInterrupt:
        sys.exit(1)
