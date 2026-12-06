"""Refined Martyr's Shield: curved oak, forged rim, cross, halo and rear straps.

Shield in XZ, facing -Y in Blender; pivot unchanged. Replaces only MartyrsShield.glb.
Run: blender.exe -b --factory-startup -P tools/refine_martyrs_shield.py
"""
import bpy
import bmesh
import math
import os
import numpy as np
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "props")
TEX = os.path.join(OUT, "textures")
SOURCES = os.path.join(ROOT, "tools", "model_sources")
os.makedirs(TEX, exist_ok=True)
os.makedirs(SOURCES, exist_ok=True)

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
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.8
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.8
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
    if metallic == 0:
        bsdf.inputs["Specular IOR Level"].default_value = 0.27
    for suffix, socket in (("Albedo", "Base Color"), ("Roughness", "Roughness")):
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = maps[suffix]
        links.new(tex.outputs["Color"], bsdf.inputs[socket])
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = maps["Normal"]
    normal_node = nodes.new("ShaderNodeNormalMap")
    normal_node.inputs["Strength"].default_value = 0.36
    links.new(tex.outputs["Color"], normal_node.inputs["Color"])
    links.new(normal_node.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_materials():
    n, rng = 1024, np.random.default_rng(4201)
    broad, fine = noise(n, 13, rng), noise(n, 180, rng)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    grain = 0.5 + 0.5 * np.sin(x * 130 + broad * 8 + np.sin(y * 13) * 0.8)
    pores = rng.random((n, n)).astype(np.float32)
    wood_albedo = np.array([0.135, 0.075, 0.030])[None, None, :] * (0.65 + broad[:, :, None] * 0.25 + grain[:, :, None] * 0.26)
    wood = pbr("MartyrsShield_AgedOak", wood_albedo, grain * 0.10 + fine * 0.025,
                0.66 + broad * 0.20, 0.0)
    scratches = np.clip((np.sin(x * 151 + y * 47 + broad * 3) - 0.978) * 34, 0, 1)
    iron_albedo = np.array([0.070, 0.082, 0.095])[None, None, :] * (0.78 + broad[:, :, None] * 0.30)
    iron = pbr("MartyrsShield_BlackenedIron", iron_albedo, fine * 0.035 - scratches * 0.065,
                0.38 + fine * 0.20 + scratches * 0.12, 0.92)
    edge_albedo = np.array([0.34, 0.37, 0.40])[None, None, :] * (0.90 + fine[:, :, None] * 0.14)
    edge = pbr("MartyrsShield_WornIron", edge_albedo, fine * 0.025 - scratches * 0.045,
                0.28 + fine * 0.16, 0.96)
    gold_albedo = np.array([0.57, 0.35, 0.095])[None, None, :] * (0.76 + broad[:, :, None] * 0.38)
    gold = pbr("MartyrsShield_RelicGold", gold_albedo, fine * 0.04 - scratches * 0.045,
                0.28 + broad * 0.20, 0.94)
    leather_albedo = np.array([0.050, 0.022, 0.012])[None, None, :] * (0.72 + grain[:, :, None] * 0.40)
    leather = pbr("MartyrsShield_BackLeather", leather_albedo, grain * 0.12 + pores * 0.025,
                   0.70 + grain * 0.18, 0.0)
    return wood, iron, edge, gold, leather


WOOD, IRON, EDGE, GOLD, LEATHER = make_materials()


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


HALO = simple("MartyrsShield_HolyHalo", (0.95, 0.50, 0.085), 0.35, 0.25, 1.4)
HEART = simple("MartyrsShield_HeartLight", (0.95, 0.64, 0.16), 0.20, 0.18, 0.65)
SEAM = simple("MartyrsShield_DeepSeams", (0.015, 0.009, 0.004), 0, 0.90)


def uv(ob):
    mesh = ob.data
    layer = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        axis = max(range(3), key=lambda i: abs(poly.normal[i]))
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            if axis == 1:
                layer.data[li].uv = (co.x * 3 + 0.5, co.z * 2 + 0.5)
            elif axis == 2:
                layer.data[li].uv = (co.x * 8 + 0.5, co.y * 8 + 0.5)
            else:
                layer.data[li].uv = (co.y * 8 + 0.5, co.z * 3)


def finish(ob, mat, bevel=0, smooth=False):
    ob.data.materials.append(mat)
    uv(ob)
    for poly in ob.data.polygons:
        poly.use_smooth = smooth
    if bevel:
        mod = ob.modifiers.new("Hand-finished edges", "BEVEL")
        mod.width, mod.segments = bevel, 3
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return ob


def cylinder(name, loc, radius, depth, mat, rotation=(0, 0, 0), vertices=48, bevel=0.0005):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rotation)
    ob = bpy.context.object
    ob.name = name
    return finish(ob, mat, bevel, True)


def box(name, loc, dims, mat, bevel=0.001):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    ob = bpy.context.object
    ob.name = name
    ob.scale = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(ob, mat, bevel)


def torus(name, loc, major, minor, mat, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor,
                                    major_segments=96, minor_segments=12,
                                    location=loc, rotation=rotation)
    ob = bpy.context.object
    ob.name = name
    return finish(ob, mat, 0, True)


def sphere(name, loc, radius, mat, scale=(1, 1, 1), smooth=True):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=radius, location=loc)
    ob = bpy.context.object
    ob.name = name
    ob.scale = scale
    return finish(ob, mat, 0, smooth)


def curve(name, points, radius, mat, cyclic=False):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.bevel_depth = radius
    data.bevel_resolution = 3
    spline = data.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for p, co in zip(spline.points, points):
        p.co = (*co, 1)
    spline.use_cyclic_u = cyclic
    ob = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.convert(target="MESH")
    uv(bpy.context.object)
    return bpy.context.object


def face_y(x):
    return -0.022 - 0.026 * (1 - (x / 0.27) ** 2)


def half_width(z):
    if z >= -0.02:
        return 0.26
    p = min(1.0, max(0.0, (-z - 0.02) / 0.30))
    return max(0.0002, 0.26 * math.sqrt(max(0, 1 - p * p)))


# Curved wooden shell, densely sampled across the heater outline.
vv, ff = [], []
ROWS, COLS = 42, 24
for side in (0, 1):
    for row in range(ROWS):
        z = 0.28 - 0.60 * row / (ROWS - 1)
        width = half_width(z)
        for col in range(COLS):
            x = -width + 2 * width * col / (COLS - 1)
            y = face_y(x) if side == 0 else 0.026
            vv.append((x, y, z))
layer = ROWS * COLS
for side in (0, 1):
    offset = side * layer
    for row in range(ROWS - 1):
        for col in range(COLS - 1):
            a = offset + row * COLS + col
            face = (a, a + 1, a + 1 + COLS, a + COLS)
            ff.append(face if side == 0 else tuple(reversed(face)))
boundary = [i for i in range(COLS)]
boundary += [row * COLS + COLS - 1 for row in range(1, ROWS)]
boundary += [(ROWS - 1) * COLS + i for i in range(COLS - 2, -1, -1)]
boundary += [row * COLS for row in range(ROWS - 2, 0, -1)]
for i, a in enumerate(boundary):
    b = boundary[(i + 1) % len(boundary)]
    ff.append((a, b, b + layer, a + layer))
me = bpy.data.meshes.new("Curved oak shell")
me.from_pydata(vv, [], ff)
me.update()
ob = bpy.data.objects.new("Curved oak shield body", me)
bpy.context.collection.objects.link(ob)
finish(ob, WOOD, 0, True)

# Fine plank seams follow the convex front rather than sitting as flat bars.
for x in (-0.208, -0.104, 0, 0.104, 0.208):
    points = []
    for i in range(65):
        z = 0.265 - 0.575 * i / 64
        if abs(x) < half_width(z) - 0.008:
            points.append((x, face_y(x) - 0.0003, z))
    curve("Recessed oak plank seam", points, 0.0008, SEAM)

# Full forged rim with a flat front band, inner lip and sidewall.
outline = []
for i in range(33):
    z = 0.28 - 0.60 * i / 32
    outline.append((half_width(z), z))
for i in range(32, -1, -1):
    z = 0.28 - 0.60 * i / 32
    outline.append((-half_width(z), z))
rv, rf = [], []
for x, z in outline:
    inner_x, inner_z = x * 0.944, z * 0.966 + 0.001
    rv.extend(((x, face_y(x) - 0.004, z), (inner_x, face_y(inner_x) - 0.005, inner_z),
               (x, 0.030, z), (inner_x, 0.030, inner_z)))
for i in range(len(outline)):
    a, b = i * 4, ((i + 1) % len(outline)) * 4
    rf.extend(((a, b, b + 1, a + 1), (a + 2, a + 3, b + 3, b + 2),
               (a, a + 2, b + 2, b), (a + 1, b + 1, b + 3, a + 3)))
me = bpy.data.meshes.new("Continuous forged rim")
me.from_pydata(rv, [], rf)
me.update()
ob = bpy.data.objects.new("Full forged shield rim", me)
bpy.context.collection.objects.link(ob)
finish(ob, IRON, 0.0012)

# Dome rivets around top, sides and curved lower perimeter.
for x in (-0.22, -0.147, -0.073, 0, 0.073, 0.147, 0.22):
    sphere("Top hand-peened rivet", (x, face_y(x) - 0.010, 0.277), 0.0046, EDGE, (1, 0.45, 1))
for sign in (-1, 1):
    for z in (0.20, 0.12, 0.04, -0.035, -0.105, -0.165):
        x = sign * half_width(z) * 0.970
        sphere("Perimeter hand-peened rivet", (x, face_y(x) - 0.010, z), 0.0043, EDGE, (1, 0.45, 1))

# One-piece bevelled martyr's cross with subtly flared terminals.
shape = [(-0.024, -0.205), (0.024, -0.205), (0.024, 0.076),
         (0.145, 0.076), (0.160, 0.100), (0.145, 0.124), (0.024, 0.124),
         (0.024, 0.255), (0, 0.270), (-0.024, 0.255), (-0.024, 0.124),
         (-0.145, 0.124), (-0.160, 0.100), (-0.145, 0.076), (-0.024, 0.076)]
cv, cf = [], []
for side in (-1, 1):
    cv.extend((x, -0.061 + side * 0.008, z) for x, z in shape)
n = len(shape)
cf.extend((tuple(range(n - 1, -1, -1)), tuple(n + i for i in range(n))))
cf.extend((i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n))
me = bpy.data.meshes.new("Solid forged martyr cross")
me.from_pydata(cv, [], cf)
me.update()
ob = bpy.data.objects.new("Forged martyr cross", me)
bpy.context.collection.objects.link(ob)
finish(ob, IRON, 0.0025)

# Warm halo sits behind the raised cross; the centre remains a small relic light.
torus("Martyr halo", (0, -0.055, 0.100), 0.108, 0.0045, HALO, (math.pi / 2, 0, 0))
torus("Heart relic bezel", (0, -0.073, 0.100), 0.017, 0.0022, GOLD, (math.pi / 2, 0, 0))
sphere("Luminous heart relic", (0, -0.076, 0.100), 0.0135, HEART, (1, 0.45, 1))
for x, z in ((0, -0.177), (0, 0.236), (-0.125, 0.100), (0.125, 0.100)):
    sphere("Cross fastening", (x, -0.071, z), 0.0040, GOLD, (1, 0.45, 1))

# Rear enarmes, handle and buckles make the shield complete from both sides.
for z in (0.105, -0.075):
    points = []
    for i in range(45):
        t = i / 44
        points.append((-0.075 + 0.150 * t, 0.031 + 0.060 * math.sin(t * math.pi), z))
    curve("Rear leather enarme", points, 0.010, LEATHER)
    for x in (-0.075, 0.075):
        sphere("Strap anchor rivet", (x, 0.036, z), 0.005, EDGE, (1, 0.45, 1))
    # Four-sided buckle around the right strap anchor.
    curve("Rear strap buckle", [(0.054, 0.042, z - 0.014), (0.078, 0.042, z - 0.014),
                                (0.078, 0.042, z + 0.014), (0.054, 0.042, z + 0.014)],
          0.0018, GOLD, True)
cylinder("Rear wooden handhold", (0, 0.075, 0.015), 0.011, 0.155, WOOD, rotation=(0, math.pi / 2, 0), bevel=0.0015)
for x in (-0.083, 0.083):
    box("Handhold iron bracket", (x, 0.046, 0.015), (0.015, 0.042, 0.032), IRON, 0.002)

# Batch by material for practical rendering in Godot.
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
    objects[0].name = "MartyrsShield_" + name.replace("MartyrsShield_", "")

bpy.ops.object.select_all(action="DESELECT")
for ob in bpy.context.scene.objects:
    ob.select_set(ob.type == "MESH")
path = os.path.join(OUT, "MartyrsShield.glb")
bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True)
print("EXPORT_OK", path)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCES, "MartyrsShield.blend"))

# Neutral studio renders.
scene = bpy.context.scene
world = bpy.data.worlds.new("Neutral studio")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.20, 0.22, 0.25, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.65
scene.world = world
target = bpy.data.objects.new("Aim", None)
scene.collection.objects.link(target)
target.location = (0, 0, 0)
cam_data = bpy.data.cameras.new("Camera")
cam = bpy.data.objects.new("Camera", cam_data)
scene.collection.objects.link(cam)
cam.location = (0.65, -1.55, 0.30)
cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.type = "ORTHO"
cam.data.ortho_scale = 0.86
scene.camera = cam
for loc, energy, size, color in (((0.55, -0.70, 0.75), 120, 0.65, (1, 0.88, 0.72)),
                                 ((-0.55, -0.25, 0.20), 90, 0.55, (0.70, 0.82, 1)),
                                 ((0.35, 0.50, 0.35), 130, 0.55, (0.90, 0.94, 1))):
    data = bpy.data.lights.new("Softbox", "AREA")
    data.energy, data.shape, data.size, data.color = energy, "DISK", size, color
    ob = bpy.data.objects.new("Softbox", data)
    scene.collection.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = (target.location - ob.location).to_track_quat("-Z", "Y").to_euler()
scene.render.engine = "CYCLES"
scene.cycles.samples = 72
scene.cycles.use_denoising = True
scene.render.resolution_x = 1200
scene.render.resolution_y = 1400
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = os.path.join(OUT, "MartyrsShield_preview.png")
bpy.ops.render.render(write_still=True)
print("PREVIEW_OK", scene.render.filepath)

cam.location = (0.42, -1.20, 0.18)
target.location = (0, -0.025, 0.065)
cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.ortho_scale = 0.48
scene.render.resolution_x = 1300
scene.render.resolution_y = 1200
scene.render.filepath = os.path.join(OUT, "MartyrsShield_detail.png")
bpy.ops.render.render(write_still=True)
print("DETAIL_OK", scene.render.filepath)
