"""Turns the rendered intro boards into painted pictures in assets/intro.

Usage:
  godot --path . res://tools/make_intro.tscn -- <folder>
  python tools/paint_intro.py <folder>

The first line renders intro_1.png .. intro_5.png from the game's own models
(tools/make_intro.gd); this script paints them over and writes
assets/intro/intro_N.jpg.

The painting: a Kuwahara filter twice, softened a little (each pixel takes the colour of the
calmest of the four squares around it, so flat areas turn into strokes while
edges stay sharp), dark outlines where the brightness jumps, a canvas weave,
muted and warmed colours and a vignette. Needs numpy and Pillow.
"""

import pathlib
import sys

import numpy as np
from PIL import Image

OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "intro"
SIZE = (1920, 1080)
RNG = np.random.default_rng(11)


def box_sum(table, top, left, size, height, width):
    """Sums of size x size squares starting at (top + y, left + x), from an
    integral image padded with one zero row and column."""
    pad = size
    t = table
    y0 = np.arange(height)[:, None] + top + pad + 1
    x0 = np.arange(width)[None, :] + left + pad + 1
    return t[y0 + size, x0 + size] - t[y0, x0 + size] - t[y0 + size, x0] + t[y0, x0]


def integral(channel, pad):
    padded = np.pad(channel, pad + 1, mode="edge")
    table = padded.cumsum(0).cumsum(1)
    return np.pad(table, ((1, 0), (1, 0)))


def kuwahara(image, radius):
    height, width, _ = image.shape
    size = radius + 1
    light = image @ np.array([0.3, 0.59, 0.11])
    area = size * size
    best_var = np.full((height, width), np.inf)
    result = np.zeros_like(image)
    tables = [integral(image[:, :, c], size) for c in range(3)]
    light_table = integral(light, size)
    square_table = integral(light * light, size)
    for top, left in [(-radius, -radius), (-radius, 0), (0, -radius), (0, 0)]:
        mean_light = box_sum(light_table, top, left, size, height, width) / area
        var = box_sum(square_table, top, left, size, height, width) / area - mean_light ** 2
        better = var < best_var
        best_var = np.where(better, var, best_var)
        for c in range(3):
            mean = box_sum(tables[c], top, left, size, height, width) / area
            result[:, :, c] = np.where(better, mean, result[:, :, c])
    return result


def blur(channel, radius):
    size = 2 * radius + 1
    table = integral(channel, size)
    h, w = channel.shape
    return box_sum(table, -radius, -radius, size, h, w) / (size * size)


def outlines(image):
    light = image @ np.array([0.3, 0.59, 0.11])
    soft = blur(light, 1)
    dy = np.abs(np.diff(soft, axis=0, prepend=soft[:1]))
    dx = np.abs(np.diff(soft, axis=1, prepend=soft[:, :1]))
    edge = np.clip((dx + dy - 0.03) * 6.0, 0.0, 1.0)
    return 1.0 - edge[:, :, None] * 0.35


def canvas(height, width):
    # A weave of fine threads plus slow blotches of uneven paint.
    y, x = np.mgrid[0:height, 0:width]
    weave = 0.5 + 0.25 * np.sin(x * 1.9) * np.sin(y * 1.7) + 0.25 * np.sin((x + y) * 0.6)
    blotch = blur(RNG.standard_normal((height, width)), 24)
    blotch = blotch / np.abs(blotch).max()
    grain = RNG.standard_normal((height, width)) * 0.5
    return 1.0 + (weave - 0.5) * 0.03 + blotch * 0.06 + grain * 0.02


def grade(image):
    light = (image @ np.array([0.3, 0.59, 0.11]))[:, :, None]
    image = light + (image - light) * 0.82
    image = image * np.array([1.04, 1.0, 0.92]) + np.array([0.025, 0.018, 0.01])
    return image


def vignette(height, width):
    y, x = np.mgrid[0:height, 0:width]
    dist = np.hypot((x - width / 2) / (width / 2), (y - height / 2) / (height / 2))
    return (1.0 - np.clip(dist - 0.55, 0, 1) ** 1.6 * 0.6)[:, :, None]


def paint(path):
    image = np.asarray(Image.open(path).convert("RGB").resize(SIZE, Image.LANCZOS), dtype=float) / 255.0
    image = kuwahara(image, 6)
    image = kuwahara(image, 3)
    # Round off the square corners the filter leaves.
    image = np.stack([blur(image[:, :, c], 1) for c in range(3)], 2) * 0.6 + image * 0.4
    image *= outlines(image)
    image = grade(image)
    height, width, _ = image.shape
    image *= canvas(height, width)[:, :, None]
    image *= vignette(height, width)
    return Image.fromarray((np.clip(image, 0, 1) * 255).astype(np.uint8))


if len(sys.argv) < 2:
    sys.exit(__doc__)
OUT.mkdir(parents=True, exist_ok=True)
for index in range(1, 6):
    source = pathlib.Path(sys.argv[1]) / ("intro_%d.png" % index)
    target = OUT / ("intro_%d.jpg" % index)
    paint(source).save(target, quality=88)
    print(target.name)
