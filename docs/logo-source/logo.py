"""Draws Paceline's logo: media/icon-400.png (CurseForge) and media/Logo.tga (64 px, in game).

Same family as Syncline, Sideline, GearShare and Gatherline: rounded square,
light blue edge, dark inside, light blue mark. Paceline's mark: a stopwatch
with three riders (chevrons) in a line, the ones behind in the slipstream
(fainter).
"""
import math
import os
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(HERE, "..", "..", "media")
S = 4
ACCENT = (79, 195, 247, 255)
DARK = (26, 28, 33, 255)


def mix(a):
    # accent faded towards the dark background
    return tuple(int(DARK[i] + (ACCENT[i] - DARK[i]) * a) for i in range(3)) + (255,)


def chevron(d, x, y, w, h, t, color):
    # ">" with its tip at (x + w, y)
    pts = [(x, y - h), (x + t, y - h), (x + w + t, y), (x + t, y + h), (x, y + h), (x + w, y)]
    d.polygon([(px * S, py * S) for px, py in pts], fill=color)


def draw(size=400):
    img = Image.new("RGBA", (size * S, size * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([10 * S, 10 * S, 390 * S, 390 * S], radius=72 * S, fill=ACCENT)
    d.rounded_rectangle([33 * S, 33 * S, 367 * S, 367 * S], radius=52 * S, fill=DARK)

    # stopwatch: ring, crown on top, a small button at the side
    cx, cy, r, ring = 200, 214, 126, 22
    d.rounded_rectangle([(cx - 26) * S, 58 * S, (cx + 26) * S, 82 * S], radius=6 * S, fill=ACCENT)
    d.rectangle([(cx - 10) * S, 80 * S, (cx + 10) * S, (cy - r + 4) * S], fill=ACCENT)
    a = math.radians(-45)
    bx, by = cx + math.cos(a) * (r + 6), cy + math.sin(a) * (r + 6)
    d.ellipse([(bx - 16) * S, (by - 16) * S, (bx + 16) * S, (by + 16) * S], fill=ACCENT)
    d.ellipse([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], fill=ACCENT)
    d.ellipse([(cx - r + ring) * S, (cy - r + ring) * S, (cx + r - ring) * S, (cy + r - ring) * S], fill=DARK)

    # three riders in a paceline: leader bright, the others in its slipstream
    w, h, t = 34, 40, 24
    for i, alpha in enumerate((0.35, 0.65, 1.0)):
        chevron(d, 112 + i * 52, cy, w, h, t, mix(alpha))

    return img.resize((size, size), Image.LANCZOS)


if __name__ == "__main__":
    big = draw()
    big.save(os.path.join(MEDIA, "icon-400.png"))
    big.resize((64, 64), Image.LANCZOS).save(os.path.join(MEDIA, "Logo.tga"))
    big.resize((128, 128), Image.LANCZOS).save(os.path.join(HERE, "preview-128.png"))
    print("ok")
