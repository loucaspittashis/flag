"""
Talent Compass - talent tracker.

Downloads WoW: Forever talent data from two independent sources and checks:
  1. every Talent Compass build (TalentCompass/Plans/*.lua) against it:
     51 points, talent exists, tree, row unlocks, prerequisites, max ranks,
     and every optional swap;
  2. the two sources against each other (a talent only one has, or a
     different tree/row/rank count);
  3. both against the last reviewed snapshot (tools/talent_data/baseline.json):
     new, removed or changed talents and rank texts = Blizzard changed something.

Sources (credited in the addon):
  wowforever.gg  /assets/talent-data.json
  talentsforever.com  /data.json   (CC BY 4.0, read from the game client)

    python tools/talent_check.py                  # check, print a markdown report
    python tools/talent_check.py --report out.md  # also write the report to a file
    python tools/talent_check.py --update-baseline   # after reviewing a change
    python tools/talent_check.py --offline DIR    # use wf.json / tf.json saved in DIR

Exit code: 0 = all good, 1 = something to look at (the weekly workflow then
opens or updates a GitHub issue with the report).
"""
import json
import os
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PLANS = ROOT / "TalentCompass" / "Plans"
BASELINE = Path(__file__).resolve().parent / "talent_data" / "baseline.json"
SOURCES = {
    "wowforever.gg": "https://wowforever.gg/assets/talent-data.json",
    "talentsforever.com": "https://talentsforever.com/data.json",
}
CLASSES = ["Warrior", "Paladin", "Hunter", "Rogue", "Priest", "Shaman", "Mage", "Warlock", "Druid"]
UA = "Mozilla/5.0 (compatible; TalentCompass talent check)"


# ---------------------------------------------------------------- download
def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode("utf-8"))


# normalized: {class: {talent: {"tree": 1-3, "row": 0-based, "max": n, "req": [names], "text": [rank texts]}}}
def norm_wf(d):
    out = {}
    for c in d["classes"]:
        name = c["nameEn"]
        if name not in CLASSES:
            continue
        ids, cls = {}, {}
        for ti, t in enumerate(c["trees"]):
            for tal in t["talents"]:
                ids[tal["id"]] = tal["name"]
        for ti, t in enumerate(c["trees"]):
            for tal in t["talents"]:
                req = [ids.get(r["id"] if isinstance(r, dict) else r, "?") for r in tal.get("requires", [])]
                cls[tal["name"]] = {"tree": ti + 1, "row": tal["row"], "max": tal["maxRank"], "req": req,
                                    "text": [r.get("description", "") for r in tal.get("ranks", [])]}
        out[name] = cls
    return out, d.get("version") or d.get("updatedAt")


def norm_tf(d):
    out = {}
    for name in CLASSES:
        c = d["talents"].get(name)
        if not c:
            continue
        cls = {}
        for ti, t in enumerate(c["trees"]):
            for tal in t["talents"]:
                req = tal.get("requires") or tal.get("req") or []
                if isinstance(req, str):
                    req = [req]
                cls[tal["name"]] = {"tree": ti + 1, "row": tal["row"] - 1, "max": tal["max"],
                                    "req": [r if isinstance(r, str) else r.get("name", "?") for r in req],
                                    "text": list(tal.get("desc", []))}
        out[name] = cls
    return out, d.get("generated")


# ------------------------------------------------------------ plan parsing
def block_end(text):
    """index just past the '}' closing the first '{' (strings and -- comments skipped)"""
    depth, i = 0, text.index("{")
    while i < len(text):
        ch = text[i]
        if ch == '"':
            i = text.index('"', i + 1)
        elif ch == "-" and text.startswith("--", i):
            i = text.find("\n", i)
            if i == -1:
                break
        elif ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return i + 1
        i += 1
    return len(text)


def plan_builds(src):
    out = []
    for m in re.finditer(r'key = "([^"]+)", name = "([^"]+)"', src):
        nxt = src.find('key = "', m.end())
        block = src[m.start(): nxt if nxt != -1 else len(src)]
        pb = block[block.index("points = {"):]
        pb = pb[: block_end(pb)]
        pts = [(n, int(r), int(t)) for n, r, t in re.findall(r'\{ "([^"]+)",\s+(\d+),\s*(\d),', pb)]
        opt = []
        if "optional = {" in block:
            ob = block[block.index("optional = {"):]
            ob = ob[: block_end(ob)]
            for line in ob.splitlines():
                mm = re.search(r'\{ "([^"]+)",\s+(\d+),\s*(\d),.*instead = "([^"]+)"', line)
                if mm:
                    opt.append((mm.group(1), int(mm.group(2)), int(mm.group(3)), mm.group(4)))
        out.append({"key": m.group(1), "name": m.group(2), "points": pts, "optional": opt})
    return out


def replay(points, data):
    spent, have, lvl, probs = {1: 0, 2: 0, 3: 0}, {}, 9, []
    for n, r, t in points:
        info = data.get(n)
        if not info:
            probs.append(f"'{n}' is not in the tree")
            lvl += r
            continue
        if info["tree"] != t:
            probs.append(f"'{n}' is in tree {info['tree']}, the build says {t}")
        for _ in range(r):
            lvl += 1
            if spent[info["tree"]] < 5 * info["row"]:
                probs.append(f"'{n}' at level {lvl} needs {5 * info['row']} points in its tree (has {spent[info['tree']]})")
            for q in info["req"]:
                if q in data and have.get(q, 0) < data[q]["max"]:
                    probs.append(f"'{n}' at level {lvl} needs '{q}' maxed first")
            have[n] = have.get(n, 0) + 1
            spent[info["tree"]] += 1
            if have[n] > info["max"]:
                probs.append(f"'{n}' has {have[n]} ranks, max is {info['max']}")
    return lvl - 9, sorted(set(probs)), have


def check_plans(data, label):
    lines, bad = [], 0
    for cls in CLASSES:
        f = PLANS / f"{cls}.lua"
        if not f.exists() or cls not in data:
            continue
        for b in plan_builds(f.read_text(encoding="utf-8")):
            total, probs, have = replay(b["points"], data[cls])
            if total != 51:
                probs.append(f"{total} points (should be 51)")
            for on, orr, ot, inst in b["optional"]:
                if on not in data[cls]:
                    probs.append(f"optional '{on}' is not in the tree")
                elif have.get(inst, 0) < orr:
                    probs.append(f"optional '{on}' replaces '{inst}', but the build has only {have.get(inst, 0)} of it")
                else:
                    swapped, left = [], orr
                    for n, r, t in reversed(b["points"]):
                        if n == inst and left > 0:
                            take = min(r, left); left -= take
                            swapped.append((on, take, ot))
                            if r - take > 0:
                                swapped.append((n, r - take, t))
                        else:
                            swapped.append((n, r, t))
                    _, p2, _ = replay(list(reversed(swapped)), data[cls])
                    probs += [f"optional swap '{on}' for '{inst}': {p}" for p in p2]
            if probs:
                bad += 1
                lines.append(f"- **{cls} / {b['name']}** ({label}):")
                lines += [f"  - {p}" for p in probs]
    return bad, lines


def compare(a, b, la, lb, used):
    """differences between two normalized sources; 'used' = talents in our builds (listed first)"""
    lines = []
    for cls in CLASSES:
        ta, tb = a.get(cls, {}), b.get(cls, {})
        for n in sorted(set(ta) | set(tb)):
            mark = " **(in a build)**" if n in used.get(cls, set()) else ""
            if n not in tb:
                lines.append(f"- {cls}: '{n}' only in {la}{mark}")
            elif n not in ta:
                lines.append(f"- {cls}: '{n}' only in {lb}{mark}")
            else:
                for k in ("tree", "row", "max"):
                    if ta[n][k] != tb[n][k]:
                        lines.append(f"- {cls}: '{n}' {k} {ta[n][k]} ({la}) vs {tb[n][k]} ({lb}){mark}")
    return lines


def text_changes(old, new, label, used):
    lines = []
    for cls in CLASSES:
        to, tn = old.get(cls, {}), new.get(cls, {})
        for n in sorted(set(to) | set(tn)):
            mark = " **(in a build)**" if n in used.get(cls, set()) else ""
            if n not in tn:
                lines.append(f"- {cls}: '{n}' removed ({label}){mark}")
            elif n not in to:
                lines.append(f"- {cls}: '{n}' is new ({label}){mark}")
            else:
                for k in ("tree", "row", "max"):
                    if to[n][k] != tn[n][k]:
                        lines.append(f"- {cls}: '{n}' {k} {to[n][k]} -> {tn[n][k]} ({label}){mark}")
                if to[n]["text"][-1:] != tn[n]["text"][-1:]:
                    lines.append(f"- {cls}: '{n}' text changed ({label}){mark}: \"{(tn[n]['text'] or [''])[-1][:160]}\"")
    return lines


def main():
    args = sys.argv[1:]
    raw = {}
    if "--offline" in args:
        d = Path(args[args.index("--offline") + 1])
        raw["wowforever.gg"] = json.loads((d / "wf.json").read_text(encoding="utf-8"))
        raw["talentsforever.com"] = json.loads((d / "tf.json").read_text(encoding="utf-8"))
    else:
        for label, url in SOURCES.items():
            try:
                raw[label] = fetch(url)
            except Exception as e:      # one source down is worth a note, not a failure
                print(f"warning: could not download {label}: {e}", file=sys.stderr)
    data, versions = {}, {}
    if "wowforever.gg" in raw:
        data["wowforever.gg"], versions["wowforever.gg"] = norm_wf(raw["wowforever.gg"])
    if "talentsforever.com" in raw:
        data["talentsforever.com"], versions["talentsforever.com"] = norm_tf(raw["talentsforever.com"])
    if not data:
        sys.exit("No talent source could be downloaded.")

    if "--update-baseline" in args:
        BASELINE.parent.mkdir(parents=True, exist_ok=True)
        BASELINE.write_text(json.dumps({"versions": versions, "data": data}, ensure_ascii=False, indent=0), encoding="utf-8")
        print(f"Baseline saved: {versions}")
        return 0

    used = {}
    for cls in CLASSES:
        f = PLANS / f"{cls}.lua"
        if f.exists():
            used[cls] = {n for b in plan_builds(f.read_text(encoding="utf-8"))
                         for n, _, _ in b["points"] + [(o[0], 0, 0) for o in b["optional"]]}

    report = ["# Talent check", "", "Sources: " + ", ".join(f"{k} ({v})" for k, v in versions.items()), ""]
    problems = []
    # 1) builds (the game's client data first, the guide site second)
    for label in ("talentsforever.com", "wowforever.gg"):
        if label in data:
            bad, lines = check_plans(data[label], label)
            report.append(f"## Builds vs {label}: " + ("all OK" if not bad else f"{bad} build(s) with problems"))
            report += lines + [""]
            problems += lines
    # 2) the two sources against each other
    if len(data) == 2:
        lines = compare(data["wowforever.gg"], data["talentsforever.com"], "wowforever.gg", "talentsforever.com", used)
        report.append("## wowforever.gg vs talentsforever.com: " + ("same" if not lines else f"{len(lines)} difference(s)"))
        report += lines + [""]
        # a rank-limit difference only blocks when a build goes over one of the
        # two limits - step 1 already checks every build against both sites,
        # so one site lagging behind a patch (Iron Will 5 -> 3) doesn't block
        problems += [l for l in lines if "(in a build)" in l and "' max " not in l]
    # 3) changes since the last reviewed snapshot
    if BASELINE.exists():
        base = json.loads(BASELINE.read_text(encoding="utf-8"))
        for label in data:
            if label in base["data"]:
                lines = text_changes(base["data"][label], data[label], label, used)
                report.append(f"## Changes since the last review ({label}, was {base['versions'].get(label)}): "
                              + ("none" if not lines else f"{len(lines)}"))
                report += lines + [""]
                problems += lines
    else:
        report.append("## No baseline yet: run with --update-baseline after reviewing.")

    report.append("When the changes are handled: `python tools/talent_check.py --update-baseline` and commit tools/talent_data/baseline.json.")
    text = "\n".join(report)
    print(text)
    if "--report" in args:
        Path(args[args.index("--report") + 1]).write_text(text, encoding="utf-8")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
