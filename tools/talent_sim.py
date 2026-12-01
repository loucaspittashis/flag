"""
Talent Compass - build simulation (a talent value model, not a full combat sim).

For every build in TalentCompass/Plans it reads each talent's in-game text per rank
(talentsforever.com game-client data), turns it into effects, and values those
effects with the build's spec profile (tools/sim_profiles/<Class>.json): which
abilities the spec presses and how much of its damage / healing each does, its
form, resource and goal. Then per build:

  * a score per goal: damage, survival, downtime (mana/health between fights),
    utility (control, speed), combined by the build's goal weights;
  * every point that is worth ~nothing for this spec (an ability it never uses,
    another form, an unparsed effect) - the "Lacerate for a cat" check;
  * better swaps: for each weak talent, the best legal alternative (same rules
    as the game: rows, prerequisites, max ranks) and how much the score gains.

    python tools/talent_sim.py --data tf.json            # all builds
    python tools/talent_sim.py --data tf.json Druid       # one class
    python tools/talent_sim.py --data tf.json --explain feral_leveling_pve
    python tools/talent_sim.py --data tf.json --lua       # write TalentCompass/Sim.lua (scores for the Coach tab)

Numbers are estimates from talent texts and the profiles. They are good at
spotting clearly better / worse talents, not at 1-2% differences.
"""
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import talent_check as tc  # noqa: E402  (plan parsing + legal-order replay)

ROOT = Path(__file__).resolve().parent.parent
PROFILES = Path(__file__).resolve().parent / "sim_profiles"
SIMDATA = Path(__file__).resolve().parent / "sim_data"   # curated: {"talents": {name: [effects]}, "profiles": {...}}
FORMS = ["Cat Form", "Bear Form", "Dire Bear Form", "Moonkin Form", "Travel Form", "Aquatic Form",
         "Shadowform", "Stealth", "Ghost Wolf", "Battle Stance", "Defensive Stance", "Berserker Stance"]
SCHOOLS = ["Arcane", "Fire", "Frost", "Nature", "Shadow", "Holy", "Physical"]

# goal weights: how much each part counts for a build's goal
GOALS = {
    "leveling": {"damage": 0.55, "survival": 0.20, "downtime": 0.20, "utility": 0.05},
    "damage":   {"damage": 0.85, "survival": 0.05, "downtime": 0.05, "utility": 0.05},
    "tank":     {"damage": 0.20, "survival": 0.55, "threat": 0.20, "utility": 0.05},
    "heal":     {"healing": 0.60, "downtime": 0.30, "survival": 0.05, "utility": 0.05},
    "pvp":      {"damage": 0.45, "survival": 0.30, "utility": 0.20, "downtime": 0.05},
}


# ---------------------------------------------------------------- data
def load_class(tf, cls):
    """talents {name: {tree,row,max,req,text[],cost}} and spell names of the class"""
    talents = {}
    for ti, t in enumerate(tf["talents"][cls]["trees"]):
        for x in t["talents"]:
            talents[x["name"]] = {"tree": ti + 1, "row": x["row"] - 1, "max": x["max"],
                                  "req": [x["req"]] if isinstance(x.get("req"), str) else (x.get("req") or []),
                                  "text": x.get("desc", []), "cost": x.get("cost", ""), "passive": x.get("passive", True)}
    spells = set()
    for tab in tf["spellbooks"][cls]["tabs"]:
        for n, _ in tab["spells"]:
            spells.add(n)
    # active talents are abilities too
    spells |= {n for n, t in talents.items() if not t["passive"]}
    return talents, spells


# ------------------------------------------------------------- effects
NUM = r"(\d+(?:\.\d+)?)"


def sentences(text):
    return [s.strip() for s in re.split(r"(?<=[.!])\s+|\n+", text) if s.strip()]


def mentioned(sentence, spells):
    """abilities named in a sentence (longest names first, so 'Dire Bear Form' beats 'Bear Form')"""
    found, rest = [], sentence
    for s in sorted(spells, key=len, reverse=True):
        if re.search(r"\b" + re.escape(s) + r"\b", rest):
            found.append(s)
            rest = re.sub(r"\b" + re.escape(s) + r"\b", " ", rest)
    return found


def effects(text, spells):
    """[(kind, value, scope)] from one rank's text. scope = {'abilities':[...], 'school':..., 'forms':[...]}"""
    out = []
    for s in sentences(text):
        low = s.lower()
        abil = [a for a in mentioned(s, spells) if a not in FORMS]
        forms = [f for f in FORMS if f.lower() in low]
        school = next((sc for sc in SCHOOLS if re.search(r"\b" + sc.lower() + r"\b", low)), None)
        scope = {"abilities": abil, "forms": forms, "school": school,
                 "spells_only": " spell" in low and "attack" not in low, "periodic": "periodic" in low or "over time" in low,
                 "melee": "melee" in low or "weapon" in low or "attack power" in low}
        pct = [float(x) for x in re.findall(NUM + r"%", s)]
        p = max(pct) if pct else 0.0

        def add(kind, v):
            out.append((kind, v, scope))

        if re.search(r"critical strike damage|critical damage bonus|critical strike bonus|critical .*damage bonus|crits? .*hit .*harder", low):
            add("critdmg", p)
        elif re.search(r"critical strike chance|chance to get a critical|critical effect chance|crit chance", low) and "against you" not in low and "chance to be critically" not in low:
            add("crit", p)
        elif re.search(r"chance to hit", low) and not re.search(r"their chance to hit|to be hit|chance to hit you", low):
            add("hit", p)
        elif re.search(r"(attack|casting|melee) speed|haste", low) and "movement" not in low and "reduc" not in low.split("speed")[0][-30:]:
            add("haste", p)
        if re.search(r"(damage (done|dealt|caused)|increases (the )?damage|damage of your|damage by|deal(s)? \d+% (more|increased)|increased .*damage)", low) \
                and not re.search(r"damage taken|damage you take|reduces? (all )?damage|damage against you", low):
            add("damage", p)
        if re.search(r"heal(ing|ed)? (done|by|amount|of your)|amount healed|healing spells", low) and "health" not in low[:15]:
            add("healing", p)
        if re.search(r"damage taken|reduces? (all )?(physical )?damage you take|damage against you", low):
            add("mitigation", p)
        if "armor" in low and ("increas" in low or "additional" in low) and "enemy" not in low and "target" not in low:
            add("armor", p if p else 5)
        if re.search(r"\b(dodge|parry|block)\b", low) and "chance" in low and "target" not in low:
            add("avoid", p)
        m = re.search(r"(strength|agility|intellect|stamina|spirit)", low)
        if m and ("increases your" in low or "increases your total" in low or "by " in low) and p:
            add("stat_" + m.group(1), p)
        if re.search(r"(rage|energy|mana) cost|costs? .* less|reduces the cost", low) or re.search(r"cost of your", low):
            amount = re.search(r"by " + NUM + r"( rage| energy| mana)?(?!%)", low)
            add("cost", p if p else (float(amount.group(1)) if amount else 0))
        if re.search(r"cast(ing)? time", low):
            sec = re.search(NUM + r" sec", low)
            add("casttime", float(sec.group(1)) if sec else 0)
        if re.search(r"cooldown", low) and "reduc" in low:
            sec = re.search(NUM + r" (sec|min)", low)
            add("cooldown", (float(sec.group(1)) * (60 if sec and sec.group(2) == "min" else 1)) if sec else p)
        if re.search(r"generate|gain .* (rage|energy|mana)|(rage|energy|mana) (when|each|every)|restor|regenerat|combo point", low):
            add("resource", p if p else 1)
        if re.search(r"movement speed|run speed|mounted", low):
            add("speed", p)
        if re.search(r"\b(stun|daze|snare|immobiliz|interrupt|silence|fear|incapacitat|root|slow|disorient|knock)", low):
            add("control", 1)
        if re.search(r"threat", low) and "reduc" not in low:
            add("threat", p if p else 10)
        if re.search(r"(restores?|regenerates?|heals? you|returns?) .*(health|of your total health)", low):
            add("selfheal", p if p else 2)
    return out


# --------------------------------------------------------------- value
def affected_share(scope, prof):
    """share (0-1) of the profile's damage / healing a scoped effect touches; None = not ours"""
    req_forms = [f for f in scope["forms"] if f in FORMS]
    form = prof.get("form") or "Caster Form"   # no form = caster: form-only talents don't count
    if req_forms and not any(f.split()[0] in form for f in req_forms) \
            and not any(f in prof.get("alsoForms", []) for f in req_forms):
        return 0.0, "other form (" + ", ".join(req_forms) + ")"
    abil = prof.get("abilities", {})
    if scope["abilities"]:
        named = [a for a in scope["abilities"] if a in abil or a in prof.get("uses", [])]
        if not named:
            return 0.0, "abilities not used: " + ", ".join(scope["abilities"][:3])
        return sum(abil.get(a, 0) for a in named) + 0.05 * sum(1 for a in named if a not in abil), None
    if scope["school"] and scope["school"] != "Physical":
        sh = prof.get("schools", {}).get(scope["school"], 0)
        return sh, (None if sh else scope["school"] + " not used")
    if scope["periodic"]:
        return prof.get("periodic", 0.0), None
    if scope["spells_only"]:
        return prof.get("spellShare", 0.0), None
    if scope["melee"]:
        return prof.get("meleeShare", 1 - prof.get("spellShare", 0.0)), None
    return 1.0, None


def value_point(text, prof, spells):
    """value of one talent rank's text for this profile: {part: %}, notes"""
    v, notes = {}, []
    crit, critmult = prof.get("crit", 0.15), prof.get("critMult", 2.0)
    for kind, x, scope in effects(text, spells):
        share, why = affected_share(scope, prof)
        if why:
            notes.append(why)
        if share == 0:
            continue
        x = x or 0
        if kind == "damage":
            v["damage"] = v.get("damage", 0) + x * share
        elif kind == "crit":
            v["damage"] = v.get("damage", 0) + x * (critmult - 1) * share
            if prof.get("goal") == "heal":
                v["healing"] = v.get("healing", 0) + x * (critmult - 1) * share * 0.5
        elif kind == "critdmg":
            v["damage"] = v.get("damage", 0) + crit * x * share
        elif kind == "hit":
            v["damage"] = v.get("damage", 0) + x * share * prof.get("hitValue", 0.8)
        elif kind == "haste":
            v["damage"] = v.get("damage", 0) + x * share * 0.9
        elif kind == "healing":
            v["healing"] = v.get("healing", 0) + x * share
        elif kind == "cost":
            # cheaper abilities: resource-limited specs gain throughput, mana specs gain downtime
            if prof.get("resource") in ("energy", "rage"):
                costs = prof.get("costs", {})
                named = [a for a in scope["abilities"] if a in costs]
                if named and x < 100:
                    gain = sum(prof["abilities"].get(a, 0) * (x / costs[a] * 100 if x >= 1 and not re.search("%", text) else x)
                               for a in named)
                    v["damage"] = v.get("damage", 0) + min(gain, 25) * 0.5
                else:
                    v["damage"] = v.get("damage", 0) + x * share * 0.3
            else:
                v["downtime"] = v.get("downtime", 0) + x * share * 0.5
        elif kind == "resource":
            v["damage" if prof.get("resource") in ("energy", "rage") else "downtime"] = \
                v.get("damage" if prof.get("resource") in ("energy", "rage") else "downtime", 0) + max(x, 2) * share * 0.4
        elif kind == "casttime":
            v["damage"] = v.get("damage", 0) + x / max(prof.get("castTime", 2.5), 0.5) * 100 * share
        elif kind == "cooldown":
            v["damage"] = v.get("damage", 0) + min(x, 60) / 60 * 3 * share
        elif kind == "mitigation":
            v["survival"] = v.get("survival", 0) + x
        elif kind == "armor":
            v["survival"] = v.get("survival", 0) + x * 0.4
        elif kind == "avoid":
            v["survival"] = v.get("survival", 0) + x
        elif kind == "selfheal":
            v["survival"] = v.get("survival", 0) + x * 0.5
            v["downtime"] = v.get("downtime", 0) + x * 0.5
        elif kind.startswith("stat_"):
            stat = kind[5:]
            main = prof.get("stats", {})
            for part, w in main.get(stat, {}).items():
                v[part] = v.get(part, 0) + x * w
        elif kind == "speed":
            v["utility"] = v.get("utility", 0) + x * 0.1
        elif kind == "control":
            v["utility"] = v.get("utility", 0) + 2 * share
        elif kind == "threat":
            v["threat"] = v.get("threat", 0) + x * share
    for name, extra in prof.get("manual", {}).items():
        pass
    return v, notes


def curated_value(effs, ranks, prof):
    """value of a talent at `ranks` ranks from its hand-written effects (tools/sim_data)"""
    v, notes = {}, []
    crit, critmult = prof.get("crit", 0.15), prof.get("critMult", 2.0)
    for e in effs:
        x = e["values"][ranks - 1] if "values" in e else e.get("per_rank", 0) * ranks
        scope = {"abilities": e.get("abilities", []), "forms": [e["form"]] if e.get("form") else [],
                 "school": e.get("school"), "spells_only": e.get("scope") == "spells",
                 "periodic": e.get("scope") == "periodic", "melee": e.get("scope") == "melee"}
        share, why = affected_share(scope, prof)
        if why:
            notes.append(why)
        if share == 0:
            continue
        k = e["kind"]
        if k == "custom":                      # hand estimate per part, already in % terms
            for part, val in e["parts"].items():
                v[part] = v.get(part, 0) + val * ranks * share
            continue
        if k == "ap":                          # flat attack power -> % of physical damage
            v["damage"] = v.get("damage", 0) + x / max(prof.get("apBase", 600), 1) * 100 * share * prof.get("apShare", 0.6)
            continue
        if k == "spellpower":
            v["damage"] = v.get("damage", 0) + x / max(prof.get("spBase", 300), 1) * 100 * share * 0.8
            continue
        if k == "stat":
            for part, w in prof.get("stats", {}).get(e["stat"], {}).items():
                v[part] = v.get(part, 0) + x * w
            continue
        kind = {"damage": "damage", "crit": "crit", "critdmg": "critdmg", "hit": "hit", "haste": "haste",
                "healing": "healing", "cost": "cost", "resource": "resource", "casttime": "casttime",
                "cooldown": "cooldown", "mitigation": "mitigation", "armor": "armor", "avoid": "avoid",
                "selfheal": "selfheal", "speed": "speed", "control": "control", "threat": "threat"}.get(k)
        if not kind:
            notes.append("unknown effect " + k)
            continue
        part_vals, _ = value_effect(kind, x, scope, share, prof, e)
        for part, val in part_vals.items():
            v[part] = v.get(part, 0) + val
    return v, notes


def value_effect(kind, x, scope, share, prof, e):
    v = {}
    crit, critmult = prof.get("crit", 0.15), prof.get("critMult", 2.0)
    if kind == "damage":
        v["damage"] = x * share
    elif kind == "crit":
        v["damage"] = x * (critmult - 1) * share
        if prof.get("goal") == "heal":
            v["healing"] = x * (critmult - 1) * share * 0.5
    elif kind == "critdmg":
        v["damage"] = crit * x * share
    elif kind == "hit":
        v["damage"] = x * share * prof.get("hitValue", 0.8)
    elif kind == "haste":
        v["damage" if prof.get("goal") != "heal" else "healing"] = x * share * 0.9
    elif kind == "healing":
        v["healing"] = x * share
    elif kind == "cost":
        # x = % cheaper on the scoped abilities (curated data gives %, flat costs are converted by the writer)
        if prof.get("resource") in ("energy", "rage"):
            v["damage"] = x * share * 0.8
        elif prof.get("goal") == "heal":
            v["downtime"] = x * share * 0.6
        else:
            v["downtime"] = x * share * 0.5
    elif kind == "resource":
        # x = % more resource per minute (curated)
        v["damage" if prof.get("resource") in ("energy", "rage") else "downtime"] = x * 0.8
    elif kind == "casttime":
        v["damage" if prof.get("goal") != "heal" else "healing"] = x / max(prof.get("castTime", 2.5), 0.5) * 100 * share
    elif kind == "cooldown":
        v["damage"] = x * share
    elif kind == "mitigation":
        v["survival"] = x
    elif kind == "armor":
        v["survival"] = x * 0.4
    elif kind == "avoid":
        v["survival"] = x
    elif kind == "selfheal":
        v["survival"] = x * 0.5
        v["downtime"] = x * 0.5
    elif kind == "speed":
        v["utility"] = x * 0.1
    elif kind == "control":
        v["utility"] = x
    elif kind == "threat":
        v["threat"] = x * share
    return v, []


def talent_values(talents, prof, spells, curated=None):
    """value of each talent at each rank count: {name: [(parts, notes) for 1..max ranks]}"""
    out = {}
    for name, t in talents.items():
        ranks = []
        for r in range(1, t["max"] + 1):
            if curated is not None:
                if name in curated:
                    v, notes = curated_value(curated[name], r, prof)
                else:
                    v, notes = {}, ["NOT CURATED"]
            else:
                txt = t["text"][r - 1] if r - 1 < len(t["text"]) else (t["text"][-1] if t["text"] else "")
                if t["cost"]:
                    txt = t["cost"] + ". " + txt
                v, notes = value_point(txt, prof, spells)
            manual = prof.get("manual", {}).get(name)
            if manual:
                v = {k: x * r / t["max"] for k, x in manual.items()}
                notes = ["hand value"]
            ranks.append((v, notes))
        out[name] = ranks
    return out


def goal_weights(prof, key=""):
    """goal weights for a build: mana users in damage / PvP also need mana to last the fight,
    PvP healers need survival and control too"""
    goal = prof["goal"]
    w = dict(GOALS[goal])
    if prof.get("resource") == "mana" and goal in ("damage", "pvp"):
        w["downtime"] = w.get("downtime", 0) + 0.15
        w["damage"] -= 0.15
    if goal == "heal" and "_pvp" in key:
        w = {"healing": 0.45, "downtime": 0.20, "survival": 0.20, "utility": 0.15}
    return w


def score(parts, goal):
    w = goal if isinstance(goal, dict) else GOALS[goal]
    return sum(parts.get(k, 0) * wk for k, wk in w.items())


def build_score(have, values, goal):
    total, per = 0.0, {}
    for n, r in have.items():
        if n in values and r > 0:
            parts, _ = values[n][min(r, len(values[n])) - 1]
            s = score(parts, goal)
            per[n] = s
            total += s
    return total, per


# ---------------------------------------------------------------- swaps
def legal(points, talents):
    total, probs, have = tc.replay(points, talents)
    return total == 51 and not probs, have


def try_swaps(points, talents, values, goal):
    """for every talent in the build: the best single swap of its ranks (same level slots) that stays legal"""
    base_have = legal(points, talents)[1]
    base, per = build_score(base_have, values, goal)
    found = []
    names = sorted(per, key=lambda n: per[n] / max(base_have[n], 1))
    for weak in names[:10]:
        r = base_have[weak]
        best = None
        for cand, t in talents.items():
            if cand in base_have and base_have[cand] + r > t["max"]:
                continue
            if cand not in base_have and r > t["max"]:
                continue
            new = []
            for n, rr, tt in points:
                new.append((cand, rr, t["tree"]) if n == weak else (n, rr, tt))
            ok, have = legal(new, talents)
            if not ok:
                continue
            s, _ = build_score(have, values, goal)
            if s > base + 0.5 and (not best or s > best[1]):
                best = (cand, s)
        if best:
            found.append((weak, r, best[0], best[1] - base))
    found.sort(key=lambda x: -x[3])
    return base, per, found


# ------------------------------------------------------------------ main
def main():
    args = sys.argv[1:]
    data = Path(args[args.index("--data") + 1]) if "--data" in args else None
    tf = json.loads(data.read_text(encoding="utf-8")) if data else tc.fetch(tc.SOURCES["talentsforever.com"])
    explain = args[args.index("--explain") + 1] if "--explain" in args else None
    only = [a for a in args if a in tc.CLASSES]
    results = {}
    for cls in only or tc.CLASSES:
        sd = SIMDATA / f"{cls}.json"
        pf = sd if sd.exists() else PROFILES / f"{cls}.json"
        plan_file = tc.PLANS / f"{cls}.lua"
        if not pf.exists() or not plan_file.exists():
            continue
        simdata = json.loads(pf.read_text(encoding="utf-8"))
        profiles = simdata.get("profiles", simdata)
        curated = simdata.get("talents") if sd.exists() else None
        talents, spells = load_class(tf, cls)
        for b in tc.plan_builds(plan_file.read_text(encoding="utf-8")):
            prof = profiles.get(b["key"])
            if not prof:
                print(f"{cls:8} {b['key']:26} (no profile)")
                continue
            goal = goal_weights(prof, b["key"])
            values = talent_values(talents, prof, spells, curated)
            ok, have = legal(b["points"], talents)
            base, per, swaps = try_swaps(b["points"], talents, values, goal)
            # prerequisites of other talents in the build are not "wasted"
            needed = {q for n in have for q in talents.get(n, {}).get("req", [])}
            dead = [n for n in have if per.get(n, 0) <= 0.05 and n not in needed]
            results[(cls, b["key"])] = {"score": base, "dead": dead, "swaps": swaps[:4], "per": per, "have": have}
            print(f"{cls:8} {b['key']:26} goal={prof['goal']:8} score={base:6.1f}  zero-value: {', '.join(dead) or '-'}")
            for weak, r, cand, gain in swaps[:4]:
                print(f"           swap {r}x {weak} -> {cand}: +{gain:.1f}")
            if explain == b["key"]:
                for n in sorted(have, key=lambda n: -per.get(n, 0)):
                    parts, notes = values[n][min(have[n], len(values[n])) - 1]
                    print(f"    {have[n]}x {n:28} {per.get(n, 0):6.2f}  {json.dumps({k: round(v, 1) for k, v in parts.items()})}  {'; '.join(sorted(set(notes)))}")
    return results


if __name__ == "__main__":
    main()
