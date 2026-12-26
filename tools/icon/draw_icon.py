"""Draws the app icon (original, flat; UX plan 8.6): python3 tools/icon/draw_icon.py App/PianoTutor/Assets.xcassets/AppIcon.appiconset/AppIcon.png

The idea the song covers use: a tune's notes rising over the keys. Dark notes on bright green
(the owner's choice, 26 December 2026: easy to tell from the yellow icon before it, so the Home Screen shows which version is on it). The keys run off the bottom edge, as on the welcome screen. No text, no transparency (the iPad rounds the corners itself).
"""
import sys
from PIL import Image, ImageDraw

S = 4096  # draw large, scale down for smooth edges
u = S / 1024
img = Image.new("RGB", (S, S))
d = ImageDraw.Draw(img)

# A bright green, a little deeper towards the bottom so that the white keys stand out from it.
top, bot = (86, 240, 72), (18, 200, 48)
for y in range(S):
    t = y / S
    d.line([(0, y), (S, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(top, bot)))

# Five white keys from x 96 to 928, from y 600 off the bottom edge, with the black keys between 1-2, 2-3 and 4-5.
kx0, kx1, ky0 = 96 * u, 928 * u, 600 * u
n = 5
w = (kx1 - kx0) / n
gap = 14 * u
for i in range(n):
    x0 = kx0 + i * w + gap / 2
    d.rounded_rectangle([x0, ky0, x0 + w - gap, S + 80 * u], radius=34 * u, fill=(255, 255, 255))
bw, bh = w * 0.56, 230 * u
for i in (1, 2, 4):
    x = kx0 + i * w
    d.rounded_rectangle([x - bw / 2, ky0 - 30 * u, x + bw / 2, ky0 + bh], radius=26 * u, fill=(24, 34, 52))

# The tune: four dark notes rising left to right, stems up, their heads joined by a thin line (as on the covers).
NOTE = (24, 34, 52)  # as the black keys
LINE = (48, 134, 58)  # the same, half over the green
notes = [(236, 486), (408, 416), (580, 346), (752, 276)]
d.line([(x * u, y * u) for x, y in notes], fill=LINE, width=round(12 * u), joint="curve")
for x, y in notes:
    d.rectangle([(x + 52) * u, (y - 196) * u, (x + 70) * u, (y - 6) * u], fill=NOTE)


def head(cx, cy):
    """A note head: an ellipse tilted up to the right, as printed notes are."""
    r1, r2 = 66 * u, 48 * u
    mask = Image.new("L", (S, S))
    ImageDraw.Draw(mask).ellipse([cx - r1, cy - r2, cx + r1, cy + r2], fill=255)
    mask = mask.rotate(20, center=(cx, cy))
    img.paste(NOTE, mask=mask)


for x, y in notes:
    head(x * u, y * u)

out = img.resize((1024, 1024), Image.LANCZOS)
out.save(sys.argv[1] if len(sys.argv) > 1 else "AppIcon.png", optimize=True)
