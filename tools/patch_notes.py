"""
Release notes from FLAG/PatchNotes.lua (the same notes as the in-game tab).

    python tools/patch_notes.py 1.3.0        # markdown for that version
    python tools/patch_notes.py --check      # parse every entry (CI sanity check)
    python tools/patch_notes.py --verify 1.3.0   # fail if that version's feature is still off

Exit code 2 if the version has no notes (the release then falls back to the
commit list).
"""
import re
import sys
from pathlib import Path

NOTES = Path(__file__).resolve().parent.parent / "FLAG" / "PatchNotes.lua"
SECTIONS = [("new", "New"), ("improved", "Improved"), ("fixed", "Fixed")]


def _strings(block):
    """All "..." strings in a Lua table body (handles \\" escapes)."""
    return [m.group(1).replace('\\"', '"').replace("\\\\", "\\") for m in re.finditer(r'"((?:[^"\\]|\\.)*)"', block)]


def parse(text):
    body = text[text.index("ns.PatchNotes = {"):]
    entries = []
    # each entry starts with: version = "x.y.z"
    starts = [m.start() for m in re.finditer(r'\{\s*version\s*=', body)]
    for i, st in enumerate(starts):
        chunk = body[st: starts[i + 1] if i + 1 < len(starts) else len(body)]
        e = {}
        for key in ("version", "date", "title", "feature"):
            m = re.search(key + r'\s*=\s*"((?:[^"\\]|\\.)*)"', chunk)
            if m:
                e[key] = m.group(1).replace('\\"', '"')
        for key, _ in SECTIONS:
            m = re.search(key + r'\s*=\s*\{(.*?)\n\s*\},', chunk, re.S)
            e[key] = _strings(m.group(1)) if m else []
        entries.append(e)
    return entries


def markdown(e):
    out = [f"## FLAG {e['version']} - {e.get('title', '')}", f"*{e.get('date', '')}*", ""]
    for key, title in SECTIONS:
        if e.get(key):
            out.append(f"**{title}**")
            out += [f"- {line}" for line in e[key]]
            out.append("")
    return "\n".join(out).strip() + "\n"


def main():
    entries = parse(NOTES.read_text(encoding="utf-8"))
    if sys.argv[1:] == ["--check"]:
        for e in entries:
            assert e.get("version") and e.get("date") and e.get("title"), e
            print(e["version"], e["date"], e["title"], {k: len(e[k]) for k, _ in SECTIONS})
        return
    if sys.argv[1] == "--verify":
        version = sys.argv[2].lstrip("v")
        config = (NOTES.parent / "Config.lua").read_text(encoding="utf-8")
        for e in entries:
            if e.get("version") == version and e.get("feature"):
                for feature in re.findall(r"[^,\s]+", e["feature"]):   # "a,b" = several switches
                    m = re.search(r"\b" + re.escape(feature) + r"\s*=\s*(true|false)", config)
                    if not m or m.group(1) != "true":
                        sys.exit(f"{version} ships '{feature}' but it is still off in Config.lua features")
        print(f"{version}: ok")
        return
    version = sys.argv[1].lstrip("v")
    for e in entries:
        if e.get("version") == version:
            sys.stdout.write(markdown(e))
            return
    sys.exit(2)


if __name__ == "__main__":
    main()
