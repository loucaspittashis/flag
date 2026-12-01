"""Section banners for the CurseForge description (original artwork, FLAG
colours: dark navy tile, gold title, a coloured accent bar and icon).
Output: branding/banners/*.png (1000 x 140)."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(__file__).with_name("banners")
OUT.mkdir(exist_ok=True)
FONT_BOLD = "C:/Windows/Fonts/bahnschrift.ttf"
W, H, S = 1000, 140, 3            # drawn 3x bigger, then shrunk = smooth edges
NAVY, NAVY_2 = (20, 24, 36), (30, 36, 54)
GOLD, MUTED = (255, 200, 64), (170, 178, 196)

BANNERS = [
    # file, title, subtitle, accent colour, icon
    ("01-flag", "FLAG", "Farming  -  Leveling  -  Auctions  -  Gear", (255, 200, 64), "coin"),
    ("02-auctions", "SELL SMARTER", "Post to AH, Vendor & DE, price gaps, flips, forecasts", (70, 205, 110), "arrow"),
    ("03-gear", "GEAR UP", "Upgrades for your spec, item compare, AH upgrade finder", (90, 160, 255), "shield"),
    ("04-farming", "FARM & LEVEL", "Best gold per kill near your level, XP bar, quest rewards", (255, 140, 60), "sword"),
    ("05-professions", "PROFESSIONS", "The cheapest route to 300 at your AH's prices", (190, 120, 255), "hammer"),
    ("06-planner", "PLAN & ASK", "Daily briefing, goal planner, Ask FLAG", (255, 200, 64), "star"),
    ("07-start", "GETTING STARTED", "Three steps, two minutes", (70, 205, 110), "play"),
    ("08-faq", "FAQ", "Quick answers", (90, 160, 255), "question"),
    ("09-bags", "FLAG BAGS", "Your bags and bank, sorted by what to do with each item", (255, 115, 200), "star"),
]


def font(size):
    return ImageFont.truetype(FONT_BOLD, size * S)


def icon(d, kind, cx, cy, r, colour):
    """Simple geometric icons (no game art)."""
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=tuple(int(c * 0.35) for c in colour))
    d.ellipse([cx - r + 6 * S, cy - r + 6 * S, cx + r - 6 * S, cy + r - 6 * S], fill=colour)
    k = r * 0.5
    white = (255, 255, 255)
    dark = (30, 30, 40)
    if kind == "coin":
        d.ellipse([cx - k, cy - k, cx + k, cy + k], outline=dark, width=5 * S)
    elif kind == "arrow":
        d.polygon([(cx, cy - k), (cx + k, cy), (cx + k * 0.4, cy), (cx + k * 0.4, cy + k),
                   (cx - k * 0.4, cy + k), (cx - k * 0.4, cy), (cx - k, cy)], fill=white)
    elif kind == "shield":
        d.polygon([(cx - k, cy - k), (cx + k, cy - k), (cx + k, cy), (cx, cy + k * 1.1), (cx - k, cy)], fill=white)
    elif kind == "sword":
        d.polygon([(cx - k * 0.15, cy + k * 0.5), (cx + k * 0.15, cy + k * 0.5), (cx + k * 0.15, cy - k), (cx, cy - k * 1.2),
                   (cx - k * 0.15, cy - k)], fill=white)
        d.rectangle([cx - k * 0.6, cy + k * 0.45, cx + k * 0.6, cy + k * 0.62], fill=white)
        d.rectangle([cx - k * 0.12, cy + k * 0.6, cx + k * 0.12, cy + k], fill=white)
    elif kind == "hammer":
        d.rectangle([cx - k * 0.12, cy - k * 0.3, cx + k * 0.12, cy + k], fill=white)
        d.rectangle([cx - k * 0.75, cy - k * 0.85, cx + k * 0.75, cy - k * 0.3], fill=white)
    elif kind == "star":
        import math
        pts = []
        for i in range(10):
            ang = -math.pi / 2 + i * math.pi / 5
            rr = k if i % 2 == 0 else k * 0.42
            pts.append((cx + rr * math.cos(ang), cy + rr * math.sin(ang)))
        d.polygon(pts, fill=white)
    elif kind == "play":
        d.polygon([(cx - k * 0.5, cy - k * 0.8), (cx + k * 0.85, cy), (cx - k * 0.5, cy + k * 0.8)], fill=white)
    elif kind == "question":
        f = font(44)
        d.text((cx, cy + 2 * S), "?", font=f, fill=white, anchor="mm")


def banner(name, title, subtitle, colour, kind):
    w, h = W * S, H * S
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    # rounded tile with a soft glow behind the icon
    tile = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    td = ImageDraw.Draw(tile)
    td.rounded_rectangle([0, 0, w - 1, h - 1], radius=18 * S, fill=NAVY)
    # soft colour wash from the left, fading out smoothly
    glow = Image.new("RGBA", (w, h), colour + (0,))
    fade = 460 * S
    alpha = Image.linear_gradient("L").rotate(90, expand=True).resize((fade, h))   # 255 at left -> 0 at right
    alpha = alpha.point(lambda v: int((255 - v) * 70 / 255))   # strongest at the left edge
    glow.putalpha(Image.new("L", (w, h), 0))
    glow.paste(Image.merge("RGBA", (*Image.new("RGB", (fade, h), colour).split(), alpha)), (0, 0))
    tile.alpha_composite(glow)
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, w - 1, h - 1], radius=18 * S, fill=255)
    img.paste(tile, (0, 0), mask)
    d = ImageDraw.Draw(img)
    # border + accent bar
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=18 * S, outline=NAVY_2, width=3 * S)
    d.rounded_rectangle([150 * S, h - 22 * S, 330 * S, h - 16 * S], radius=3 * S, fill=colour)
    icon(d, kind, 78 * S, h // 2, 46 * S, colour)
    d.text((150 * S, 30 * S), title, font=font(50 if len(title) < 14 else 44), fill=GOLD)
    d.text((152 * S, 88 * S), subtitle, font=font(21), fill=MUTED)
    img = img.resize((W, H), Image.LANCZOS)
    img.save(OUT / f"{name}.png")


if __name__ == "__main__":
    for b in BANNERS:
        banner(*b)
    print("wrote", len(BANNERS), "banners to", OUT)
