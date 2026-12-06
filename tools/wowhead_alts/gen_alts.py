"""
Talent Compass - tools/wowhead_alts/gen_alts.py

Writes TalentCompass/Plans/Alternatives.lua: every Wowhead WoW: Forever build
(builds_all.json, read from Wowhead's class guide pages) that differs by 14+
points from all of Compass's own builds, as a "More builds" entry.
Talents come from the build codes (decoder.py + wh_order.json, the talent
order of Wowhead's calculator); the point order is ours (main tree first, row
by row); every build is replayed against the real tree (legal, 51 points).

    python tools/wowhead_alts/gen_alts.py . path/to/talentsforever-data.json
"""
import json, sys, os, re
root, TF = sys.argv[1], sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(root, 'tools')); sys.path.insert(0, HERE)
import talent_sim as ts, talent_check as tc
from decoder import decode
tf = json.load(open(TF, encoding='utf-8'))

EXTRA_WHY = {
 "Improved Health Funnel": "Health Funnel heals your demon more for less of your health.",
 "Improved Voidwalker": "Voidwalker abilities 30% stronger: Torment, Consume Shadows, Sacrifice, Suffering.",
 "Power in Light": "Smite and Penance hit 10% harder on targets with your Holy Fire or Shadow Word: Pain.",
 "Improved Revive Pet": "Revive Pet is faster and cheaper, and your pet comes back with more health.",
 "Burning Soul": "Fire spells are rarely pushed back when you're hit, and cause less threat.",
 "Improved Expose Armor": "Cheaper Expose Armor, and it refunds Combo Points at 5 points.",
 "Improved Reincarnation": "Reincarnation back 20 min sooner, +4% health, and you come back with more health and mana.",
 "Quick Getaway": "Sap one more target, and run 30% faster for 3 sec after a Sap.",
 "Searing Light": "+5% Holy damage; Holy Fire ticks can make your next Holy Nova cost no mana.",
}
CONT = re.compile(r' to \d+/\d+')
def why_texts(cls):
    src = (tc.PLANS / f'{cls}.lua').read_text(encoding='utf-8')
    out = {}
    for n, r, t, w in re.findall(r'\{ "([^"]+)",\s*(\d+),\s*(\d),\s*"((?:[^"\\]|\\.)*)"', src):
        if not CONT.search(w) and n not in out: out[n] = w
    return out
def first_sentence(text):
    t = re.sub(r'\s+', ' ', text or '').strip()
    m = re.match(r'(.+?\.)(\s|$)', t)
    t = m.group(1) if m else t
    return t if len(t) <= 110 else t[:107].rsplit(' ', 1)[0] + '...'
def lua(s): return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'
from names import gaps, auto_name, KEEP
RENAME = {
 "Holy leveling - Shockadin Tree": "Shockadin leveling", "Retribution raid - Holy (Shockadin)": "Shockadin raid",
 "Retribution PvP - Holy (Shockadin)": "Shockadin PvP", "Assassination PvP - Mutilate PvP": "Mutilate PvP",
 "Combat - Combat Backstab": "Combat Backstab", "Subtlety - Deep Sub": "Deep Subtlety", "Subtlety - Hemo Seal Fate": "Hemorrhage/Seal Fate",
 "Elemental raid - Shamanistic Focus": "Elemental - Shamanistic Focus", "Elemental PvP - Ele/Resto Hybrid": "Elemental/Restoration PvP",
 "Destruction leveling - Solo Build": "Destruction leveling (solo)", "Survival Melee": "Survival melee",
 "Marksmanship": "Marksmanship raid", "Assassination": "Assassination raid", "Protection tank leveling": "Protection leveling",
}
PREFIX = {"druid/restoration": "resto", "hunter/beast-mastery": "beastmastery"}
def pick_profile(b, plans_, mode, nearest):
    spec = b["page"].split("/")[0] + "/" + b["page"].split("/")[1]
    pre = PREFIX.get(spec, spec.split("/")[1])
    role = "heal" if "healer" in b["page"] else "tank" if "tank" in b["page"] else "dps"
    keys = [p["key"] for p in plans_]
    want = ([f"{pre}_leveling_pve"] if "leveling" in b["page"] and mode == "PvE" else []) + [f"{pre}_{role}_{mode.lower()}", f"{pre}_{role}_pve", f"{pre}_dps_{mode.lower()}"]
    for k in want:
        if k in keys: return k
    return nearest
G = gaps(root, HERE)
names = {}
for i, b, got, best in G:
    n = KEEP.get(b["code"]) or auto_name(b); n = RENAME.get(n, n)
    names.setdefault((b["cls"], n), []).append(i)
ALTS = {}
for i, b, got, best in G:
    n = KEEP.get(b["code"]) or auto_name(b); n = RENAME.get(n, n)
    cls = b["cls"].capitalize()
    talents_ = ts.load_class(tf, cls)[0]
    split = [0, 0, 0]
    for t, r in got.items(): split[talents_[t]["tree"] - 1] += r
    if len(names[(b["cls"], n)]) > 1: n = f"{n} ({'/'.join(map(str, split))})"
    mode = "PvP" if "PvP" in n or "PvP" in b["h2"] else "PvE"
    plans_ = tc.plan_builds((tc.PLANS / f"{cls}.lua").read_text(encoding="utf-8"))
    prof = pick_profile(b, plans_, mode, best[1])
    key = "wh_" + b["cls"] + "_" + re.sub(r"[^a-z0-9]+", "_", n.lower()).strip("_")
    about = "Wowhead: " + re.sub(r"^Best ", "", b["h2"]) + (" - " + b["tab"] if b["tab"] and len(b["tab"]) > 1 else "") + f" ({'/'.join(map(str, split))})."
    ALTS[i] = (key, n, mode, prof, about)
B = json.load(open(os.path.join(HERE, "builds_all.json")))
PICK = {i: b["pick"] for i, b in enumerate(B) if b.get("pick")}
by_class = {}
for idx, (key, name, mode, prof_key, about) in ALTS.items():
    b = B[idx]; cls = b['cls'].capitalize()
    sd = json.loads((ts.SIMDATA / f'{cls}.json').read_text(encoding='utf-8'))
    talents, spells = ts.load_class(tf, cls)
    prof = sd['profiles'][prof_key]; goal = ts.goal_weights(prof, prof_key)
    values = ts.talent_values(talents, prof, spells, sd.get('talents'))
    target, _ = decode(b['cls'], b['code'], root)
    # order: the build's main tree first, row by row (each talent to its full
    # rank before the next), then the second tree, then the third; inside a row
    # the talent worth most to this spec first. Prerequisites come first.
    split = {1: 0, 2: 0, 3: 0}
    for n, r in target.items(): split[talents[n]['tree']] += r
    tree_order = sorted(split, key=lambda t: -split[t])
    def val(n):
        s, _ = ts.build_score({n: target[n]}, values, goal)
        return s / target[n]
    seq = []
    for t in tree_order:
        names = [n for n in target if talents[n]['tree'] == t]
        names.sort(key=lambda n: (talents[n]['row'], -val(n)))
        done = set()
        while len(done) < len(names):
            for n in names:
                if n in done: continue
                if all(q in done or talents[q]['tree'] != t for q in talents[n]['req']):
                    seq.append(n); done.add(n); break
    order = []
    for n in seq: order += [n] * target[n]
    have = dict(target); base, _ = ts.build_score(have, values, goal)
    # merge consecutive picks
    entries = []
    for n in order:
        if entries and entries[-1][0] == n: entries[-1][1] += 1
        else: entries.append([n, 1])
    whys = why_texts(cls)
    seen, lines = {}, []
    for i, (n, r) in enumerate(entries):
        lvl = 10 + sum(e[1] for e in entries[:i])
        if lvl in (10, 21, 31, 41, 51) or (i and (lvl - 1) // 10 != (lvl - 1 - 0) // 10 and False): pass
        got = seen.get(n, 0) + r; seen[n] = got
        mx = talents[n]['max']
        if got - r > 0: w = f"{n} to {got}/{mx}."
        else: w = EXTRA_WHY.get(n) or re.sub(r' - (?:the )?path (?:to|down) [^.]*', '', whys.get(n) or '') or first_sentence((talents[n]['text'] or [''])[min(r, len(talents[n]['text'])) - 1])
        lines.append((lvl, f'            {{ {lua(n)}, {r}, {talents[n]["tree"]}, {lua(w)} }},'))
    ok, chk = ts.legal([(n, r, talents[n]['tree']) for n, r in entries], talents)
    assert ok and chk == target, key
    # level comments: 10-20, 21-30, ... 51-60
    body, bands = [], [(10, 20), (21, 30), (31, 40), (41, 50), (51, 60)]
    bi = 0
    for lvl, l in lines:
        while bi < len(bands) and lvl >= bands[bi][0]:
            body.append(f'            -- level {bands[bi][0]}-{bands[bi][1]}'); bi += 1
        body.append(l)
    split = [0, 0, 0]
    for n, r in target.items(): split[talents[n]['tree'] - 1] += r
    page = 'https://www.wowhead.com/forever/guide/classes/' + b['page']
    notes = [about] + ([f"Pick this if {PICK[idx]}"] if idx in PICK else []) + ["Wowhead lists the final 51 points; the point order is Talent Compass's: the main tree first, row by row, then the other trees."]
    stats = None
    m = re.search(r'key = "' + prof_key + r'".*?stats = (\{[^}]*\})', (tc.PLANS / f'{cls}.lua').read_text(encoding='utf-8'), re.S)
    stats = m.group(1) if m else None
    out = [f'    {{', f'        key = {lua(key)}, name = {lua(name)}, mode = {lua(mode)}, alt = true,',
           f'        -- Wowhead: {b["h2"]}{" / " + b["tab"] if b["tab"] else ""} ({"/".join(map(str, split))}), build code {b["code"]}',
           f'        source = {lua("Wowhead (checked 6 Dec 2026): " + b["h2"].replace("Best ", "") + (" - " + b["tab"] if b["tab"] else ""))},',
           '        points = {'] + body + ['        },', '        notes = {'] + [f'            {lua(n)},' for n in notes] + ['        },']
    if stats: out.append(f'        stats = {stats},')
    out.append('    },')
    by_class.setdefault(cls, []).append('\n'.join(out))
    print(f'{cls:8} {name:40} {"/".join(map(str, split))} entries={len(entries)} sim={base:.1f}')
txt = ['-- =====================================================================',
       '--  Talent Compass - Plans/Alternatives.lua',
       '--  More builds: Wowhead\'s other WoW: Forever builds for each spec (Soul Link',
       '--  PvP, Frostfire, Demonic Pact...). They are listed under "More builds" in',
       '--  the build menu and are never picked for you automatically - the main build',
       '--  of each spec (in the class files) scores as high or higher in our simulation.',
       '--  Talents come from Wowhead\'s build codes; the point order is ours.',
       '--  Generated by a script; same format as the class files (alt = true).',
       '-- =====================================================================',
       'local ADDON, ns = ...', '', 'ns.Plans = ns.Plans or {}',
       'local function Add(class, list)',
       '    ns.Plans[class] = ns.Plans[class] or {}',
       '    for _, p in ipairs(list) do table.insert(ns.Plans[class], p) end',
       'end', '']
for cls, plans in by_class.items():
    txt.append(f'Add("{cls.upper()}", {{'); txt += plans; txt.append('})'); txt.append('')
open(os.path.join(root, 'TalentCompass/Plans/Alternatives.lua'), 'w', encoding='utf-8', newline='\n').write('\n'.join(txt))
