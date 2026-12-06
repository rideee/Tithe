"""Refined Penitent Hood for both rigs: cloth PBR and stitched hems.

Preserves the imported Ranger hood, skeleton and skinning; details bind to Head.
Run: blender.exe -b --factory-startup -P tools/refine_penitent_hood.py
"""
import bpy
import bmesh
import math
import os
import numpy as np
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHARS = os.path.join(ROOT, "assets", "characters")
PROPS = os.path.join(ROOT, "assets", "props")
TEX = os.path.join(CHARS, "textures")
SOURCES = os.path.join(ROOT, "tools", "model_sources")
os.makedirs(TEX, exist_ok=True)
os.makedirs(SOURCES, exist_ok=True)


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


def pbr(stem, albedo, height, rough, metallic=0.0, strength=0.35):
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
    bsdf.inputs["Specular IOR Level"].default_value = 0.20
    bsdf.inputs["Sheen Weight"].default_value = 0.035
    for suffix, socket in (("Albedo", "Base Color"), ("Roughness", "Roughness")):
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = maps[suffix]
        links.new(tex.outputs["Color"], bsdf.inputs[socket])
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = maps["Normal"]
    normal_node = nodes.new("ShaderNodeNormalMap")
    normal_node.inputs["Strength"].default_value = strength
    links.new(tex.outputs["Color"], normal_node.inputs["Color"])
    links.new(normal_node.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def materials():
    n, rng = 1024, np.random.default_rng(6006)
    broad, fine = noise(n, 15, rng), noise(n, 180, rng)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    weave = np.sin(x * math.pi) * np.sin(y * math.pi)
    weave = (weave + 1) * 0.5
    # Mid grey linen (the author wanted a lighter hood; 0.014 was near black, 0.30 nearly white).
    cloth_albedo = np.array([0.13, 0.12, 0.105])[None, None, :] * (0.78 + broad[:, :, None] * 0.18 + weave[:, :, None] * 0.10)
    cloth = pbr("PenitentHood_CharcoalCloth", cloth_albedo, weave * 0.10 + fine * 0.035,
                 0.84 + fine * 0.12, strength=0.38)
    return cloth


CLOTH = materials()


def simple(name, color, roughness=0.85):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular IOR Level"].default_value = 0.18
    return mat


THREAD = simple("PenitentHood_WaxedThread", (0.085, 0.073, 0.058), 0.88)


def reset():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def import_part(name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(CHARS, name + ".gltf"))
    new = set(bpy.data.objects) - before
    rig = next(o for o in new if o.type == "ARMATURE")
    meshes = [o for o in new if o.type == "MESH"]
    return rig, meshes


def bone_name(rig):
    return "Head" if "Head" in rig.data.bones else "head"


def bone_pos(rig):
    return rig.matrix_world @ rig.data.bones[bone_name(rig)].head_local


def bind(ob, rig):
    ob.parent = rig
    ob.matrix_parent_inverse.identity()
    group = ob.vertex_groups.new(name=bone_name(rig))
    group.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    mod = ob.modifiers.new("Skin", "ARMATURE")
    mod.object = rig
    return ob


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
    return bpy.context.object


def boundary_loops(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.normal_update()
    coords = {v.index: ob.matrix_world @ (v.co + v.normal * 0.0008) for v in bm.verts}
    adjacency = {}
    for edge in bm.edges:
        if edge.is_boundary:
            a, b = edge.verts[0].index, edge.verts[1].index
            adjacency.setdefault(a, []).append(b)
            adjacency.setdefault(b, []).append(a)
    visited = set()
    loops = []
    for start in adjacency:
        if start in visited:
            continue
        loop, current, previous = [], start, None
        for _ in range(len(adjacency) + 1):
            loop.append(coords[current])
            visited.add(current)
            choices = [v for v in adjacency[current] if v != previous]
            if not choices:
                break
            nxt = choices[0]
            if nxt == start:
                break
            previous, current = current, nxt
        if len(loop) > 4:
            loops.append(loop)
    bm.free()
    return loops


def build(gender):
    reset()
    rig, meshes = import_part(gender + "_Ranger_Head_Hood")
    loops = []
    for ob in meshes:
        ob.data.materials.clear()
        ob.data.materials.append(CLOTH)
        for poly in ob.data.polygons:
            poly.use_smooth = True
        bpy.context.view_layer.objects.active = ob
        sub = ob.modifiers.new("Tailored cloth smoothing", "SUBSURF")
        sub.levels = 2
        sub.render_levels = 2
        while ob.modifiers.find(sub.name) > 0:
            bpy.ops.object.modifier_move_up(modifier=sub.name)
        bpy.ops.object.modifier_apply(modifier=sub.name)
        loops.extend(boundary_loops(ob))
    head = bone_pos(rig)
    # Continuous seam cords and restrained running stitches along every real edge.
    for loop_index, loop in enumerate(loops):
        bind(curve("Hand-sewn hood edge", loop, 0.00085, THREAD, True), rig)
        for i in range(0, len(loop), 5):
            a, b = loop[i], loop[(i + 2) % len(loop)]
            tangent = (b - a).normalized()
            side = tangent.cross(Vector((0, 0, 1)))
            if side.length < 0.01:
                side = tangent.cross(Vector((0, 1, 0)))
            side.normalize()
            mid = (a + b) * 0.5
            bind(curve("Saddle stitch", [mid - side * 0.0014, mid + side * 0.0014], 0.00045, THREAD), rig)
    # No neck rope, knot or dangling cords: only the hood and its sewn details.
    # Join by material without losing the shared armature or vertex groups.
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
        objects[0].name = "PenitentHood_" + name.replace("PenitentHood_", "")
    # Export the skinned part using the established separate glTF + bin route.
    bpy.ops.object.select_all(action="DESELECT")
    for ob in bpy.context.scene.objects:
        ob.select_set(ob.type in {"MESH", "ARMATURE"})
    path = os.path.join(CHARS, "PenitentHood_" + gender + ".gltf")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE",
                              use_selection=True, export_animations=False)
    print("EXPORT_OK", path)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCES, "PenitentHood_" + gender + ".blend"))
    render(gender, head)


def render(gender, head):
    scene = bpy.context.scene
    world = bpy.data.worlds.new("Neutral studio")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.20, 0.22, 0.25, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.65
    scene.world = world
    target = bpy.data.objects.new("Aim", None)
    scene.collection.objects.link(target)
    target.location = (0, 0.015, head.z - 0.015)
    data = bpy.data.cameras.new("Camera")
    cam = bpy.data.objects.new("Camera", data)
    scene.collection.objects.link(cam)
    cam.location = (0.48, 1.05, head.z + 0.16)
    cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 0.60
    scene.camera = cam
    for loc, energy, size, color in (((0.40, 0.60, head.z + 0.55), 65, 0.40, (1, 0.89, 0.76)),
                                     ((-0.45, 0.10, head.z + 0.15), 45, 0.35, (0.72, 0.82, 1)),
                                     ((0.20, -0.45, head.z + 0.20), 70, 0.35, (0.90, 0.94, 1))):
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
    scene.render.resolution_y = 1200
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = os.path.join(PROPS, "PenitentHood_" + gender + "_preview.png")
    bpy.ops.render.render(write_still=True)
    print("PREVIEW_OK", scene.render.filepath)
    target.location = (head.x + 0.025, head.y + 0.105, head.z - 0.13)
    cam.location = (0.23, 0.80, head.z - 0.03)
    cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.ortho_scale = 0.25
    scene.render.resolution_x = 1200
    scene.render.resolution_y = 1100
    scene.render.filepath = os.path.join(PROPS, "PenitentHood_" + gender + "_detail.png")
    bpy.ops.render.render(write_still=True)
    print("DETAIL_OK", scene.render.filepath)


for gender in ("Male", "Female"):
    print("BUILD", gender)
    build(gender)
print("ALL_DONE")
