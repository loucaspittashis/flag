"""Give all three addons the same theme files (run after theme_art.py / theme_widgets.py).

    python tools/theme_sync.py

FLAG is the source. Copied into TalentCompass/ and FLAGDungeons/:
  ThemeKit.lua, ThemeData.lua, ThemeWidgets.lua, Media/Themes/<Theme>/* (frame, buttons,
  title plate). Each addon keeps only ITS emblem: FLAG = Coin, Talent Compass = Compass,
  Dungeons = Key.
"""
import os
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "FLAG")
ADDONS = {"FLAG": "Coin", "TalentCompass": "Compass", "FLAGDungeons": "Key"}
FILES = ["ThemeKit.lua", "ThemeData.lua", "ThemeWidgets.lua"]


def main():
    themes = os.path.join(SRC, "Media", "Themes")
    # every emblem as made by theme_widgets.py (kept aside so FLAG can be pruned)
    stash = {}
    for theme in os.listdir(themes):
        for f in os.listdir(os.path.join(themes, theme)):
            if f.startswith("Emblem_"):
                stash[(theme, f)] = open(os.path.join(themes, theme, f), "rb").read()
    for addon, emblem in ADDONS.items():
        dst = os.path.join(ROOT, addon)
        if addon != "FLAG":
            for f in FILES:
                shutil.copyfile(os.path.join(SRC, f), os.path.join(dst, f))
        for theme in os.listdir(themes):
            out = os.path.join(dst, "Media", "Themes", theme)
            os.makedirs(out, exist_ok=True)
            if addon != "FLAG":
                for f in os.listdir(os.path.join(themes, theme)):
                    if not f.startswith("Emblem_"):
                        shutil.copyfile(os.path.join(themes, theme, f), os.path.join(out, f))
            mine = "Emblem_%s.tga" % emblem
            for f in os.listdir(out):           # only this addon's emblem
                if f.startswith("Emblem_") and f != mine:
                    os.remove(os.path.join(out, f))
            data = stash.get((theme, mine))     # (run twice: FLAG no longer has the others - keep what's there)
            if data:
                open(os.path.join(out, mine), "wb").write(data)
        print(addon, "ok")


if __name__ == "__main__":
    main()
