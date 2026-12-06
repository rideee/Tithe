"""Refined Tithe Taker: detailed geometry and glTF-safe PBR texture maps.

Grip at origin; blade +Z in Blender / +Y in Godot. Replaces only TitheTaker.glb.
Run: blender.exe -b --factory-startup -P tools/refine_tithe_taker.py
"""
import bpy
import math
import os
import random
import numpy as np
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "props")
TEX = os.path.join(OUT, "textures")
SOURCES = os.path.join(ROOT, "tools", "model_sources")
os.makedirs(TEX, exist_ok=True)
os.makedirs(SOURCES, exist_ok=True)
random.seed(7)

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
for mat in list(bpy.data.materials):
    bpy.data.materials.remove(mat)


def noise(n, cells, rng):
    grid = rng.random((cells + 1, cells + 1)).astype(np.float32)
    coords = np.linspace(0, cells - 0.001, n)
    lo = coords.astype(np.int32)
    f = coords - lo
    f = f * f * (3 - 2 * f)
    a = grid[lo[:, None], lo[None, :]]
    b = grid[lo[:, None] + 1, lo[None, :]]
    c = grid[lo[:, None], lo[None, :] + 1]
    d = grid[lo[:, None] + 1, lo[None, :] + 1]
    return (a * (1 - f[None, :]) + b * f[None, :]) * (1 - f[:, None]) + (c * (1 - f[None, :]) + d * f[None, :]) * f[:, None]


def save_map(name, rgb, noncolor=False):
    h, w = rgb.shape[:2]
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgb = np.clip(rgb, 0, 1)
    if not noncolor:
        # The colours above are linear, but the pixels of an 8-bit sRGB image
        # are stored as given: encode them, or the game shows them far too dark.
        rgb = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(rgb, 1 / 2.4) - 0.055)
    rgba[:, :, :3] = rgb
    image = bpy.data.images.new(name, width=w, height=h, alpha=True)
    image.colorspace_settings.name = "Non-Color" if noncolor else "sRGB"
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = os.path.join(TEX, name + ".png")
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image


def pbr(stem, albedo, height, rough, metallic):
    n = height.shape[0]
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.75
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.75
    normal = np.stack((-dx, -dy, np.ones_like(height)), axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    maps = {
        "Albedo": save_map(stem + "_Albedo", albedo),
        "Normal": save_map(stem + "_Normal", normal * 0.5 + 0.5, True),
        "Roughness": save_map(stem + "_Roughness", np.repeat(rough[:, :, None], 3, 2), True),
    }
    mat = bpy.data.materials.new(stem)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    for suffix, socket in (("Albedo", "Base Color"), ("Roughness", "Roughness")):
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = maps[suffix]
        links.new(tex.outputs["Color"], bsdf.inputs[socket])
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = maps["Normal"]
    normal_node = nodes.new("ShaderNodeNormalMap")
    normal_node.inputs["Strength"].default_value = 0.38
    links.new(tex.outputs["Color"], normal_node.inputs["Color"])
    links.new(normal_node.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_materials():
    n, rng = 1024, np.random.default_rng(712)
    broad, fine = noise(n, 12, rng), noise(n, 190, rng)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    scratch = np.clip((np.sin(x * 151 + y * 39 + broad * 2) - 0.975) * 32, 0, 1)
    steel_height = fine * 0.035 - scratch * 0.08
    steel_albedo = np.array([0.115, 0.145, 0.185])[None, None, :] * (0.82 + broad[:, :, None] * 0.30)
    steel_albedo += scratch[:, :, None] * 0.055
    steel = pbr("TitheTaker_BluedSteel", steel_albedo, steel_height, 0.29 + fine * 0.20 + scratch * 0.16, 0.94)
    edge_albedo = np.array([0.48, 0.54, 0.62])[None, None, :] * (0.93 + fine[:, :, None] * 0.12)
    edge = pbr("TitheTaker_HonedSteel", edge_albedo, steel_height, 0.19 + fine * 0.12, 1.0)
    gold_albedo = np.array([0.68, 0.405, 0.105])[None, None, :] * (0.76 + broad[:, :, None] * 0.38)
    gold_albedo += scratch[:, :, None] * np.array([0.018, 0.014, 0.007])
    gold = pbr("TitheTaker_AntiqueGold", gold_albedo, fine * 0.045 - scratch * 0.055, 0.28 + broad * 0.22 + scratch * 0.18, 0.93)
    dark_gold = pbr("TitheTaker_RecessedGold", gold_albedo * 0.46, fine * 0.045 - scratch * 0.055, 0.45 + broad * 0.20, 0.86)
    grain = noise(n, 80, rng)
    pores = rng.random((n, n)).astype(np.float32)
    leather_albedo = np.array([0.16, 0.018, 0.012])[None, None, :] * (0.72 + grain[:, :, None] * 0.48)
    leather = pbr("TitheTaker_OxbloodLeather", leather_albedo, grain * 0.12 + pores * 0.025, 0.65 + grain * 0.22, 0.0)
    return steel, edge, gold, dark_gold, leather


STEEL, EDGE, GOLD, DARK_GOLD, LEATHER = make_materials()


def simple(name, color, metallic=0, roughness=0.6, emission=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*color, 1)
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat


GLOW = simple("TitheTaker_EmberInlay", (0.72, 0.25, 0.025), 0.35, 0.42, 0.75)
BLACK = simple("TitheTaker_Engraving", (0.018, 0.012, 0.008), 0.45, 0.65)
LEATHER_SEAM = simple("TitheTaker_LeatherSeam", (0.022, 0.004, 0.003), 0.0, 0.88)


def uv(ob):
    mesh = ob.data
    layer = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        axis = max(range(3), key=lambda i: abs(poly.normal[i]))
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            if axis == 1:
                layer.data[li].uv = (co.x * 7 + 0.5, co.z * 2)
            elif axis == 2:
                layer.data[li].uv = (co.x * 12 + 0.5, co.y * 12 + 0.5)
            else:
                layer.data[li].uv = (co.y * 12 + 0.5, co.z * 3)


def finish(ob, mat, bevel=0, smooth=False):
    ob.data.materials.append(mat)
    uv(ob)
    if smooth:
        for poly in ob.data.polygons:
            poly.use_smooth = True
    if bevel:
        mod = ob.modifiers.new("Hand-finished edges", "BEVEL")
        mod.width, mod.segments = bevel, 3
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return ob


def box(name, loc, dims, mat, bevel=0.001):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    ob = bpy.context.object
    ob.name = name
    ob.scale = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(ob, mat, bevel)


def cylinder(name, loc, radius, depth, mat, vertices=64, rotation=(0, 0, 0), bevel=0.0008):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rotation)
    ob = bpy.context.object
    ob.name = name
    return finish(ob, mat, bevel, True)


def torus(name, loc, major, minor, mat, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=64, minor_segments=10, location=loc, rotation=rotation)
    ob = bpy.context.object
    ob.name = name
    return finish(ob, mat, 0, True)


def curve(name, points, radius, mat):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.bevel_depth = radius
    data.bevel_resolution = 3
    spline = data.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for p, co in zip(spline.points, points):
        p.co = (*co, 1)
    ob = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.convert(target="MESH")
    uv(bpy.context.object)
    return bpy.context.object


# A dense, crisp diamond-section blade with a genuinely recessed fuller.
def section(w, t, g):
    return [(-w, 0), (-w * 0.76, t), (-g, t * 0.94), (-g, t * 0.44),
            (g, t * 0.44), (g, t * 0.94), (w * 0.76, t), (w, 0),
            (w * 0.76, -t), (g, -t * 0.94), (g, -t * 0.44), (-g, -t * 0.44),
            (-g, -t * 0.94), (-w * 0.76, -t)]


stations = []
for i in range(25):
    z = 0.025 + i * (0.955 / 24)
    if z < 0.14:
        w = 0.058 + z * 0.025
    elif z < 0.64:
        w = 0.0615 - (z - 0.14) * 0.020
    else:
        w = 0.0515 * max(0, (0.98 - z) / 0.34) ** 0.82
    t = max(0.00015, 0.0115 * (1 - max(0, z - 0.60) / 0.40))
    stations.append((z, max(w, 0.0001), t))
verts, faces = [], []
for z, w, t in stations:
    for x, d in section(w, t, min(0.012, w * 0.48)):
        verts.append((x, d, z))
n = 14
for s in range(len(stations) - 1):
    for i in range(n):
        a, b = s * n + i, s * n + (i + 1) % n
        faces.append((a, b, b + n, a + n))
faces.append(tuple(range(n - 1, -1, -1)))
mesh = bpy.data.meshes.new("ForgedBlade")
mesh.from_pydata(verts, [], faces)
mesh.update()
blade = bpy.data.objects.new("Blade", mesh)
bpy.context.collection.objects.link(blade)
blade.data.materials.append(STEEL)
blade.data.materials.append(EDGE)
uv(blade)
for poly in blade.data.polygons:
    if poly.index < (len(stations) - 1) * n and poly.index % n in (0, 6, 7, 13):
        poly.material_index = 1

# Restrained ember inlay, interrupted by the riveted tribute coins.
for side in (1, -1):
    for low, high in ((0.075, 0.145), (0.195, 0.265), (0.315, 0.385), (0.435, 0.505), (0.555, 0.625), (0.675, 0.78)):
        box("Recessed ember inlay", (0, side * 0.0051, (low + high) / 2), (0.0032, 0.0008, high - low), GLOW, 0.0003)

# Coins have raised rims, embossed crosses and small minted dots on both faces.
for i, z in enumerate((0.17, 0.29, 0.41, 0.53, 0.65)):
    x = random.uniform(-0.002, 0.002)
    cylinder("Tribute coin %d" % i, (x, 0, z), 0.0175, 0.027, GOLD, rotation=(math.pi / 2, 0, 0), bevel=0.0007)
    for side in (-1, 1):
        torus("Coin milled rim", (x, side * 0.0137, z), 0.0145, 0.00075, DARK_GOLD, (math.pi / 2, 0, 0))
        box("Coin cross vertical", (x, side * 0.0140, z), (0.0023, 0.0008, 0.018), DARK_GOLD, 0.00035)
        box("Coin cross horizontal", (x, side * 0.0142, z + 0.002), (0.013, 0.0008, 0.0023), DARK_GOLD, 0.00035)
        for a in range(0, 360, 60):
            angle = math.radians(a)
            cylinder("Minted dot", (x + math.cos(angle) * 0.0112, side * 0.0142, z + math.sin(angle) * 0.0112), 0.00065, 0.0007, GOLD, 12, (math.pi / 2, 0, 0), 0.00015)


def guard_arm(sign):
    points = [(0.026, 0.012, 0.025, 0.017), (0.070, -0.002, 0.021, 0.015),
              (0.116, -0.025, 0.017, 0.012), (0.151, -0.030, 0.013, 0.010),
              (0.168, -0.009, 0.010, 0.008), (0.172, 0.020, 0.0035, 0.004)]
    verts, faces = [], []
    for x, z, w, d in points:
        verts += [(sign * x, -d, z - w), (sign * x, d, z - w), (sign * x, d, z + w), (sign * x, -d, z + w)]
    for s in range(len(points) - 1):
        for i in range(4):
            a, b = s * 4 + i, s * 4 + (i + 1) % 4
            faces.append((a, b, b + 4, a + 4))
    faces += [(3, 2, 1, 0), tuple((len(points) - 1) * 4 + i for i in range(4))]
    mesh = bpy.data.meshes.new("GuardArm")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    ob = bpy.data.objects.new("Gilded grasping claw", mesh)
    bpy.context.collection.objects.link(ob)
    finish(ob, GOLD, 0.0022, True)
    # Dark recessed spine gives the guard a forged, layered construction.
    spine = [(sign * x, -d - 0.0008, z) for x, z, w, d in points[:-1]]
    curve("Guard recessed flute", spine, 0.0014, DARK_GOLD)


guard_arm(1)
guard_arm(-1)
box("Guard central block", (0, 0, 0.012), (0.076, 0.037, 0.052), DARK_GOLD, 0.006)
box("Guard central band", (0, 0, 0.012), (0.080, 0.039, 0.012), GOLD, 0.003)
for side in (-1, 1):
    cylinder("Guard rivet", (0, side * 0.020, 0.012), 0.005, 0.003, GOLD, 32, (math.pi / 2, 0, 0), 0.0007)

# Oval leather grip with a continuous helical seam, not metal rings.
grip = cylinder("Oxblood leather grip", (0, 0, -0.085), 0.017, 0.158, LEATHER, 64, bevel=0.002)
grip.scale.y = 0.86
points = []
for i in range(481):
    t = i / 480
    a = t * math.tau * 7.0
    points.append((math.cos(a) * 0.0172, math.sin(a) * 0.0149, -0.008 - t * 0.154))
curve("Spiral leather seam", points, 0.00075, LEATHER_SEAM)
for z in (-0.005, -0.165):
    cylinder("Grip ferrule", (0, 0, z), 0.019, 0.012, GOLD, 64, bevel=0.0012)
    torus("Ferrule bead", (0, 0, z), 0.0185, 0.0010, DARK_GOLD)

# Large coin pommel with readable relief on both sides.
cylinder("Tithe coin pommel", (0, 0, -0.195), 0.034, 0.012, GOLD, 96, (math.pi / 2, 0, 0), 0.0013)
for side in (-1, 1):
    torus("Pommel raised rim", (0, side * 0.0065, -0.195), 0.0295, 0.0012, DARK_GOLD, (math.pi / 2, 0, 0))
    box("Pommel cross vertical", (0, side * 0.007, -0.195), (0.0045, 0.0013, 0.034), DARK_GOLD, 0.0007)
    box("Pommel cross horizontal", (0, side * 0.0072, -0.188), (0.025, 0.0013, 0.0045), DARK_GOLD, 0.0007)
    for a in range(0, 360, 30):
        angle = math.radians(a)
        cylinder("Pommel mint mark", (math.cos(angle) * 0.025, side * 0.007, -0.195 + math.sin(angle) * 0.025), 0.0009, 0.001, GOLD, 12, (math.pi / 2, 0, 0), 0.0002)

# Batch tiny relief details by material to keep the in-game draw-call count low.
groups = {}
for ob in list(bpy.context.scene.objects):
    if ob.type == "MESH":
        groups.setdefault(ob.data.materials[0].name, []).append(ob)
for name, objects in groups.items():
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    objects[0].name = "TitheTaker_" + name.replace("TitheTaker_", "")

# Export only the weapon, with ordinary image-to-Principled PBR nodes.
bpy.ops.object.select_all(action="DESELECT")
for ob in bpy.context.scene.objects:
    ob.select_set(ob.type == "MESH")
path = os.path.join(OUT, "TitheTaker.glb")
bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True)
print("EXPORT_OK", path)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCES, "TitheTaker.blend"))

# Full-length studio preview plus a second close-up for material inspection.
scene = bpy.context.scene
world = bpy.data.worlds.new("Neutral studio")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.055, 0.065, 0.080, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.45
scene.world = world
target = bpy.data.objects.new("Aim", None)
scene.collection.objects.link(target)
target.location = (0, 0, 0.38)
cam_data = bpy.data.cameras.new("Camera")
cam = bpy.data.objects.new("Camera", cam_data)
scene.collection.objects.link(cam)
cam.location = (0.72, -1.65, 0.64)
cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.type = "ORTHO"
cam.data.ortho_scale = 1.34
scene.camera = cam
for loc, energy, size, color in (((0.8, -0.8, 1.3), 150, 0.8, (1, 0.87, 0.72)),
                                 ((-0.7, -0.2, 0.6), 110, 0.7, (0.67, 0.80, 1)),
                                 ((0.2, 0.8, 0.8), 160, 0.65, (0.88, 0.93, 1))):
    data = bpy.data.lights.new("Softbox", "AREA")
    data.energy, data.shape, data.size, data.color = energy, "DISK", size, color
    ob = bpy.data.objects.new("Softbox", data)
    scene.collection.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = (target.location - ob.location).to_track_quat("-Z", "Y").to_euler()
scene.render.engine = "CYCLES"
scene.cycles.samples = 72
scene.cycles.use_denoising = True
scene.render.resolution_x = 1100
scene.render.resolution_y = 1500
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = os.path.join(OUT, "TitheTaker_preview.png")
bpy.ops.render.render(write_still=True)
print("PREVIEW_OK", scene.render.filepath)

cam.location = (0.40, -0.78, 0.15)
target.location = (0, 0, -0.035)
cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.ortho_scale = 0.48
scene.render.resolution_x = 1300
scene.render.resolution_y = 1100
scene.render.filepath = os.path.join(OUT, "TitheTaker_detail.png")
bpy.ops.render.render(write_still=True)
print("DETAIL_OK", scene.render.filepath)
