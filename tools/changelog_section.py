"""Print one version's section of a CHANGELOG.md (for release notes).
    python tools/changelog_section.py TalentCompass/CHANGELOG.md 1.0.0
Exit code 2 when the version has no section."""
import re
import sys

text = open(sys.argv[1], encoding="utf-8").read()
version = sys.argv[2].lstrip("v").replace("tc-", "")
m = re.search(r"^## " + re.escape(version) + r"\b[^\n]*\n(.*?)(?=^## |\Z)", text, re.S | re.M)
if not m:
    sys.exit(2)
title = re.match(r"^## [^\n]*", text[m.start():]).group(0)[3:]
print(f"## FLAG Talent Compass {title}\n\n{m.group(1).strip()}\n")
