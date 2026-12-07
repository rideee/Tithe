"""Draws the mouse cursors of Tithe (own, CC BY-SA 4.0).

A forged arrowhead pointer: a dark outline, a faint light rim outside it so it
stays visible on the dark night ground, and a metal fill with a bevel. Variants:
  cursor.png        - bronze, the everyday pointer
  cursor_attack.png - blood red, over an enemy
  cursor_talk.png   - pale gold, over a person, an item or a thing to use

Drawn 4x larger and scaled down for smooth edges. Hot spot: the tip (CURSOR_TIP
in scripts/ui_cursor.gd).

    python tools/make_cursors.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SIZE = 64
SCALE = 4
OUT = Path(__file__).resolve().parent.parent / "assets" / "ui"

# The arrow in the 64 px frame: tip, left edge, notch, tail, right wing.
ARROW = [(4, 3), (4, 49), (15, 39), (24, 58), (32, 54), (23, 36), (39, 35)]
# The bevel: the left half of the arrow, lighter.
BEVEL = [(4, 3), (4, 49), (15, 39), (23, 36)]

VARIANTS = {
    "cursor": ((232, 196, 118), (122, 84, 34)),
    "cursor_attack": ((236, 108, 78), (112, 22, 14)),
    "cursor_talk": ((248, 228, 170), (170, 132, 64)),
}


def scaled(points):
    return [(x * SCALE, y * SCALE) for x, y in points]


def gradient(size, top, bottom):
    image = Image.new("RGBA", size)
    draw = ImageDraw.Draw(image)
    for y in range(size[1]):
        t = y / max(size[1] - 1, 1)
        color = tuple(round(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,)
        draw.line([(0, y), (size[0], y)], fill=color)
    return image


def make(name, top, bottom):
    big = (SIZE * SCALE, SIZE * SCALE)
    canvas = Image.new("RGBA", big, (0, 0, 0, 0))
    # A soft light rim outside, then the black outline.
    rim = Image.new("L", big, 0)
    ImageDraw.Draw(rim).polygon(scaled(ARROW), fill=255)
    glow = rim.filter(ImageFilter.MaxFilter(4 * SCALE + 1)).filter(ImageFilter.GaussianBlur(2.5 * SCALE))
    canvas.paste(Image.new("RGBA", big, (255, 236, 200, 150)), (0, 0), glow)
    outline = rim.filter(ImageFilter.MaxFilter(2 * SCALE + 1))
    canvas.paste(Image.new("RGBA", big, (8, 6, 5, 255)), (0, 0), outline)
    # Metal fill, lighter on the left half, with a dark line down the middle.
    canvas.paste(gradient(big, top, bottom), (0, 0), rim)
    bevel = Image.new("L", big, 0)
    ImageDraw.Draw(bevel).polygon(scaled(BEVEL), fill=70)
    canvas.paste(Image.new("RGBA", big, (255, 255, 255, 255)), (0, 0), Image.composite(bevel, Image.new("L", big, 0), rim))
    draw = ImageDraw.Draw(canvas)
    draw.line(scaled([(5, 5), (22, 36)]), fill=(20, 14, 10, 150), width=SCALE)
    canvas.resize((SIZE, SIZE), Image.LANCZOS).save(OUT / f"{name}.png")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (top, bottom) in VARIANTS.items():
        make(name, top, bottom)
    print("written to", OUT)


if __name__ == "__main__":
    main()
