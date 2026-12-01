"""Guard against the "unknown treated as zero" bug class in FLAG.

When item data isn't loaded yet (GetItemInfo / GetItemStats return nil) or a
price is missing, writing `or 0` turns "unknown" into "worth nothing" - and
FLAG then gives confident wrong advice ("Upgrade +100%", "Leave it", "Toss
<a BoE blue>"). Value lookups must return nil and callers must branch on it.

This script scans FLAG/*.lua for the risky patterns below and fails unless the
line ends with a comment explaining why zero is right there:

    local n = GetNumLootItems and GetNumLootItems() or 0   -- zero-ok: no API = no loot slots

Usage:  python tools/check_unknown_zero.py   (exit code 1 on findings)
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FLAG = os.path.join(ROOT, "FLAG")

# Big generated data files: no logic, nothing to check
SKIP = {"GearInfo.lua", "MarketTrends.lua", "Houses.lua", "DungeonLoot.lua"}

PATTERNS = [
    ("value lookup 'or 0'",
     re.compile(r"(ItemValue|ItemScore|DisenchantValue|ItemWorth|Worth)\([^)]*\)\s*or 0")),
    ("GetItemInfo field 'or 0/1'",
     re.compile(r"select\(\d+,\s*(ns\.)?GetItemInfo\([^)]*\)\)\s*or\s*(0|1)\b")),
    ("price field 'or 0'",
     re.compile(r"\.(price|netAH|deValue|marketUnit)\s+or 0")),
    ("'x and f() or 0' (0 when f() returns nil)",
     re.compile(r"\band\s+[\w.:]+\([^)]*\)\s+or\s+0\b")),
]
ZERO_OK = re.compile(r"--\s*zero-ok:\s*\S.*$")


def main():
    findings = []
    for name in sorted(os.listdir(FLAG)):
        if not name.endswith(".lua") or name in SKIP:
            continue
        path = os.path.join(FLAG, name)
        with open(path, encoding="utf-8", errors="replace") as f:
            for lineno, line in enumerate(f, 1):
                line = line.rstrip("\r\n")
                code = line.split("--", 1)[0] if not ZERO_OK.search(line) else None
                if code is None:
                    continue          # annotated with a reason: allowed
                for label, rx in PATTERNS:
                    if rx.search(code):
                        findings.append((name, lineno, label, line.strip()))
                        break
    if findings:
        print("Unknown-treated-as-zero risks (fix them, or end the line with "
              "'-- zero-ok: <why 0 is right here>'):")
        for name, lineno, label, text in findings:
            print(f"  FLAG/{name}:{lineno}: {label}\n      {text}")
        print(f"{len(findings)} finding(s).")
        return 1
    print("check_unknown_zero: OK (no unannotated unknown-as-zero patterns)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
