"""Build FLAG/QuestItems.lua: which quests use each quest item (QuestieDB, GPL).

FLAG Bags marks a quest item DONE (safe to destroy) when every quest that uses
it - as an objective, a provided item, a required item, or the quest it
starts - is finished on your character. This file is that item -> quests list.

Source: QuestieDB's baked WoW: Forever database (its .toc keeps every entity
as CBOR in "## X-Item-<id>-<field>" / "## X-Quest-<id>-<field>" lines).

    python tools/build_quest_items.py [path to QuestieDB_Forever.toc]
"""
import base64
import collections
import os
import re
import struct
import sys

DEFAULT_TOC = r"C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\QuestieDB\QuestieDB_Forever.toc"
OUT = os.path.join(os.path.dirname(__file__), "..", "FLAG", "QuestItems.lua")

# Quest items that stay useful after their quest (keys, summoning items):
# never marked DONE.
KEEP = {
    9241,    # Sacred Mallet (makes the Mallet of Zul'Farrak: summons Gahz'rilla)
    9240,    # Mallet of Zul'Farrak
    11078,   # Relic Coffer Key (opens the coffers in the Blackrock Depths vault)
    12219,   # Unadorned Seal of Ascension (Upper Blackrock Spire key)
    12344,   # Seal of Ascension
    17191,   # Scepter of Celebras (Maraudon shortcut)
    12382,   # Key to the City (Stratholme)
    7146,    # The Scarlet Key
    6893,    # Workshop Key (Gnomeregan)
    11000,   # Shadowforge Key (Blackrock Depths)
    11140,   # Prison Cell Key (Blackrock Depths)
    18249,   # Crescent Key (Dire Maul)
    13704,   # Skeleton Key (Scholomance)
    18746,   # Divination Scryer
}

# QuestieDB field numbers
Q_NAME, Q_RACES, Q_CLASSES, Q_OBJ, Q_SRC, Q_EXCL, Q_REQSRC, Q_SPECIAL = 1, 6, 7, 10, 11, 16, 21, 24
I_NAME, I_START, I_REWARD_OF, I_CLASS, I_VENDORS = 1, 5, 6, 12, 14


def cbor(b, i=0):
    ib = b[i]
    mt, ai = ib >> 5, ib & 31
    i += 1
    if ai < 24:
        v = ai
    elif ai == 24:
        v = b[i]; i += 1
    elif ai == 25:
        v = int.from_bytes(b[i:i + 2], "big"); i += 2
    elif ai == 26:
        v = int.from_bytes(b[i:i + 4], "big"); i += 4
    elif ai == 27:
        v = int.from_bytes(b[i:i + 8], "big"); i += 8
    else:
        v = None
    if mt == 0:
        return v, i
    if mt == 1:
        return -1 - v, i
    if mt in (2, 3):
        return b[i:i + v].decode("utf-8", "replace"), i + v
    if mt == 4:
        out = []
        for _ in range(v):
            x, i = cbor(b, i)
            out.append(x)
        return out, i
    if mt == 5:
        out = {}
        for _ in range(v):
            k, i = cbor(b, i)
            x, i = cbor(b, i)
            out[k] = x
        return out, i
    if mt == 6:
        return cbor(b, i)
    if mt == 7:
        if ai == 20:
            return False, i
        if ai == 21:
            return True, i
        if ai == 25:
            return struct.unpack(">e", b[i - 2:i])[0], i
        if ai == 26:
            return struct.unpack(">f", b[i - 4:i])[0], i
        if ai == 27:
            return struct.unpack(">d", b[i - 8:i])[0], i
        return None, i
    raise ValueError(mt)


def read(toc):
    raw = collections.defaultdict(dict)
    line_re = re.compile(r"## X-(Item|Quest)-(\d+)-(\w+?)(?:-(\d+))?: (.*)")
    with open(toc, encoding="utf-8", errors="replace") as f:
        for line in f:
            if not line.startswith("## X-"):
                continue
            m = line_re.match(line.rstrip("\n"))
            if not m:
                continue
            kind, id_, field, part, val = m.groups()
            if val.startswith("~"):
                continue
            key = (kind, int(id_))
            if part:
                raw[key].setdefault(field, {})[int(part)] = val
            else:
                raw[key][field] = val

    def decode(v):
        s = "".join(v[k] for k in sorted(v)) if isinstance(v, dict) else v
        s = s.strip()
        return cbor(base64.b64decode(s + "=" * (-len(s) % 4)))[0]

    items, quests = {}, {}
    for (kind, id_), fields in raw.items():
        out = {}
        for f, v in fields.items():
            try:
                x = decode(v)
            except Exception:
                continue
            if f == "S" and isinstance(x, dict):
                out.update(x)
            elif f.isdigit():
                out[int(f)] = x
        (items if kind == "Item" else quests)[id_] = out
    return items, quests


def ints(x):
    if isinstance(x, int):
        return [x]
    if isinstance(x, list):
        return [v for v in x if isinstance(v, int)]
    return []


def main():
    toc = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_TOC
    items, quests = read(toc)

    uses = collections.defaultdict(set)
    for q, f in quests.items():
        ids = set()
        # objectives: { creatures, objects, items, ... } - a list, or (when the
        # first entries are empty) a map keyed 1, 2, 3...; items are entry 3
        ob = f.get(Q_OBJ)
        its = None
        if isinstance(ob, list) and len(ob) >= 3:
            its = ob[2]
        elif isinstance(ob, dict):
            its = ob.get(3)
        if isinstance(its, list):
            for e in its:
                if isinstance(e, list) and e and isinstance(e[0], int):
                    ids.add(e[0])
        ids.update(ints(f.get(Q_SRC)))
        ids.update(ints(f.get(Q_REQSRC)))
        for i in ids:
            uses[i].add(q)
    for i, f in items.items():
        for q in ints(f.get(I_START)):
            if q in quests:
                uses[i].add(q)

    out_items, needed = {}, set()
    for i, qs in uses.items():
        f = items.get(i)
        if not f or f.get(I_CLASS) != 12 or i in KEEP:
            continue
        qs = sorted(q for q in qs if q in quests)
        if not qs:
            continue
        out_items[i] = qs
        needed.update(qs)
    # alternatives: doing one of them means the other can never be done
    for q in list(needed):
        needed.update(q2 for q2 in ints(quests[q].get(Q_EXCL)) if q2 in quests)

    def esc(s):
        return str(s).replace("\\", "\\\\").replace('"', '\\"')

    lines = [
        "-- Generated by tools/build_quest_items.py from QuestieDB (GPL) - do not edit by hand.",
        "-- Which quests use each quest item (objective, provided or required item, or the",
        "-- quest it starts). FLAG Bags marks a quest item DONE once all of them are finished.",
        "-- q = { name, race mask, class mask, { quests that exclude it } }",
        "local ADDON, ns = ...",
        "ns.QuestItemQuests = {",
    ]
    for i in sorted(out_items):
        lines.append("    [%d] = {%s}," % (i, ",".join(str(q) for q in out_items[i])))
    lines.append("}")
    # Items that are only leftovers once no quest in your log uses them: not a
    # quest reward (Marks of Honor...), not sold by a vendor, and used only by
    # one-time quests (no repeatable turn-ins). FLAG marks these "not needed".
    def repeatable(q):
        return isinstance(quests[q].get(Q_SPECIAL), int) and quests[q][Q_SPECIAL] & 1 == 1
    leftover = sorted(i for i, qs in out_items.items()
                      if not items[i].get(I_REWARD_OF) and not items[i].get(I_VENDORS)
                      and not any(repeatable(q) for q in qs))
    lines.append("ns.QuestItemLeftoverOK = {")
    for k in range(0, len(leftover), 20):
        lines.append("    " + " ".join("[%d]=true," % i for i in leftover[k:k + 20]))
    lines.append("}")
    lines.append("ns.QuestItemQuestInfo = {")
    for q in sorted(needed):
        f = quests[q]
        excl = [q2 for q2 in ints(f.get(Q_EXCL)) if q2 in quests]
        lines.append('    [%d] = { "%s", %d, %d%s },' % (
            q, esc(f.get(Q_NAME, "Quest %d" % q)), f.get(Q_RACES) or 0, f.get(Q_CLASSES) or 0,
            (", {%s}" % ",".join(map(str, excl))) if excl else ""))
    lines.append("}")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("quest items:", len(out_items), "leftover-able:", len(leftover), "quests:", len(needed), "->", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
