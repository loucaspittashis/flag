"""Newest released version of each FLAG addon, from git tags on stdin.

    git ls-remote --tags origin | python tools/latest_versions.py
    -> FLAG=1.9.8,TalentCompass=1.3.1

Tags: v* = FLAG, tc-v* = FLAG Talent Compass, fd-v* = FLAG Dungeons & Attunements.
sync.yml puts the result in FLAG_LATEST; sync_trends.py writes it into every
price file, so the addons can say "a newer version is out".
"""
import re
import sys

KEYS = {"v": "FLAG", "tc-v": "TalentCompass", "fd-v": "FLAGDungeons"}
TAG = re.compile(r"refs/tags/(v|tc-v|fd-v)(\d+)\.(\d+)\.(\d+)$")


def latest(lines):
    best = {}
    for line in lines:
        m = TAG.search(line.strip())
        if not m:
            continue
        key = KEYS[m.group(1)]
        ver = tuple(int(x) for x in m.group(2, 3, 4))
        if ver > best.get(key, (0, 0, 0)):
            best[key] = ver
    return ",".join(f"{k}={'.'.join(map(str, v))}" for k, v in sorted(best.items()))


if __name__ == "__main__":
    print(latest(sys.stdin))
