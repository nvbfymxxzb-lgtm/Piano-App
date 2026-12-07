"""Draws the app icon (original, flat): python3 tools/icon/draw_icon.py App/PianoTutor/Assets.xcassets/AppIcon.appiconset/AppIcon.png"""
import sys
from PIL import Image, ImageDraw
S = 4096  # draw large, scale down for smooth edges
img = Image.new("RGB", (S, S))
d = ImageDraw.Draw(img)
# Calm blue, gentle top-to-bottom shade (app accent 40,88,143)
top, bot = (58, 112, 172), (32, 72, 122)
for y in range(S):
    t = y / S
    d.line([(0, y), (S, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(top, bot)))
u = S / 1024
# Keyboard: 5 white keys in a rounded card, lower part of icon
kx0, kx1, ky0, ky1 = 152*u, 872*u, 540*u, 872*u
d.rounded_rectangle([kx0, ky0, kx1, ky1], radius=56*u, fill=(255, 255, 255))
n = 5; w = (kx1 - kx0) / n
gap = 10*u
for i in range(1, n):
    x = kx0 + i * w
    d.rectangle([x - gap/2, ky0, x + gap/2, ky1], fill=(32, 72, 122))
# Black keys between keys 1-2, 2-3, 4-5, hanging from the top edge
bw, bh = w * 0.56, (ky1 - ky0) * 0.58
for i in (1, 2, 4):
    x = kx0 + i * w
    d.rounded_rectangle([x - bw/2, ky0, x + bw/2, ky0 + bh], radius=22*u, fill=(24, 34, 52))
    d.rectangle([x - bw/2, ky0, x + bw/2, ky0 + 40*u], fill=(24, 34, 52))
# Two beamed eighth notes, white, above the keys
W = (255, 255, 255)
def head(cx, cy):
    r1, r2 = 60*u, 44*u
    h = Image.new("L", (S, S)); hd = ImageDraw.Draw(h)
    hd.ellipse([cx - r1, cy - r2, cx + r1, cy + r2], fill=255)
    h = h.rotate(22, center=(cx, cy))
    img.paste(W, mask=h)
stem = 22*u
x1, y1 = 410*u, 420*u
x2, y2 = 630*u, 380*u
head(x1, y1); head(x2, y2)
sx1, sx2 = x1 + 58*u - stem, x2 + 58*u - stem
bt = 60*u
ya, yb = 150*u, 110*u          # beam top at the left of stem 1 and right of stem 2
def beam_y(x): return ya + (yb - ya) * (x - sx1) / (sx2 + stem - sx1)
d.polygon([(sx1, ya), (sx2 + stem, yb), (sx2 + stem, yb + bt), (sx1, ya + bt)], fill=W)
d.rectangle([sx1, beam_y(sx1 + stem) + 4*u, sx1 + stem, y1 - 8*u], fill=W)
d.rectangle([sx2, beam_y(sx2 + stem) + 4*u, sx2 + stem, y2 - 8*u], fill=W)
out = img.resize((1024, 1024), Image.LANCZOS)
out.save(sys.argv[1] if len(sys.argv) > 1 else "AppIcon.png", optimize=True)


