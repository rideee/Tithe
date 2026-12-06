"""Higher-detail Gravedigger's Boots with straps, stitching and PBR materials.

Run: blender.exe -b --factory-startup -P tools/refine_gravediggers_boots.py
Replaces only GravediggersBoots_Male/Female; other legendaries are untouched.
"""
import bpy
import math
import json
import os
import random
import numpy as np
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHARS = os.path.join(ROOT, "assets", "characters")
PROPS = os.path.join(ROOT, "assets", "props")
SOURCES = os.path.join(ROOT, "tools", "model_sources")
TEXTURES = os.path.join(CHARS, "textures")
os.makedirs(TEXTURES, exist_ok=True)


def reset():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat)


def value_noise(n, cells, rng):
    grid = rng.random((cells + 1, cells + 1)).astype(np.float32)
    coords = np.linspace(0, cells - 0.001, n)
    lo = coords.astype(np.int32)
    frac = coords - lo
    frac = frac * frac * (3 - 2 * frac)
    a = grid[lo[:, None], lo[None, :]]
    b = grid[lo[:, None] + 1, lo[None, :]]
    c = grid[lo[:, None], lo[None, :] + 1]
    d = grid[lo[:, None] + 1, lo[None, :] + 1]
    return (a * (1 - frac[None, :]) + b * frac[None, :]) * (1 - frac[:, None]) + (c * (1 - frac[None, :]) + d * frac[None, :]) * frac[:, None]


def save_image(name, rgb, noncolor=False):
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
    image.filepath_raw = os.path.join(TEXTURES, name + ".png")
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image


def material_maps(stem, albedo, height, roughness, metallic):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 1.4
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 1.4
    normal = np.stack((-dx, -dy, np.ones_like(height)), axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    maps = {
        "albedo": save_image(stem + "_Albedo", albedo),
        "normal": save_image(stem + "_Normal", normal * 0.5 + 0.5, True),
        "roughness": save_image(stem + "_Roughness", np.repeat(roughness[:, :, None], 3, 2), True),
    }
    mat = bpy.data.materials.new(stem)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    for key, socket in (("albedo", "Base Color"), ("roughness", "Roughness")):
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = maps[key]
        links.new(tex.outputs["Color"], bsdf.inputs[socket])
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = maps["normal"]
    normal_node = nodes.new("ShaderNodeNormalMap")
    normal_node.inputs["Strength"].default_value = 0.4
    links.new(tex.outputs["Color"], normal_node.inputs["Color"])
    links.new(normal_node.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_materials():
    n, rng = 1024, np.random.default_rng(904)
    coarse = value_noise(n, 9, rng)
    middle = value_noise(n, 42, rng)
    fine = value_noise(n, 220, rng)
    pores = rng.random((n, n)).astype(np.float32)
    height = coarse * 0.025 + middle * 0.06 + fine * 0.12 + pores * 0.035
    wear = np.clip((coarse - 0.57) * 1.9, 0, 0.5)
    base = np.array([0.17, 0.075, 0.028])
    albedo = base[None, None, :] * (0.72 + 0.40 * middle[:, :, None])
    albedo += wear[:, :, None] * np.array([0.10, 0.066, 0.031])
    # Small irregular pale scratches and darker creases.
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    scratch = np.clip((np.sin(x * 117 + y * 61 + middle * 4) - 0.985) * 45, 0, 1)
    albedo += scratch[:, :, None] * np.array([0.09, 0.065, 0.04])
    height -= scratch * 0.08
    rough = 0.58 + middle * 0.22 + fine * 0.10 - wear * 0.18
    leather = material_maps("Gravediggers_Leather", albedo, height, rough, 0.0)

    n, rng = 512, np.random.default_rng(905)
    low = value_noise(n, 10, rng)
    noise = value_noise(n, 65, rng)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    rust = np.clip((low + noise * 0.35 - 0.62) * 2.2, 0, 0.72)
    albedo = np.ones((n, n, 3), dtype=np.float32) * np.array([0.13, 0.15, 0.17])
    albedo = albedo * (1 - rust[:, :, None]) + np.array([0.23, 0.085, 0.027]) * rust[:, :, None]
    scratches = np.clip((np.sin(x * 183 + y * 71) - 0.95) * 14, 0, 1)
    albedo += scratches[:, :, None] * 0.11
    height = noise * 0.13 + rust * 0.14 - scratches * 0.08
    rough = 0.38 + rust * 0.45 + noise * 0.14
    iron = material_maps("Gravediggers_Iron", albedo, height, rough, 0.78)
    return leather, iron


# Tints of tinted_pbr materials: the glTF exporter drops the multiply node, so
# tint_exported_materials() writes them as base colour factors.
TINTS = {}


def tint_exported_materials(path):
    with open(path, encoding="utf-8") as file:
        gltf = json.load(file)
    for material in gltf.get("materials", []):
        if material.get("name") in TINTS:
            pbr = material.setdefault("pbrMetallicRoughness", {})
            pbr["baseColorFactor"] = [*TINTS[material["name"]], 1.0]
    with open(path, "w", encoding="utf-8") as file:
        # The exporter's own layout, so that the diff shows only the tints.
        file.write(json.dumps(gltf, indent=chr(9), separators=(",", ":")) + chr(10))


def tinted_pbr(source, name, tint, roughness, metallic):
    TINTS[name] = list(tint)
    mat = source.copy()
    mat.name = name
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    base_link = bsdf.inputs["Base Color"].links[0]
    source_socket = base_link.from_socket
    multiply = nodes.new("ShaderNodeMixRGB")
    multiply.blend_type = "MULTIPLY"
    multiply.inputs[0].default_value = 1.0
    multiply.inputs[2].default_value = (*tint, 1)
    links.new(source_socket, multiply.inputs[1])
    links.new(multiply.outputs[0], bsdf.inputs["Base Color"])
    for link in list(bsdf.inputs["Roughness"].links):
        links.remove(link)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def blacken_original_accessories(mat):
    """Use the source UV masks to isolate the original cuffs, bands and fittings."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    original = nodes.new("ShaderNodeTexImage")
    original.image = bpy.data.images.load(os.path.join(CHARS, "T_Ranger_BaseColor.png"), check_existing=True)
    luminance = nodes.new("ShaderNodeRGBToBW")
    links.new(original.outputs["Color"], luminance.inputs[0])
    dark = nodes.new("ShaderNodeMath")
    dark.operation = "LESS_THAN"
    dark.inputs[1].default_value = 0.045
    links.new(luminance.outputs[0], dark.inputs[0])
    orm = nodes.new("ShaderNodeTexImage")
    orm.image = bpy.data.images.load(os.path.join(CHARS, "T_Ranger_ORM.png"), check_existing=True)
    orm.image.colorspace_settings.name = "Non-Color"
    channels = nodes.new("ShaderNodeSeparateColor")
    links.new(orm.outputs["Color"], channels.inputs[0])
    metal = nodes.new("ShaderNodeMath")
    metal.operation = "GREATER_THAN"
    metal.inputs[1].default_value = 0.35
    links.new(channels.outputs["Blue"], metal.inputs[0])
    mask = nodes.new("ShaderNodeMath")
    mask.operation = "MAXIMUM"
    links.new(dark.outputs[0], mask.inputs[0])
    links.new(metal.outputs[0], mask.inputs[1])
    color = nodes.new("ShaderNodeMixRGB")
    color.blend_type = "MIX"
    links.new(mask.outputs[0], color.inputs[0])
    links.new(bsdf.inputs["Base Color"].links[0].from_socket, color.inputs[1])
    color.inputs[2].default_value = (0.006, 0.007, 0.008, 1)
    links.new(color.outputs[0], bsdf.inputs["Base Color"])
    rough = nodes.new("ShaderNodeMixRGB")
    links.new(mask.outputs[0], rough.inputs[0])
    links.new(bsdf.inputs["Roughness"].links[0].from_socket, rough.inputs[1])
    rough.inputs[2].default_value = (0.78, 0.78, 0.78, 1)
    links.new(rough.outputs[0], bsdf.inputs["Roughness"])
    metallic = nodes.new("ShaderNodeMath")
    metallic.operation = "MULTIPLY"
    metallic.inputs[1].default_value = 0.42
    links.new(metal.outputs[0], metallic.inputs[0])
    links.new(metallic.outputs[0], bsdf.inputs["Metallic"])


def plain(name, color, metallic=0, roughness=0.8):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def import_part(name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(CHARS, name + ".gltf"))
    new = set(bpy.data.objects) - before
    rig = next(o for o in new if o.type == "ARMATURE")
    meshes = []
    for ob in new:
        if ob.type == "MESH" and ob.name.startswith("Icosphere"):
            bpy.data.objects.remove(ob, do_unlink=True)
        elif ob.type == "MESH":
            meshes.append(ob)
    return rig, meshes


def bone_pos(rig, name):
    return rig.matrix_world @ rig.data.bones[name].head_local


def bind(ob, rig, bone):
    ob.parent = rig
    ob.matrix_parent_inverse.identity()
    group = ob.vertex_groups.new(name=bone)
    group.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    mod = ob.modifiers.new("Skin", "ARMATURE")
    mod.object = rig
    return ob


def assign_uv(ob):
    mesh = ob.data
    uv = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        axis = max(range(3), key=lambda i: abs(poly.normal[i]))
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            uv.data[li].uv = (co.x * 12 + co.y * 4, (co.z if axis != 2 else co.y) * 12)


def mesh_object(name, verts, faces, mat, rig, bone, smooth=True):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(mat)
    assign_uv(ob)
    for poly in mesh.polygons:
        poly.use_smooth = smooth
    bind(ob, rig, bone)
    return ob


def curve(name, points, radius, mat, rig, bone, cyclic=False):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.bevel_depth = radius
    data.bevel_resolution = 2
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
    bind(bpy.context.object, rig, bone)
    return bpy.context.object


def box(name, loc, dims, mat, rig, bone, bevel=0.001):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    ob = bpy.context.object
    ob.name = name
    ob.scale = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ob.data.materials.append(mat)
    assign_uv(ob)
    if bevel:
        mod = ob.modifiers.new("Soft edges", "BEVEL")
        mod.width, mod.segments = bevel, 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    bind(ob, rig, bone)
    return ob


def rivet(loc, mat, rig, bone, radius=0.003):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, radius=radius, location=loc)
    ob = bpy.context.object
    ob.name = "Hammered rivet"
    ob.scale = (1, 1, 0.45)
    ob.data.materials.append(mat)
    for p in ob.data.polygons:
        p.use_smooth = True
    bind(ob, rig, bone)
    return ob


def strap(foot, zoff, rx, ry, mat, rig, bone):
    verts, faces = [], []
    segments = 48
    half_h = 0.009
    for z in (-half_h, half_h):
        for outer in (True, False):
            for i in range(segments):
                a = i * math.tau / segments
                verts.append((foot.x + (rx if outer else rx - 0.004) * math.cos(a),
                              foot.y + 0.010 + (ry if outer else ry - 0.004) * math.sin(a),
                              foot.z + zoff + z))
    for i in range(segments):
        j = (i + 1) % segments
        faces.extend([(i, j, segments + j, segments + i),
                      (2 * segments + i, 3 * segments + i, 3 * segments + j, 2 * segments + j),
                      (i, 2 * segments + i, 2 * segments + j, j),
                      (segments + i, segments + j, 3 * segments + j, 3 * segments + i)])
    return mesh_object("Flat leather strap", verts, faces, mat, rig, bone)


def toe_plate(foot, mat, rig, bone):
    # Curved sheet following the toe box; no sphere or hidden ball geometry.
    verts, faces = [], []
    rows, cols = 7, 16
    for row in range(rows):
        t = row / (rows - 1)
        y = foot.y - 0.168 + t * 0.105
        width = 0.036 + 0.020 * math.sin(t * math.pi / 2)
        base = foot.z - 0.044 + t * 0.022
        rise = 0.012 + t * 0.008
        for col in range(cols + 1):
            a = col * math.pi / cols
            verts.append((foot.x + width * math.cos(a), y, base + rise * math.sin(a)))
    for row in range(rows - 1):
        for col in range(cols):
            a = row * (cols + 1) + col
            faces.append((a, a + 1, a + cols + 2, a + cols + 1))
    ob = mesh_object("Fitted iron toe plate", verts, faces, mat, rig, bone)
    solid = ob.modifiers.new("Two millimetre plate", "SOLIDIFY")
    solid.thickness = 0.002
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier=solid.name)
    for x in (-0.040, -0.020, 0, 0.020, 0.040):
        z = foot.z - 0.022 + 0.020 * math.sqrt(max(0, 1 - (x / 0.057) ** 2))
        rivet((foot.x + x, foot.y - 0.066, z + 0.001), mat, rig, bone, 0.0022)
    return ob


def buckle(foot, zoff, sign, mat, rig, bone):
    x = foot.x + sign * 0.050
    y, z = foot.y + 0.005, foot.z + zoff
    # Frame lies on the outside of the shaft, in the YZ plane.
    for yy in (-0.014, 0.014):
        box("Buckle horizontal", (x, y + yy, z), (0.006, 0.004, 0.025), mat, rig, bone)
    for zz in (-0.011, 0.011):
        box("Buckle vertical", (x, y, z + zz), (0.006, 0.032, 0.004), mat, rig, bone)
    box("Buckle tongue", (x + sign * 0.002, y, z), (0.005, 0.027, 0.0025), mat, rig, bone, 0.0005)


def refine_base(meshes, leather, accessory_mat):
    for ob in meshes:
        mesh = ob.data
        # Large connected shells form the leather boot bodies. Smaller islands
        # are ankle bands, toe trims and fittings; the upper cuff is height-masked.
        adjacency = [set() for _ in mesh.vertices]
        for edge in mesh.edges:
            a, b = edge.vertices
            adjacency[a].add(b)
            adjacency[b].add(a)
        remaining = set(range(len(mesh.vertices)))
        components = []
        while remaining:
            seed = remaining.pop()
            stack, ids = [seed], {seed}
            while stack:
                i = stack.pop()
                for j in adjacency[i]:
                    if j in remaining:
                        remaining.remove(j)
                        ids.add(j)
                        stack.append(j)
            components.append(ids)
        body_vertices = set().union(*(ids for ids in components if len(ids) >= 100)) if components else set()
        mesh.materials.clear()
        mesh.materials.append(leather)
        mesh.materials.append(accessory_mat)
        for poly in mesh.polygons:
            is_upper_cuff = poly.center.z > 0.343
            poly.material_index = 0 if poly.vertices[0] in body_vertices and not is_upper_cuff else 1
            poly.use_smooth = True
        sub = ob.modifiers.new("Refined leather silhouette", "SUBSURF")
        sub.levels = sub.render_levels = 2
        bpy.context.view_layer.objects.active = ob
        while ob.modifiers.find(sub.name) > 0:
            bpy.ops.object.modifier_move_up(modifier=sub.name)
        bpy.ops.object.modifier_apply(modifier=sub.name)


def batch_by_material(rig):
    # Convert curve bevels and apply non-armature modifiers before batching.
    for ob in list(bpy.context.scene.objects):
        if ob.type != "MESH":
            continue
        bpy.context.view_layer.objects.active = ob
        for mod in list(ob.modifiers):
            if mod.type != "ARMATURE":
                bpy.ops.object.modifier_apply(modifier=mod.name)
    groups = {}
    for ob in list(bpy.context.scene.objects):
        if ob.type == "MESH":
            if not ob.data.materials or ob.data.materials[0] is None:
                print("MISSING_MATERIAL", ob.name, "— assigning leather")
                ob.data.materials.clear()
                ob.data.materials.append(bpy.data.materials["Gravediggers_Leather"])
            groups.setdefault(ob.data.materials[0].name, []).append(ob)
    for name, objects in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for ob in objects:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        if len(objects) > 1:
            bpy.ops.object.join()
        objects[0].name = "Boots_" + name.replace(" ", "_")


def build(gender, leather, iron, thread, bone_mat):
    strap_mat = tinted_pbr(leather, "Matte black leather", (0.055, 0.055, 0.055), 0.86, 0.0)
    hardware_mat = tinted_pbr(iron, "Matte blackened iron", (0.10, 0.10, 0.10), 0.80, 0.32)
    part = gender + ("_Ranger_Feet_Boots" if gender == "Male" else "_Ranger_Feet")
    rig, meshes = import_part(part)
    refine_base(meshes, leather, strap_mat)
    for side in ("l", "r"):
        foot = bone_pos(rig, "foot_" + side)
        bone = "foot_" + side
        sign = 1 if side == "l" else -1
        for zoff, rx, ry in ((0.025, 0.048, 0.043), (0.095, 0.050, 0.044), (0.165, 0.052, 0.045)):
            strap(foot, zoff, rx, ry, strap_mat, rig, bone)
            buckle(foot, zoff, sign, hardware_mat, rig, bone)
            # Individual saddle stitches along the visible front half of each strap.
            for i in range(17):
                a = math.pi + i * math.pi / 16
                for edge in (-0.0055, 0.0055):
                    points = []
                    for da in (-0.018, 0.018):
                        points.append((foot.x + (rx + 0.001) * math.cos(a + da),
                                       foot.y + 0.010 + (ry + 0.001) * math.sin(a + da),
                                       foot.z + zoff + edge))
                    curve("Waxed saddle stitch", points, 0.00045, thread, rig, bone)
        # Two vamp seams lead naturally from the toe plate towards the ankle.
        for sign_x in (-1, 1):
            points = []
            for i in range(12):
                t = i / 11
                points.append((foot.x + sign_x * (0.043 - t * 0.015), foot.y - 0.06 + t * 0.10,
                               foot.z - 0.012 + t * 0.018))
            curve("Vamp seam", points, 0.0008, thread, rig, bone)
        # Small aged bone tag, attached flush to the outside rather than floating.
        x = foot.x + sign * 0.053
        curve("Token cord", [(x, foot.y + 0.018, foot.z + 0.16),
                             (x + sign * 0.004, foot.y + 0.018, foot.z + 0.11)], 0.0015, thread, rig, bone)
        box("Carved grave token", (x + sign * 0.004, foot.y + 0.018, foot.z + 0.102),
            (0.006, 0.016, 0.030), bone_mat, rig, bone, 0.003)
    batch_by_material(rig)
    for ob in bpy.context.scene.objects:
        ob.select_set(ob.type in {"MESH", "ARMATURE"})
    path = os.path.join(CHARS, "GravediggersBoots_" + gender + ".gltf")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", use_selection=True,
                              export_animations=False, export_texture_dir="textures")
    tint_exported_materials(path)
    print("BOOTS_EXPORTED", gender, path)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCES, "GravediggersBoots_" + gender + ".blend"))
    render_preview(gender)


def render_preview(gender):
    scene = bpy.context.scene
    ground = plain("Preview ground", (0.045, 0.052, 0.05), 0, 0.95)
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -0.008))
    bpy.context.object.data.materials.append(ground)
    target = bpy.data.objects.new("Aim", None)
    scene.collection.objects.link(target)
    target.location = (0, -0.04, 0.30)
    cam_data = bpy.data.cameras.new("Camera")
    cam = bpy.data.objects.new("Camera", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (0.66, -1.10, 0.64)
    cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 0.78
    scene.camera = cam
    world = bpy.data.worlds.new("Neutral")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.13, 0.15, 0.17, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.5
    scene.world = world
    for loc, energy, size, color in (((1.1, -1.5, 1.8), 95, 1.0, (1, 0.86, 0.70)),
                                     ((-1.2, -0.4, 1.0), 70, 0.9, (0.72, 0.83, 1)),
                                     ((0.2, 1.0, 1.4), 110, 0.8, (0.86, 0.92, 1))):
        data = bpy.data.lights.new("Studio light", "AREA")
        data.energy, data.shape, data.size, data.color = energy, "DISK", size, color
        ob = bpy.data.objects.new("Studio light", data)
        scene.collection.objects.link(ob)
        ob.location = loc
        ob.rotation_euler = (target.location - ob.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 64
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1000
    scene.render.resolution_y = 1000
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = os.path.join(PROPS, "GravediggersBoots_" + gender + "_preview.png")
    bpy.ops.render.render(write_still=True)
    print("BOOTS_PREVIEW", scene.render.filepath)


reset()
leather, iron = make_materials()
thread = plain("Black waxed thread", (0.025, 0.025, 0.022), 0, 0.90)
bone_mat = plain("Blackened token", (0.018, 0.018, 0.016), 0, 0.82)
for gender in ("Male", "Female"):
    # Materials were removed by reset, so reload their node setup from generated maps.
    if gender == "Female":
        reset()
        def reload_pbr(stem, metallic):
            mat = bpy.data.materials.new(stem)
            mat.use_nodes = True
            nodes, links = mat.node_tree.nodes, mat.node_tree.links
            bsdf = nodes.get("Principled BSDF")
            bsdf.inputs["Metallic"].default_value = metallic
            for suffix, socket in (("Albedo", "Base Color"), ("Roughness", "Roughness")):
                tex = nodes.new("ShaderNodeTexImage")
                tex.image = bpy.data.images.load(os.path.join(TEXTURES, stem + "_" + suffix + ".png"), check_existing=True)
                links.new(tex.outputs["Color"], bsdf.inputs[socket])
            tex = nodes.new("ShaderNodeTexImage")
            tex.image = bpy.data.images.load(os.path.join(TEXTURES, stem + "_Normal.png"), check_existing=True)
            tex.image.colorspace_settings.name = "Non-Color"
            normal = nodes.new("ShaderNodeNormalMap")
            normal.inputs["Strength"].default_value = 0.4
            links.new(tex.outputs["Color"], normal.inputs["Color"])
            links.new(normal.outputs["Normal"], bsdf.inputs["Normal"])
            return mat
        leather = reload_pbr("Gravediggers_Leather", 0)
        iron = reload_pbr("Gravediggers_Iron", 0.78)
        thread = plain("Black waxed thread", (0.025, 0.025, 0.022), 0, 0.90)
        bone_mat = plain("Blackened token", (0.018, 0.018, 0.016), 0, 0.82)
    build(gender, leather, iron, thread, bone_mat)
print("GRAVEDIGGERS_REFINED")
