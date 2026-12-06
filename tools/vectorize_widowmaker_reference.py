"""Reference-matched Widowmaker contours, traced from the supplied illustration.

Coordinates are source-image pixels. Separate blade polygons preserve the real
open spaces instead of treating the nearly-white cutting edges as background.
"""
from pathlib import Path
import json
import math
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.path import Path as MplPath
from scipy.spatial import Delaunay
from PIL import Image

root = Path(__file__).resolve().parent.parent
source = Image.open(root / 'tools/model_sources/Widowmaker_reference.png')

# Clockwise silhouettes: left/top crescent, right crescent, central spear and
# the small lower langet. No invented bridge joins the two crescent tips.
polygons = [
    [(403,12),(379,13),(350,18),(322,28),(297,40),(274,53),(253,69),
     (237,82),(231,86),(231,94),(240,92),(250,87),(252,99),(246,116),
     (233,132),(215,143),(198,148),(181,150),(199,153),(218,151),
     (236,144),(248,134),(257,120),(263,119),(267,130),(273,128),
     (282,120),(284,113),(278,106),(278,100),(294,96),(308,92),
     (322,83),(323,76),(316,68),(313,59),(318,48),(333,38),(353,29),
     (377,20)],
    [(454,64),(454,87),(451,112),(445,139),(434,164),(419,187),
     (400,208),(379,226),(355,244),(334,260),(317,277),(315,267),
     (317,248),(324,229),(334,217),(334,208),(329,210),(320,218),
     (320,207),(325,190),(337,177),(351,169),(365,167),(367,180),
     (374,191),(382,193),(389,186),(392,175),(390,164),(398,166),(409,169),(410,162),
     (403,152),(391,142),(381,135),(375,137),(384,133),(396,134),
     (410,126),(425,108),(438,87)],
    [(382,84),(369,103),(355,121),(337,139),(317,154),(302,169),
     (294,188),(281,202),(271,204),(266,194),(269,177),(259,180),
     (248,178),(257,167),(273,153),(282,143),(283,132),(291,124),
     (308,120),(328,112),(349,103)],
    # Forged structural roots overlap both the blades and the central socket.
    # They follow the dark arms in the source instead of bridging the lower tips.
    [(292,96),(305,101),(300,117),(291,136),(282,155),(279,178),
     (273,198),(264,207),(255,199),(257,182),(265,157),(277,132),
     (284,114)],
    [(263,190),(276,174),(299,159),(326,147),(353,141),(380,134),
     (396,134),(401,141),(391,148),(365,153),(339,162),(311,177),
     (288,194),(276,207),(266,204)],
    [(215,185),(225,181),(239,177),(253,178),(265,185),(274,198),
     (281,210),(284,225),(281,246),(275,237),(273,224),(264,216),
     (253,218),(242,226),(235,238),(229,226),(226,209),(220,198)]
]

def ellipse(cx, cy, rx, ry, angle):
    a = math.radians(angle)
    result = []
    for i in range(96):
        t = math.tau * i / 96
        x, y = rx * math.cos(t), ry * math.sin(t)
        result.append((cx + x * math.cos(a) - y * math.sin(a),
                       cy + x * math.sin(a) + y * math.cos(a)))
    return result

holes = [
    ellipse(282, 90, 12, 5.7, -24),
    ellipse(300, 68, 6.7, 3.5, -28),
    ellipse(315, 52, 3.8, 2.4, -35),
    ellipse(321, 41, 2.7, 1.8, -35),
    ellipse(379, 176, 5.5, 11.5, 8),
    ellipse(403, 158, 3.1, 6.0, 15),
    ellipse(416, 151, 2.0, 4.2, 17),
]
def smooth_outline(poly):
    """Spline every blade arc between deliberately preserved sharp corners."""
    from scipy.interpolate import splprep, splev
    source_points = [np.asarray(point, dtype=float) for point in poly]
    corners = []
    for i, point in enumerate(source_points):
        left = source_points[(i - 1) % len(source_points)] - point
        right = source_points[(i + 1) % len(source_points)] - point
        cosine = np.dot(left, right) / max(np.linalg.norm(left) * np.linalg.norm(right), 1e-8)
        if cosine > 0.50:  # retain tips and notches below roughly 60 degrees
            corners.append(i)
    if len(corners) < 2:
        return poly
    refined = []
    for index, start in enumerate(corners):
        end = corners[(index + 1) % len(corners)]
        indices = []
        cursor = start
        while True:
            indices.append(cursor)
            if cursor == end:
                break
            cursor = (cursor + 1) % len(source_points)
        segment = np.asarray([source_points[i] for i in indices])
        if len(segment) < 4:
            refined.extend(segment[:-1].tolist())
            continue
        lengths = np.linalg.norm(np.diff(segment, axis=0), axis=1)
        samples = max(12, int(lengths.sum() * 1.5))
        tck, _ = splprep([segment[:, 0], segment[:, 1]], s=len(segment) * 0.08, k=3)
        curve = np.asarray(splev(np.linspace(0, 1, samples, endpoint=False), tck)).T
        refined.extend(curve.tolist())
    return refined

polygons = [smooth_outline(poly) for poly in polygons]
paths = [MplPath(np.asarray(poly)) for poly in polygons]
hole_paths = [MplPath(np.asarray(hole)) for hole in holes]

def inside(coords):
    coords = np.atleast_2d(coords)
    result = np.any([path.contains_points(coords) for path in paths], axis=0)
    result &= ~np.any([path.contains_points(coords) for path in hole_paths], axis=0)
    return result

boundary = np.asarray([point for poly in polygons + holes for point in poly])
grid = np.asarray([[x, y] for x in np.arange(180, 458, 2.5)
                   for y in np.arange(8, 280, 2.5) if inside((x, y))])
points = np.vstack((boundary, grid))
triangles = Delaunay(points).simplices
tri = points[triangles]
valid = inside(tri.mean(axis=1))
for a, b in ((0, 1), (1, 2), (2, 0)):
    valid &= inside((tri[:, a] + tri[:, b]) * 0.5)
triangles = triangles[valid]

(root / 'tools/model_sources/Widowmaker_trace.json').write_text(json.dumps({
    'polygons': polygons, 'outer': polygons[0], 'holes': holes,
    'points': points.tolist(), 'triangles': triangles.tolist()
}), encoding='utf-8')

fig, ax = plt.subplots(figsize=(8, 8))
ax.imshow(source, alpha=0.60)
for poly in polygons:
    p = np.asarray(poly + [poly[0]])
    ax.plot(p[:, 0], p[:, 1], 'r-', linewidth=0.9)
for hole in holes:
    p = np.asarray(hole + [hole[0]])
    ax.plot(p[:, 0], p[:, 1], 'b-', linewidth=0.8)
ax.set_xlim(165, 460)
ax.set_ylim(280, 0)
ax.set_aspect('equal')
fig.savefig(root / 'tools/model_sources/Widowmaker_contours.png', dpi=150)
plt.close(fig)
print('TRACED', len(polygons), 'connected forms,', len(holes), 'holes and', len(triangles), 'triangles')
