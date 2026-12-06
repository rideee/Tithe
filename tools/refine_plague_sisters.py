"""Refined Plague Sisters: curved patinated sickle-dagger with poison veins.

Grip at origin; blade +Z in Blender / +Y in Godot. Replaces only PlagueSisters.glb.
Run: blender.exe -b --factory-startup -P tools/refine_plague_sisters.py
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
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.85
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.85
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
        bsdf.inputs["Specular IOR Level"].default_value = 0.25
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
    n, rng = 1024, np.random.default_rng(3141)
    broad, medium, fine = noise(n, 11, rng), noise(n, 38, rng), noise(n, 180, rng)
    micro = noise(n, 92, rng)
    corrosion = np.clip((broad * 0.50 + micro * 0.50 - 0.25) * 1.45, 0, 0.78)
    pits = np.clip((noise(n, 150, rng) - 0.75) * 4, 0, 1)
    blade_albedo = np.array([0.065, 0.080, 0.070])[None, None, :] * (0.82 + fine[:, :, None] * 0.18)
    patina_colour = np.array([0.055, 0.160, 0.100])[None, None, :] * (0.78 + micro[:, :, None] * 0.28)
    blade_albedo = blade_albedo * (1 - corrosion[:, :, None]) + patina_colour * corrosion[:, :, None]
    blade = pbr("PlagueSisters_CorrodedSteel", blade_albedo, fine * 0.035 - pits * 0.12,
                0.30 + corrosion * 0.37 + pits * 0.12, 0.80)
    edge_albedo = np.array([0.43, 0.53, 0.46])[None, None, :] * (0.90 + fine[:, :, None] * 0.14)
    edge = pbr("PlagueSisters_ExposedEdge", edge_albedo, fine * 0.02 - pits * 0.035,
               0.23 + fine * 0.15, 0.96)
    bronze_albedo = np.array([0.38, 0.23, 0.065])[None, None, :] * (0.72 + broad[:, :, None] * 0.44)
    bronze_albedo = bronze_albedo * (1 - corrosion[:, :, None] * 0.55) + patina_colour * corrosion[:, :, None] * 0.55
    bronze = pbr("PlagueSisters_InfectedBronze", bronze_albedo, fine * 0.045 - pits * 0.06,
                  0.35 + corrosion * 0.27, 0.86)
    grain, pores = noise(n, 78, rng), rng.random((n, n)).astype(np.float32)
    leather_albedo = np.array([0.038, 0.025, 0.014])[None, None, :] * (0.70 + grain[:, :, None] * 0.48)
    leather = pbr("PlagueSisters_TannedLeather", leather_albedo, grain * 0.13 + pores * 0.025,
                   0.70 + grain * 0.18, 0.0)
    return blade, edge, bronze, leather


BLADE, EDGE, BRONZE, LEATHER = make_materials()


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


VEIN = simple("PlagueSisters_PoisonVein", (0.08, 0.35, 0.025), 0.15, 0.36, 0.45)
GEM = simple("PlagueSisters_PlagueGem", (0.025, 0.20, 0.018), 0.18, 0.20, 0.12)
SEAM = simple("PlagueSisters_DarkSeam", (0.008, 0.010, 0.005), 0, 0.90)


def uv(ob):
    mesh = ob.data
    layer = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        axis = max(range(3), key=lambda i: abs(poly.normal[i]))
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            if axis == 1:
                layer.data[li].uv = (co.x * 10 + 0.5, co.z * 3)
            elif axis == 2:
                layer.data[li].uv = (co.x * 14 + 0.5, co.y * 14 + 0.5)
            else:
                layer.data[li].uv = (co.y * 14 + 0.5, co.z * 4)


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


def cylinder(name, loc, radius, depth, mat, r2=None, rotation=(0, 0, 0), vertices=64, bevel=0.0005):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rotation)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius, radius2=r2, depth=depth, location=loc, rotation=rotation)
    ob = bpy.context.object
    ob.name = name
    return finish(ob, mat, bevel, True)


def torus(name, loc, major, minor, mat, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor,
                                    major_segments=64, minor_segments=10,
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


def rod(name, a, b, radius, mat, r2=None):
    a, b = Vector(a), Vector(b)
    delta = b - a
    ob = cylinder(name, (a + b) / 2, radius, delta.length, mat, r2=r2, vertices=32, bevel=0)
    ob.rotation_euler = delta.to_track_quat("Z", "Y").to_euler()
    return ob


def blade_frame(p):
    centre = np.array((0.165 * p * p, 0.030 + 0.445 * p))
    tangent = np.array((0.330 * p, 0.445))
    tangent /= np.linalg.norm(tangent)
    normal = np.array((tangent[1], -tangent[0]))
    width = 0.031 * max(0.0001, (1 - p) ** 0.53) * (1.0 - 0.12 * p)
    thickness = 0.0085 * (1 - 0.70 * p) + 0.0001
    return centre, normal, width, thickness


# Smooth asymmetric sickle profile with a genuinely faceted, honed inner edge.
vv, ff, fm = [], [], []
ROWS = 42
for row in range(ROWS):
    p = row / (ROWS - 1)
    centre, normal, width, thickness = blade_frame(p)
    offsets = [(-1.00, 0), (-0.52, 1.00), (0.30, 0.82), (0.64, 0),
               (0.30, -0.82), (-0.52, -1.00)]
    for offset, height in offsets:
        point = centre + normal * width * offset
        vv.append((float(point[0]), thickness * height, float(point[1])))
for row in range(ROWS - 1):
    for i in range(6):
        a, b = row * 6 + i, row * 6 + (i + 1) % 6
        ff.append((a, b, b + 6, a + 6))
        fm.append(1 if i in (0, 5) else 0)
ff.extend((tuple(range(5, -1, -1)), tuple((ROWS - 1) * 6 + i for i in range(6))))
fm.extend((0, 1))
me = bpy.data.meshes.new("Continuous curved sickle")
me.from_pydata(vv, [], ff)
me.update()
ob = bpy.data.objects.new("Patinated sickle blade", me)
bpy.context.collection.objects.link(ob)
ob.data.materials.append(BLADE)
ob.data.materials.append(EDGE)
for poly, index in zip(me.polygons, fm):
    poly.material_index = index
uv(ob)

# Poison veins hug both blade faces and branch without becoming a neon outline.
for side in (-1, 1):
    points = []
    for i in range(70):
        p = 0.07 + 0.78 * i / 69
        centre, normal, width, thickness = blade_frame(p)
        point = centre + normal * (math.sin(p * 19) * width * 0.075)
        points.append((float(point[0]), side * (thickness * 0.93 + 0.0003), float(point[1])))
    curve("Main poison vein", points, 0.00115, VEIN)
    for start in (0.25, 0.47, 0.66):
        branch = []
        for i in range(15):
            t = i / 14
            p = start + t * 0.075
            centre, normal, width, thickness = blade_frame(p)
            point = centre + normal * (width * 0.40 * t)
            branch.append((float(point[0]), side * (thickness * 0.78 + 0.0003), float(point[1])))
        curve("Branching poison capillary", branch, 0.00060, VEIN)

# Thorn quillons are tapered curved castings rather than plain spikes.
for sign in (-1, 1):
    thorn_v, thorn_f = [], []
    for i in range(12):
        t = i / 11
        x = sign * 0.068 * t
        z = 0.020 - 0.024 * t + 0.008 * math.sin(t * math.pi)
        radius = 0.0085 * (1 - t) + 0.00015
        for j in range(8):
            angle = math.tau * j / 8
            thorn_v.append((x, math.cos(angle) * radius, z + math.sin(angle) * radius))
    for i in range(11):
        for j in range(8):
            a, b = i * 8 + j, i * 8 + (j + 1) % 8
            thorn_f.append((a, b, b + 8, a + 8))
    me = bpy.data.meshes.new("Cast thorn quillon")
    me.from_pydata(thorn_v, [], thorn_f)
    me.update()
    ob = bpy.data.objects.new("Curved thorn guard", me)
    bpy.context.collection.objects.link(ob)
    finish(ob, BRONZE, 0, True)

cylinder("Blade root socket", (0, 0, 0.005), 0.017, 0.036, BRONZE, bevel=0.0012)

# Faceted oval gem in a metal bezel, with four physical retaining claws.
gem_centre = Vector((0, -0.019, 0.012))
segments = 12
rings = [(-0.0065, 0.0050), (-0.0020, 0.0120), (0.0045, 0.0100), (0.0080, 0.0020)]
gv, gf = [], []
for y, radius in rings:
    for i in range(segments):
        angle = math.tau * i / segments
        gv.append((gem_centre.x + math.cos(angle) * radius,
                   gem_centre.y + y,
                   gem_centre.z + math.sin(angle) * radius * 1.18))
for row in range(len(rings) - 1):
    for i in range(segments):
        a, b = row * segments + i, row * segments + (i + 1) % segments
        gf.append((a, b, b + segments, a + segments))
gf.extend((tuple(range(segments - 1, -1, -1)), tuple((len(rings) - 1) * segments + i for i in range(segments))))
me = bpy.data.meshes.new("Faceted plague gem")
me.from_pydata(gv, [], gf)
me.update()
ob = bpy.data.objects.new("Faceted plague gem", me)
bpy.context.collection.objects.link(ob)
finish(ob, GEM)
torus("Gem oval bezel", (0, -0.017, 0.012), 0.013, 0.0018, BRONZE, (math.pi / 2, 0, 0))
for sign_x, sign_z in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
    a = (sign_x * 0.012, -0.014, 0.012 + sign_z * 0.012)
    b = (sign_x * 0.008, -0.025, 0.012 + sign_z * 0.009)
    rod("Gem retaining claw", a, b, 0.0014, BRONZE, r2=0.0008)

# Fitted grip with a fine spiral seam, ferrules and a tapered drop pommel.
cylinder("Tapered plague grip", (0, 0, -0.061), 0.0132, 0.120, LEATHER, r2=0.0120, bevel=0.0008)
points = []
for i in range(401):
    t = i / 400
    angle = t * math.tau * 6
    radius = 0.0122 + 0.0010 * t
    points.append((math.cos(angle) * radius, math.sin(angle) * radius, -0.118 + t * 0.111))
curve("Spiral infected-bronze wire", points, 0.0008, BRONZE)
for z in (-0.005, -0.121):
    cylinder("Grip ferrule", (0, 0, z), 0.0147, 0.010, BRONZE, bevel=0.0008)
sphere("Drop-shaped plague pommel", (0, 0, -0.139), 0.014, BRONZE, (0.92, 0.92, 1.35))
torus("Pommel raised band", (0, 0, -0.135), 0.0128, 0.0010, EDGE)
sphere("Pommel poison seed", (0, -0.0125, -0.139), 0.0040, GEM, (1, 0.35, 1.2))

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
    objects[0].name = "PlagueSisters_" + name.replace("PlagueSisters_", "")

bpy.ops.object.select_all(action="DESELECT")
for ob in bpy.context.scene.objects:
    ob.select_set(ob.type == "MESH")
path = os.path.join(OUT, "PlagueSisters.glb")
bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True)
print("EXPORT_OK", path)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCES, "PlagueSisters.blend"))

# Neutral studio renders.
scene = bpy.context.scene
world = bpy.data.worlds.new("Neutral studio")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.20, 0.22, 0.24, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.65
scene.world = world
target = bpy.data.objects.new("Aim", None)
scene.collection.objects.link(target)
target.location = (0.045, 0, 0.14)
cam_data = bpy.data.cameras.new("Camera")
cam = bpy.data.objects.new("Camera", cam_data)
scene.collection.objects.link(cam)
cam.location = (0.52, -1.10, 0.32)
cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.type = "ORTHO"
cam.data.ortho_scale = 0.82
scene.camera = cam
for loc, energy, size, color in (((0.40, -0.50, 0.65), 95, 0.48, (1, 0.90, 0.76)),
                                 ((-0.38, -0.18, 0.25), 75, 0.42, (0.72, 0.86, 1)),
                                 ((0.25, 0.42, 0.30), 105, 0.40, (0.86, 1, 0.88))):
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
scene.render.filepath = os.path.join(OUT, "PlagueSisters_preview.png")
bpy.ops.render.render(write_still=True)
print("PREVIEW_OK", scene.render.filepath)

cam.location = (0.19, -0.72, 0.06)
target.location = (0.025, 0, 0.00)
cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.ortho_scale = 0.35
scene.render.resolution_x = 1300
scene.render.resolution_y = 1200
scene.render.filepath = os.path.join(OUT, "PlagueSisters_detail.png")
bpy.ops.render.render(write_still=True)
print("DETAIL_OK", scene.render.filepath)
