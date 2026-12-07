"""Cut a theme frame picture into 9 resizable pieces (+ glow pieces) for the game.

    python tools/theme_art.py            # all themes
    python tools/theme_art.py forsaken   # one theme

Input:  branding/art/src/<theme>.png   (frame on a black background, from Tripo)
Output: FLAG/Media/Themes/<Theme>/*.tga  (32-bit, power-of-two sizes)
        FLAG/ThemeData.lua               (sizes the game needs to put the pieces together)
        branding/art/preview/<theme>.png (how it looks at a small and a wide size)

How a frame is described (source pixels):
  band  = (x0, y0, x1, y1): outer edge of the frame band = where the window's edges are
  inset = how far the corners/band reach INTO the window (corner piece size inside)
  out   = (left, top, right, bottom): decoration reaching OUTSIDE the window (smoke, gems)
  thick = how wide the band itself is (the game puts the band just OUTSIDE the window,
          so it never covers FLAG's own buttons and text)
  fill  = darken the inside (FLAG's text is light, so the inside must be dark)
  scale = how big one source pixel is in game (keeps the band thin)
  glow  = what lights up and pulses: "violet", "gold", "amber"
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "branding", "art", "src")
OUT = os.path.join(ROOT, "FLAG", "Media", "Themes")
PREVIEW = os.path.join(ROOT, "branding", "art", "preview")

THEMES = {
    "forsaken": dict(name="Forsaken", band=(100, 261, 926, 678), inset=62, thick=16,
                     out=(60, 140, 75, 40), scale=0.5, glow="violet", fill=1.0),
    "classic": dict(name="Classic", band=(128, 181, 1063, 681), inset=70, thick=42,
                    out=(28, 28, 28, 28), scale=0.36, glow="gold", fill=0.30),
    "alliance": dict(name="Alliance", band=(100, 136, 1091, 686), inset=72, thick=44,
                     out=(34, 34, 34, 34), scale=0.36, glow="amber", fill=0.80),
}


def pow2(n, cap=512):
    p = 16
    while p < n and p < cap:
        p *= 2
    return p


def with_alpha(rgb, band):
    """Black background -> transparent. Inside the frame stays solid; outside,
    brightness becomes see-through-ness (smoke and glow fade into the game)."""
    a = rgb.astype(np.float32) / 255.0
    lum = a.max(axis=2)
    alpha = np.clip((lum - 0.035) / 0.30, 0, 1)
    h, w = lum.shape
    x0, y0, x1, y1 = band
    alpha[max(0, y0):min(h, y1 + 1), max(0, x0):min(w, x1 + 1)] = 1.0
    # un-darken the see-through parts so smoke keeps its color in game
    safe = np.maximum(alpha, 1e-3)[..., None]
    col = np.where(alpha[..., None] < 1, np.clip(a / safe, 0, 1), a)
    return np.dstack([col, alpha])


def glow_mask(rgba, kind):
    """The parts that light up: violet runes/eyes, gold trim, amber gems."""
    r, g, b, al = [rgba[..., i] for i in range(4)]
    lum = rgba[..., :3].max(axis=2)
    if kind == "violet":
        m = (b > 0.45) & (r > 0.30) & (b > g * 1.5) & (lum > 0.5)
    elif kind == "gold":
        m = (r > 0.75) & (g > 0.55) & (b < 0.55) & (lum > 0.8)
    else:  # amber
        m = (r > 0.85) & (g > 0.45) & (b < 0.45)
    m = m & (al > 0.5)
    img = Image.fromarray((m * 255).astype(np.uint8), "L")
    soft = img.filter(ImageFilter.GaussianBlur(3))
    glow = np.maximum(np.asarray(img, np.float32), np.asarray(soft, np.float32) * 2.2) / 255.0
    glow = np.clip(glow, 0, 1)
    col = rgba[..., :3]
    return np.dstack([col * glow[..., None] + (1 - glow[..., None]) * col.mean(axis=2, keepdims=True) * 0, glow])


def save_tga(arr, path, size):
    img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), "RGBA")
    img = img.resize(size, Image.LANCZOS)
    img.save(path, compression="tga_rle")


def cut(theme):
    t = THEMES[theme]
    rgb = np.asarray(Image.open(os.path.join(SRC, theme + ".png")).convert("RGB"))
    h, w, _ = rgb.shape
    rgba = with_alpha(rgb, t["band"])
    glow = glow_mask(rgba, t["glow"])
    x0, y0, x1, y1 = t["band"]
    if t["fill"] < 1:   # darken the inside of the frame (leave the band itself alone)
        k = t["thick"]
        rgba[y0 + k:y1 + 1 - k, x0 + k:x1 + 1 - k, :3] *= t["fill"]
    c = t["inset"]
    oL, oT, oR, oB = t["out"]
    # crop box = band + outside reach (clamped to the picture)
    X0, Y0, X1, Y1 = max(0, x0 - oL), max(0, y0 - oT), min(w, x1 + oR + 1), min(h, y1 + oB + 1)
    oL, oT, oR, oB = x0 - X0, y0 - Y0, X1 - 1 - x1, Y1 - 1 - y1
    xs = [X0, x0 + c, x1 + 1 - c, X1]   # column cuts
    ys = [Y0, y0 + c, y1 + 1 - c, Y1]   # row cuts
    names = [["TL", "T", "TR"], ["L", "C", "R"], ["BL", "B", "BR"]]
    out_dir = os.path.join(OUT, t["name"])
    os.makedirs(out_dir, exist_ok=True)
    pieces = {}
    for j in range(3):
        for i in range(3):
            n = names[j][i]
            box = (slice(ys[j], ys[j + 1]), slice(xs[i], xs[i + 1]))
            pw, ph = xs[i + 1] - xs[i], ys[j + 1] - ys[j]
            # store at ~1.5x the size it's shown in game (sharp, but small files);
            # the middle is a soft surface, 256 is plenty
            k = t["scale"] * 1.5
            cap = 256 if n == "C" else 512
            size = (pow2(min(pw, round(pw * k)), cap), pow2(min(ph, round(ph * k)), cap))
            save_tga(rgba[box], os.path.join(out_dir, n + ".tga"), size)
            if n != "C":
                save_tga(glow[box], os.path.join(out_dir, n + "_glow.tga"), size)
            pieces[n] = (pw, ph)
    return dict(name=t["name"], scale=t["scale"], inset=c, thick=t["thick"], out=(oL, oT, oR, oB),
                pieces=pieces, rgba=rgba, glow=glow, box=(X0, Y0, X1, Y1), xs=xs, ys=ys)


def preview(theme, info, sizes=((420, 300), (900, 420))):
    """Put the pieces back together at two window sizes, like the game will."""
    s = info["scale"]
    oL, oT, oR, oB = info["out"]
    c = info["inset"]
    rgba, xs, ys = info["rgba"], info["xs"], info["ys"]
    canv = []
    for W, H in sizes:
        pad = 60
        img = Image.new("RGBA", (W + 2 * pad, H + 2 * pad), (40, 44, 52, 255))
        ox, oy = pad, pad
        colw = [round((oL + c) * s), W - round(2 * c * s), round((oR + c) * s)]
        rowh = [round((oT + c) * s), H - round(2 * c * s), round((oB + c) * s)]
        px = [ox - round(oL * s), ox + round(c * s), ox + W - round(c * s)]
        py = [oy - round(oT * s), oy + round(c * s), oy + H - round(c * s)]
        for j in range(3):
            for i in range(3):
                part = rgba[ys[j]:ys[j + 1], xs[i]:xs[i + 1]]
                pi = Image.fromarray((part * 255).astype(np.uint8), "RGBA").resize((max(1, colw[i]), max(1, rowh[j])), Image.LANCZOS)
                img.alpha_composite(pi, (px[i], py[j]))
        canv.append(img)
    full = Image.new("RGBA", (sum(i.width for i in canv) + 20, max(i.height for i in canv)), (20, 20, 24, 255))
    x = 0
    for i in canv:
        full.alpha_composite(i, (x, 0))
        x += i.width + 20
    os.makedirs(PREVIEW, exist_ok=True)
    full.convert("RGB").save(os.path.join(PREVIEW, theme + ".png"))


def write_lua(infos):
    lines = [
        "-- ThemeData.lua - GENERATED by tools/theme_art.py, do not edit by hand.",
        "-- Sizes (source pixels) of each theme's 9 frame pieces; Theme.lua builds the frames.",
        "local _, ns = ...",
        "ns.ThemeData = {",
    ]
    for key, inf in infos.items():
        oL, oT, oR, oB = inf["out"]
        lines.append('    %s = { name = "%s", scale = %.3f, inset = %d, thick = %d, out = { %d, %d, %d, %d }, pieces = {'
                     % (key, inf["name"], inf["scale"], inf["inset"], inf["thick"], oL, oT, oR, oB))
        for n, (pw, ph) in inf["pieces"].items():
            lines.append("        %s = { %d, %d }," % (n, pw, ph))
        lines.append("    } },")
    lines.append("}")
    with open(os.path.join(ROOT, "FLAG", "ThemeData.lua"), "w", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


def main():
    want = sys.argv[1:] or list(THEMES)
    infos = {}
    for theme in THEMES:  # always regenerate the Lua for every theme
        info = cut(theme) if theme in want else cut(theme)
        preview(theme, info)
        infos[theme] = info
        print(theme, "->", {k: v for k, v in info["pieces"].items()})
    write_lua(infos)


if __name__ == "__main__":
    main()
