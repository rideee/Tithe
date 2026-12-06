"""Refined Last Confession: trihedral stiletto, cross and linked rosary.

Grip at origin; blade +Z in Blender / +Y in Godot. Replaces only LastConfession.glb.
Run: blender.exe -b --factory-startup -P tools/refine_last_confession.py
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
    for suffix, socket in (("Albedo", "Base Color"), ("Roughness", "Roughness")):
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = maps[suffix]
        links.new(tex.outputs["Color"], bsdf.inputs[socket])
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = maps["Normal"]
    normal_node = nodes.new("ShaderNodeNormalMap")
    normal_node.inputs["Strength"].default_value = 0.32
    links.new(tex.outputs["Color"], normal_node.inputs["Color"])
    links.new(normal_node.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_materials():
    n, rng = 1024, np.random.default_rng(2718)
    broad, fine = noise(n, 12, rng), noise(n, 190, rng)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    scratches = np.clip((np.sin(x * 149 + y * 47 + broad * 3) - 0.980) * 36, 0, 1)
    steel_albedo = np.array([0.24, 0.28, 0.33])[None, None, :] * (0.84 + broad[:, :, None] * 0.26)
    steel = pbr("LastConfession_NeedleSteel", steel_albedo, fine * 0.025 - scratches * 0.045,
                0.24 + fine * 0.16 + scratches * 0.12, 0.97)
    silver_albedo = np.array([0.60, 0.63, 0.68])[None, None, :] * (0.92 + fine[:, :, None] * 0.12)
    silver = pbr("LastConfession_ConsecratedSilver", silver_albedo, fine * 0.02 - scratches * 0.035,
                  0.19 + fine * 0.13 + scratches * 0.10, 1.0)
    bronze_albedo = np.array([0.52, 0.31, 0.095])[None, None, :] * (0.75 + broad[:, :, None] * 0.40)
    bronze = pbr("LastConfession_OldBronze", bronze_albedo, fine * 0.04,
                  0.31 + broad * 0.20, 0.93)
    grain, pores = noise(n, 80, rng), rng.random((n, n)).astype(np.float32)
    leather_albedo = np.array([0.042, 0.020, 0.014])[None, None, :] * (0.72 + grain[:, :, None] * 0.50)
    leather = pbr("LastConfession_BlackLeather", leather_albedo, grain * 0.13 + pores * 0.025,
                   0.68 + grain * 0.20, 0.0)
    wood_rings = 0.5 + 0.5 * np.sin(x * 88 + broad * 5 + np.sin(y * 9))
    wood_albedo = np.array([0.033, 0.014, 0.008])[None, None, :] * (0.70 + grain[:, :, None] * 0.25 + wood_rings[:, :, None] * 0.20)
    wood = pbr("LastConfession_EbonyRosary", wood_albedo, grain * 0.06 + wood_rings * 0.025,
                0.48 + grain * 0.22, 0.0)
    bone_albedo = np.array([0.69, 0.64, 0.50])[None, None, :] * (0.83 + fine[:, :, None] * 0.20)
    bone = pbr("LastConfession_AgedBone", bone_albedo, fine * 0.025, 0.48 + broad * 0.18, 0.0)
    return steel, silver, bronze, leather, wood, bone


STEEL, SILVER, BRONZE, LEATHER, WOOD, BONE = make_materials()


def simple(name, color, metallic=0, roughness=0.65):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


ENGRAVING = simple("LastConfession_Engraving", (0.014, 0.016, 0.018), 0.75, 0.50)
SEAM = simple("LastConfession_DarkSeam", (0.009, 0.004, 0.003), 0, 0.92)


def uv(ob):
    mesh = ob.data
    layer = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        axis = max(range(3), key=lambda i: abs(poly.normal[i]))
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            if axis == 1:
                layer.data[li].uv = (co.x * 14 + 0.5, co.z * 3)
            elif axis == 2:
                layer.data[li].uv = (co.x * 16 + 0.5, co.y * 16 + 0.5)
            else:
                layer.data[li].uv = (co.y * 16 + 0.5, co.z * 4)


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


def box(name, loc, dims, mat, bevel=0.0005):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    ob = bpy.context.object
    ob.name = name
    ob.scale = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(ob, mat, bevel)


def torus(name, loc, major, minor, mat, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor,
                                    major_segments=56, minor_segments=10,
                                    location=loc, rotation=rotation)
    ob = bpy.context.object
    ob.name = name
    return finish(ob, mat, 0, True)


def sphere(name, loc, radius, mat, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, radius=radius, location=loc)
    ob = bpy.context.object
    ob.name = name
    ob.scale = scale
    return finish(ob, mat, 0, True)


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


def rod(name, a, b, radius, mat):
    a, b = Vector(a), Vector(b)
    delta = b - a
    ob = cylinder(name, (a + b) / 2, radius, delta.length, mat, vertices=24, bevel=0)
    ob.rotation_euler = delta.to_track_quat("Z", "Y").to_euler()
    return ob


def extruded_cross(name, centre, scale, mat):
    shape = [(-0.010, -0.075), (0.010, -0.075), (0.010, -0.010),
             (0.066, -0.010), (0.077, 0), (0.066, 0.010), (0.010, 0.010),
             (0.010, 0.090), (0, 0.105), (-0.010, 0.090), (-0.010, 0.010),
             (-0.066, 0.010), (-0.077, 0), (-0.066, -0.010), (-0.010, -0.010)]
    cx, cy, cz = centre
    vv = []
    for side in (-1, 1):
        vv.extend((cx + x * scale, cy + side * 0.011 * scale, cz + z * scale) for x, z in shape)
    n = len(shape)
    ff = [tuple(range(n - 1, -1, -1)), tuple(n + i for i in range(n))]
    ff.extend((i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n))
    me = bpy.data.meshes.new(name)
    me.from_pydata(vv, [], ff)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    finish(ob, mat, 0.0025 * scale)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(me)
    bm.free()
    return ob


# Three crisp edges with slightly hollow-ground faces, not a flat low-poly spike.
STATIONS = [(0.015, 0.016, 0.0080), (0.060, 0.020, 0.0090),
            (0.240, 0.0155, 0.0070), (0.400, 0.0100, 0.0047),
            (0.500, 0.0045, 0.0022), (0.560, 0.00012, 0.00012)]
vv, ff, fm = [], [], []
for z, width, thickness in STATIONS:
    outer = [(0, -thickness), (width * 0.866, thickness * 0.50), (-width * 0.866, thickness * 0.50)]
    for i in range(3):
        a = np.array(outer[i])
        b = np.array(outer[(i + 1) % 3])
        vv.append((float(a[0]), float(a[1]), z))
        middle = (a + b) * 0.5 * 0.76
        vv.append((float(middle[0]), float(middle[1]), z))
for row in range(len(STATIONS) - 1):
    for i in range(6):
        a, b = row * 6 + i, row * 6 + (i + 1) % 6
        ff.append((a, b, b + 6, a + 6))
        fm.append(1 if i % 2 == 0 else 0)
ff.extend((tuple(range(5, -1, -1)), tuple((len(STATIONS) - 1) * 6 + i for i in range(6))))
fm.extend((0, 1))
me = bpy.data.meshes.new("Trihedral hollow-ground needle")
me.from_pydata(vv, [], ff)
me.update()
ob = bpy.data.objects.new("Three-edged confession needle", me)
bpy.context.collection.objects.link(ob)
ob.data.materials.append(STEEL)
ob.data.materials.append(SILVER)
for poly, index in zip(me.polygons, fm):
    poly.material_index = index
uv(ob)

# One bevelled cross mesh, with recessed lines on both faces and a relic centre.
extruded_cross("Solid silver cross guard", (0, 0, 0.008), 1.0, SILVER)
for side in (-1, 1):
    y = side * 0.0114
    curve("Inlaid vertical cross line", [(0, y, -0.050), (0, y, 0.087)], 0.00065, ENGRAVING)
    curve("Inlaid horizontal cross line", [(-0.058, y, 0.008), (0.058, y, 0.008)], 0.00065, ENGRAVING)
    torus("Relic centre bezel", (0, side * 0.0125, 0.008), 0.009, 0.0014, BRONZE, (math.pi / 2, 0, 0))
    sphere("Ebony relic inset", (0, side * 0.013, 0.008), 0.0068, WOOD, (1, 0.28, 1))

# Narrow tapered grip, fine bronze binding and stitched leather seam.
cylinder("Tapered confession grip", (0, 0, -0.079), 0.0127, 0.145, LEATHER, r2=0.0115, bevel=0.0008)
points = []
for i in range(501):
    t = i / 500
    angle = t * math.tau * 8
    radius = 0.0117 + t * 0.0010
    points.append((math.cos(angle) * radius, math.sin(angle) * radius, -0.148 + t * 0.137))
curve("Fine spiral bronze wire", points, 0.00065, BRONZE)
for z in (-0.009, -0.151):
    cylinder("Silver grip ferrule", (0, 0, z), 0.0142, 0.011, SILVER, bevel=0.0008)
sphere("Ebony rosary pommel", (0, 0, -0.166), 0.0145, WOOD, (0.92, 0.92, 1.08))
torus("Pommel bronze band", (0, 0, -0.166), 0.0132, 0.0009, BRONZE)
torus("Rosary suspension ring", (0.006, 0, -0.181), 0.0042, 0.00085, BRONZE, (math.pi / 2, 0, 0))

# A curved, physically connected rosary: beads, metal links and a small cross.
beads = []
for i in range(7):
    t = i / 6
    beads.append(Vector((0.006 + 0.043 * t + 0.006 * math.sin(t * math.pi), 0, -0.190 - 0.080 * t)))
for i, point in enumerate(beads):
    sphere("Bone decade bead" if i in (0, 3, 6) else "Ebony rosary bead", point,
           0.0046 if i in (0, 3, 6) else 0.0042, BONE if i in (0, 3, 6) else WOOD)
for i in range(len(beads) - 1):
    a, b = beads[i], beads[i + 1]
    rod("Rosary connecting wire", a, b, 0.00065, BRONZE)
    midpoint = (a + b) * 0.5
    link = torus("Rosary oval link", midpoint, 0.0030, 0.00055, BRONZE,
                 (math.pi / 2, 0, 0 if i % 2 == 0 else math.pi / 2))
    link.scale.z = 1.30
end = beads[-1]
rod("Pendant suspension", end, end + Vector((0, 0, -0.010)), 0.0008, BRONZE)
torus("Pendant suspension ring", end + Vector((0, 0, -0.011)), 0.0032, 0.00065, BRONZE, (math.pi / 2, 0, 0))
extruded_cross("Rosary cross pendant", end + Vector((0, 0, -0.032)), 0.27, BRONZE)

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
    objects[0].name = "LastConfession_" + name.replace("LastConfession_", "")

bpy.ops.object.select_all(action="DESELECT")
for ob in bpy.context.scene.objects:
    ob.select_set(ob.type == "MESH")
path = os.path.join(OUT, "LastConfession.glb")
bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True)
print("EXPORT_OK", path)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCES, "LastConfession.blend"))

# Neutral studio renders.
scene = bpy.context.scene
world = bpy.data.worlds.new("Neutral studio")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.20, 0.22, 0.25, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.65
scene.world = world
target = bpy.data.objects.new("Aim", None)
scene.collection.objects.link(target)
target.location = (0.01, 0, 0.12)
cam_data = bpy.data.cameras.new("Camera")
cam = bpy.data.objects.new("Camera", cam_data)
scene.collection.objects.link(cam)
cam.location = (0.55, -1.20, 0.28)
cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.type = "ORTHO"
cam.data.ortho_scale = 1.02
scene.camera = cam
for loc, energy, size, color in (((0.45, -0.55, 0.75), 105, 0.50, (1, 0.89, 0.76)),
                                 ((-0.40, -0.18, 0.20), 75, 0.45, (0.70, 0.82, 1)),
                                 ((0.25, 0.45, 0.25), 100, 0.40, (0.90, 0.94, 1))):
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
scene.render.filepath = os.path.join(OUT, "LastConfession_preview.png")
bpy.ops.render.render(write_still=True)
print("PREVIEW_OK", scene.render.filepath)

cam.location = (0.24, -0.85, -0.05)
target.location = (0.015, 0, -0.125)
cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.ortho_scale = 0.52
scene.render.resolution_x = 1300
scene.render.resolution_y = 1200
scene.render.filepath = os.path.join(OUT, "LastConfession_detail.png")
bpy.ops.render.render(write_still=True)
print("DETAIL_OK", scene.render.filepath)
