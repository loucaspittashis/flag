"""Draw the Bagwise logo (original artwork): a gold coin bag with a green
"up" arrow on a dark rounded tile. Output: branding/bagwise-logo.png (400x400)."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

S = 4                      # draw 4x bigger, then shrink = smooth edges
W = 400 * S
img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
d = ImageDraw.Draw(img)

# background tile: dark navy with a soft radial glow
tile = Image.new("RGBA", (W, W), (0, 0, 0, 0))
td = ImageDraw.Draw(tile)
td.rounded_rectangle([0, 0, W - 1, W - 1], radius=70 * S, fill=(20, 24, 36, 255))
glow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
ImageDraw.Draw(glow).ellipse([60 * S, 70 * S, 340 * S, 350 * S], fill=(255, 190, 70, 70))
glow = glow.filter(ImageFilter.GaussianBlur(45 * S))
tile.alpha_composite(glow)
mask = Image.new("L", (W, W), 0)
ImageDraw.Draw(mask).rounded_rectangle([0, 0, W - 1, W - 1], radius=70 * S, fill=255)
img.paste(tile, (0, 0), mask)
d = ImageDraw.Draw(img)

GOLD, GOLD_DARK, GOLD_LIGHT = (240, 178, 50), (176, 112, 24), (255, 226, 130)
GREEN, GREEN_DARK = (70, 205, 110), (30, 120, 60)

# bag body
d.ellipse([88 * S, 150 * S, 312 * S, 365 * S], fill=GOLD_DARK)
d.ellipse([95 * S, 152 * S, 305 * S, 355 * S], fill=GOLD)
hl = Image.new("RGBA", (W, W), (0, 0, 0, 0))
ImageDraw.Draw(hl).ellipse([118 * S, 180 * S, 178 * S, 240 * S], fill=GOLD_LIGHT + (85,))
img.alpha_composite(hl.filter(ImageFilter.GaussianBlur(18 * S)))
d = ImageDraw.Draw(img)
# neck + tie
d.polygon([(150 * S, 160 * S), (250 * S, 160 * S), (232 * S, 120 * S), (168 * S, 120 * S)], fill=GOLD_DARK)
d.rounded_rectangle([140 * S, 148 * S, 260 * S, 172 * S], radius=10 * S, fill=(120, 72, 16))
# top flaps
d.polygon([(168 * S, 122 * S), (140 * S, 70 * S), (182 * S, 95 * S), (200 * S, 60 * S),
           (218 * S, 95 * S), (260 * S, 70 * S), (232 * S, 122 * S)], fill=GOLD)
# coin mark on the bag: a round "coin" with a B
d.ellipse([160 * S, 220 * S, 240 * S, 300 * S], fill=GOLD_DARK)
d.ellipse([167 * S, 227 * S, 233 * S, 293 * S], fill=GOLD_LIGHT)
# simple geometric B (no font needed)
bx, by = 186 * S, 238 * S
d.rectangle([bx, by, bx + 9 * S, by + 44 * S], fill=GOLD_DARK)
d.rounded_rectangle([bx, by, bx + 30 * S, by + 22 * S], radius=10 * S, outline=GOLD_DARK, width=8 * S)
d.rounded_rectangle([bx, by + 20 * S, bx + 33 * S, by + 44 * S], radius=11 * S, outline=GOLD_DARK, width=8 * S)

# green "up" arrow at the top-right (profit / upgrade)
ax, ay = 300 * S, 95 * S
shadow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
ImageDraw.Draw(shadow).ellipse([ax - 62 * S, ay - 62 * S, ax + 62 * S, ay + 62 * S], fill=(0, 0, 0, 110))
img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(10 * S)))
d = ImageDraw.Draw(img)
d.ellipse([ax - 56 * S, ay - 56 * S, ax + 56 * S, ay + 56 * S], fill=GREEN_DARK)
d.ellipse([ax - 50 * S, ay - 50 * S, ax + 50 * S, ay + 50 * S], fill=GREEN)
d.polygon([(ax, ay - 34 * S), (ax + 30 * S, ay + 2 * S), (ax + 12 * S, ay + 2 * S), (ax + 12 * S, ay + 32 * S),
           (ax - 12 * S, ay + 32 * S), (ax - 12 * S, ay + 2 * S), (ax - 30 * S, ay + 2 * S)], fill=(255, 255, 255))

out = Path(__file__).with_name("bagwise-logo.png")
img.resize((400, 400), Image.LANCZOS).save(out)
print("saved", out)
