"""Refined Widowmaker with a forged crescent, wood haft and PBR materials.

Keeps the original scale and +Z Blender / +Y Godot main axis.
Run: blender.exe -b --factory-startup -P tools/refine_widowmaker.py
"""
import bpy
import bmesh
import json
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
DEG = math.pi / 180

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
    im = bpy.data.images.new(name, width=w, height=h, alpha=True)
    im.colorspace_settings.name = "Non-Color" if noncolor else "sRGB"
    im.pixels.foreach_set(rgba.ravel())
    im.filepath_raw = os.path.join(TEX, name + ".png")
    im.file_format = "PNG"
    im.save()
    im.pack()
    return im


def pbr(stem, albedo, height, rough, metallic, normal_strength=0.35):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.85
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.85
    normal = np.stack((-dx, -dy, np.ones_like(height)), axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    maps = (save_map(stem + "_Albedo", albedo),
            save_map(stem + "_Normal", normal * 0.5 + 0.5, True),
            save_map(stem + "_Roughness", np.repeat(rough[:, :, None], 3, 2), True))
    mat = bpy.data.materials.new(stem)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    for image, socket in ((maps[0], "Base Color"), (maps[2], "Roughness")):
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = image
        links.new(tex.outputs["Color"], bsdf.inputs[socket])
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = maps[1]
    nm = nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = normal_strength
    links.new(tex.outputs["Color"], nm.inputs["Color"])
    links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def materials():
    n, rng = 1024, np.random.default_rng(1103)
    broad, fine = noise(n, 11, rng), noise(n, 170, rng)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    marks = np.clip((np.sin(x * 127 + y * 43 + broad * 3) - 0.982) * 35, 0, 1)
    dark_albedo = np.array([0.16, 0.18, 0.21])[None, None, :] * (0.78 + broad[:, :, None] * 0.36)
    dark = pbr("Widowmaker_ForgedSteel", dark_albedo, fine * 0.04 - marks * 0.055, 0.38 + fine * 0.20 + marks * 0.12, 0.90)
    silver_albedo = np.array([0.46, 0.50, 0.55])[None, None, :] * (0.94 + fine[:, :, None] * 0.10)
    silver = pbr("Widowmaker_HonedEdge", silver_albedo, fine * 0.018 - marks * 0.03, 0.20 + fine * 0.13, 1.0)
    gold_albedo = np.array([0.62, 0.36, 0.075])[None, None, :] * (0.88 + broad[:, :, None] * 0.20)
    gold = pbr("Widowmaker_WeddingGold", gold_albedo, fine * 0.025, 0.27 + broad * 0.16, 0.95)
    grain = noise(n, 45, rng)
    rings = 0.5 + 0.5 * np.sin(x * 95 + broad * 5 + np.sin(y * 8) * 0.6)
    wood_albedo = np.array([0.070, 0.029, 0.012])[None, None, :] * (0.72 + grain[:, :, None] * 0.26 + rings[:, :, None] * 0.16)
    wood = pbr("Widowmaker_EbonizedAsh", wood_albedo, grain * 0.07 + rings * 0.04, 0.58 + grain * 0.20, 0.0)
    cloth_albedo = np.array([0.018, 0.020, 0.022])[None, None, :] * (0.80 + fine[:, :, None] * 0.30)
    cloth = pbr("Widowmaker_MourningCloth", cloth_albedo, fine * 0.12, np.full((n, n), 0.91), 0.0)
    return dark, silver, gold, wood, cloth


STEEL, SILVER, GOLD, WOOD, CLOTH = materials()


def simple(name, color, metallic=0, roughness=0.7):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


CORD = simple("Widowmaker_SuspensionCord", (0.012, 0.009, 0.008), 0, 0.94)


def uv(ob):
    mesh = ob.data
    layer = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        axis = max(range(3), key=lambda i: abs(poly.normal[i]))
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            if axis == 1:
                layer.data[li].uv = (co.x * 4 + 0.5, co.z * 2)
            elif axis == 2:
                layer.data[li].uv = (co.x * 6 + 0.5, co.y * 6 + 0.5)
            else:
                layer.data[li].uv = (co.y * 6 + 0.5, co.z * 2)


def finish(ob, mat, bevel=0, smooth=False):
    ob.data.materials.append(mat)
    uv(ob)
    for poly in ob.data.polygons:
        poly.use_smooth = smooth
    if bevel:
        mod = ob.modifiers.new("Soft forged edges", "BEVEL")
        mod.width, mod.segments = bevel, 3
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return ob


def cylinder(name, loc, radius, depth, mat, r2=None, rotation=(0, 0, 0), vertices=64, bevel=0.0008):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rotation)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius, radius2=r2, depth=depth, location=loc, rotation=rotation)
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


def torus(name, loc, major, minor, mat, rotation=(0, 0, 0), major_segments=64):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=major_segments, minor_segments=10, location=loc, rotation=rotation)
    ob = bpy.context.object
    ob.name = name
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


# Slightly tapered, continuous ash haft and steel shoe.
cylinder("Tapered ebonized ash haft", (0, 0, 0.205), 0.021, 1.01, WOOD, r2=0.019, bevel=0.0012)
cylinder("Steel shoe", (0, 0, -0.30), 0.023, 0.072, STEEL, bevel=0.0014)
for z in (-0.329, -0.273):
    torus("Shoe rolled rim", (0, 0, z), 0.022, 0.0012, SILVER)
for side in (-1, 1):
    cylinder("Shoe peened pin", (0, side * 0.023, -0.292), 0.0032, 0.0025, SILVER, rotation=(math.pi / 2, 0, 0), vertices=24)

# Lower leather/cloth grip: continuous spiral, not stacked metal-looking rings.
points = []
for i in range(601):
    t = i / 600
    a = t * math.tau * 9
    points.append((math.cos(a) * 0.0214, math.sin(a) * 0.0214, -0.20 + t * 0.40))
curve("Spiral mourning-cloth binding", points, 0.0022, CLOTH)
for z in (-0.205, 0.205):
    torus("Binding end", (0, 0, z), 0.021, 0.0016, CLOTH)

# Layered socket mechanically fixes the head to the haft.
cylinder("Main head socket", (0, 0, 0.685), 0.027, 0.285, STEEL, bevel=0.0018)
for z in (0.548, 0.612, 0.738, 0.800):
    cylinder("Socket reinforcing collar", (0, 0, z), 0.030, 0.018, STEEL, bevel=0.0012)
    torus("Collar worn lip", (0, 0, z + 0.007), 0.029, 0.0010, SILVER)
for z in (0.575, 0.700, 0.790):
    for side in (-1, 1):
        cylinder("Socket through-rivet", (0, side * 0.028, z), 0.0045, 0.003, SILVER, rotation=(math.pi / 2, 0, 0), vertices=32)

# Trace supplied by the reference vectorizer. The image's diagonal main axis is
# rotated onto +Z; no invented wing contour or decorative lower bridge is added.
with open(os.path.join(SOURCES, "Widowmaker_trace.json"), encoding="utf-8") as handle:
    trace = json.load(handle)


def reference_point(point):
    dx, dy = point[0] - 270.0, point[1] - 200.0
    scale = 0.0022
    return ((dx + dy) / math.sqrt(2) * scale,
            0.65 + (dx - dy) / math.sqrt(2) * scale)


def signed_area(points):
    return sum(points[i][0] * points[(i + 1) % len(points)][1]
               - points[(i + 1) % len(points)][0] * points[i][1]
               for i in range(len(points)))


# Constrained Delaunay preserves every smooth outline segment exactly. Hole
# detection removes the apertures without clipping or staircase approximations.
from mathutils.geometry import delaunay_2d_cdt
for index, polygon in enumerate(trace["polygons"]):
    loops = [polygon]
    # The large inner aperture made the blade root look too fragile. Fill that
    # aperture on both mirrored heads while preserving the three smaller ones.
    if index == 0:
        loops += trace["holes"][1:4]
    elif index == 1:
        loops += trace["holes"][5:]
    coords = []
    edges = []
    faces = []
    for loop in loops:
        mapped = [reference_point(point) for point in loop]
        if signed_area(mapped) < 0:
            mapped.reverse()
        start = len(coords)
        coords.extend(Vector(point) for point in mapped)
        count = len(mapped)
        edges.extend((start + i, start + (i + 1) % count) for i in range(count))
        faces.append(list(range(start, start + count)))
    result = delaunay_2d_cdt(coords, edges, faces, 5, 1e-7, False)
    flat, _, surface, _, _, _ = result
    count = len(flat)
    vertices = [(point.x, point.y, 0.006) for point in flat]
    vertices += [(point.x, point.y, -0.006) for point in flat]
    front = [tuple(face) for face in surface]
    back = [tuple(i + count for i in reversed(face)) for face in surface]
    uses = {}
    for face in surface:
        for a, b in zip(face, face[1:] + face[:1]):
            key = tuple(sorted((a, b)))
            uses[key] = uses.get(key, 0) + 1
    sides = [(a, b, b + count, a + count) for (a, b), uses_count in uses.items() if uses_count == 1]
    mesh = bpy.data.meshes.new("Constrained honed blade")
    mesh.from_pydata(vertices, [], front + back + sides)
    mesh.update()
    for face in list(mesh.polygons)[len(front) + len(back):]:
        face.material_index = 1
    ob = bpy.data.objects.new("Honed blade component %02d" % index, mesh)
    bpy.context.collection.objects.link(ob)
    ob.rotation_euler.x = math.pi / 2
    # Nested forged plates must not share coplanar faces at their overlaps.
    ob.location.y = -0.00018 * index
    ob.data.materials.append(STEEL)
    ob.data.materials.append(SILVER)
    # A real wedge on both faces catches light continuously along the cutting
    # contours; the thin centre wall no longer reads as a white outline.
    bpy.context.view_layer.objects.active = ob
    bevel = ob.modifiers.new("Continuous double-sided honed bevel", "BEVEL")
    bevel.width = 0.0045
    bevel.segments = 4
    bevel.limit_method = "ANGLE"
    bevel.angle_limit = 0.35
    bevel.material = 1
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(ob.data)
    bm.free()
    uv(ob)
    print("CDT_COMPONENT", index, "vertices", count, "faces", len(surface), "boundary", len(sides))

# Material batching keeps the detailed prop practical in-game.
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
    objects[0].name = "Widowmaker_" + name.replace("Widowmaker_", "")
bpy.ops.object.select_all(action="DESELECT")
for ob in bpy.context.scene.objects:
    ob.select_set(ob.type == "MESH")
path = os.path.join(OUT, "Widowmaker.glb")
bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True)
print("EXPORT_OK", path)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCES, "Widowmaker.blend"))

# Studio renders.
scene = bpy.context.scene
world = bpy.data.worlds.new("Neutral studio")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.22, 0.24, 0.27, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.65
scene.world = world
target = bpy.data.objects.new("Aim", None)
scene.collection.objects.link(target)
target.location = (0.08, 0, 0.40)
cam_data = bpy.data.cameras.new("Camera")
cam = bpy.data.objects.new("Camera", cam_data)
scene.collection.objects.link(cam)
cam.location = (0.85, -1.85, 0.72)
cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.type = "ORTHO"
cam.data.ortho_scale = 1.78
scene.camera = cam
for loc, energy, size, color in (((0.8, -0.9, 1.4), 165, 0.85, (1, 0.86, 0.72)),
                                 ((-0.75, -0.25, 0.65), 115, 0.75, (0.68, 0.82, 1)),
                                 ((0.4, 0.8, 0.8), 170, 0.7, (0.88, 0.93, 1))):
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
scene.render.filepath = os.path.join(OUT, "Widowmaker_preview.png")
bpy.ops.render.render(write_still=True)
print("PREVIEW_OK", scene.render.filepath)

cam.location = (0.06, -2.20, 0.74)
target.location = (0, 0, 0.78)
cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.ortho_scale = 1.25
scene.render.resolution_x = 1300
scene.render.resolution_y = 1200
scene.render.filepath = os.path.join(OUT, "Widowmaker_detail.png")
bpy.ops.render.render(write_still=True)
print("DETAIL_OK", scene.render.filepath)
