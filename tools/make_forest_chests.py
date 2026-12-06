"""Three original game-ready forest chests for Tithe.

Run with Blender 5.x:
  blender.exe -b --factory-startup -P tools/make_forest_chests.py

Each GLB has a Body and a separate Lid_Pivot at the rear hinges. The included
Open action rotates the lid from 0 to -105 degrees around local X. All chests
use metres, Blender Z-up (Godot Y-up on glTF export), and a 1.10 x 0.68 m base.
"""
import bpy
import math
import os
import random
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "props", "chests")
TEX = os.path.join(OUT, "textures")
SOURCE = os.path.join(ROOT, "tools", "chest_sources")
os.makedirs(TEX, exist_ok=True)
os.makedirs(SOURCE, exist_ok=True)
W, D = 1.10, 0.68
BODY_TOP = 0.66
LID_TOP = 0.74
HINGE = (0.0, D / 2 + 0.018, BODY_TOP)
TAU = math.tau


def reset():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for block in list(bpy.data.materials):
        bpy.data.materials.remove(block)
    for block in list(bpy.data.actions):
        bpy.data.actions.remove(block)
    for block in list(bpy.data.images):
        if block.name != "Render Result":
            bpy.data.images.remove(block)


def save_image(name, rgb, noncolor=False):
    height, width = rgb.shape[:2]
    rgba = np.ones((height, width, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(rgb, 0, 1)
    image = bpy.data.images.new(name, width=width, height=height, alpha=True)
    image.colorspace_settings.name = "Non-Color" if noncolor else "sRGB"
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = os.path.join(TEX, name + ".png")
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image


def wood_maps(kind, seed):
    rng = np.random.default_rng(seed)
    n = 1024
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    warp = y + 0.018 * np.sin(x * 10 + seed) + 0.006 * np.sin(x * 34 + y * 9)
    knots = np.zeros_like(x)
    for _ in range(6):
        cx, cy = rng.random(2)
        dx = (x - cx) * 1.3
        dy = (y - cy) * 5.0
        r2 = dx * dx + dy * dy
        knots += np.exp(-r2 * 28) * np.sin(np.sqrt(r2 + 0.0001) * 95)
    grain = (np.sin(warp * 210 + knots * 3) * 0.5 + 0.5)
    fine = np.sin(warp * 760 + np.sin(x * 14) * 2) * 0.5 + 0.5
    broad = np.sin(warp * 42 + seed) * 0.5 + 0.5
    height = 0.36 * grain + 0.13 * fine + 0.12 * broad + 0.12 * knots
    base = {
        "Clean": np.array([0.64, 0.43, 0.23]),
        "Mossy": np.array([0.16, 0.115, 0.065]),
        "Heavy": np.array([0.19, 0.095, 0.042]),
    }[kind]
    value = 0.76 + 0.22 * grain + 0.08 * fine + 0.08 * broad
    albedo = base[None, None, :] * value[:, :, None]
    rough = np.full_like(x, 0.68) + grain * 0.12
    if kind == "Clean":
        # Freshly sawn pale fibres, no dirt mask.
        albedo += (fine[:, :, None] - 0.5) * np.array([0.055, 0.045, 0.025])
    elif kind == "Mossy":
        soil = np.clip(0.46 + 0.23 * np.sin(x * 15 + y * 8) + 0.18 * np.sin(x * 31 - y * 17), 0, 1)
        mud = np.clip((soil - 0.44) * 2.8, 0, 0.82)
        albedo = albedo * (1 - mud[:, :, None]) + np.array([0.095, 0.068, 0.038]) * mud[:, :, None]
        moss = np.clip((np.sin(x * 23 + y * 19) + np.sin(x * 41 - y * 27) - 1.15) * 0.65, 0, 0.72)
        albedo = albedo * (1 - moss[:, :, None]) + np.array([0.15, 0.22, 0.055]) * moss[:, :, None]
        height -= mud * 0.1
        rough = 0.82 + mud * 0.15
    else:
        # Pale dust settles in scratches; darker scored lines expose rough wood.
        dust = np.clip(0.52 + 0.22 * np.sin(x * 11 - y * 13) + 0.15 * np.sin(x * 37 + y * 5), 0, 1)
        scratches = np.clip((np.sin(x * 145 + y * 53) - 0.94) * 12, 0, 1)
        albedo += dust[:, :, None] * np.array([0.055, 0.047, 0.033])
        albedo -= scratches[:, :, None] * np.array([0.085, 0.065, 0.04])
        height -= scratches * 0.12
        rough = 0.66 + dust * 0.2 + scratches * 0.1
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 4.5
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 4.5
    normal = np.stack((-dx, -dy, np.ones_like(x)), axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    stem = kind + "_Wood"
    return {
        "albedo": save_image(stem + "_Albedo", albedo),
        "normal": save_image(stem + "_Normal", normal * 0.5 + 0.5, True),
        "roughness": save_image(stem + "_Roughness", np.repeat(rough[:, :, None], 3, 2), True),
    }


def metal_maps(kind, seed):
    rng = np.random.default_rng(seed)
    n = 512
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    noise = rng.random((n, n)).astype(np.float32)
    low = np.sin(x * 19 + y * 13) * 0.25 + np.sin(x * 43 - y * 31) * 0.15 + 0.5
    if kind == "Rust":
        mask = np.clip((low + noise * 0.34 - 0.52) * 2.5, 0, 1)
        albedo = np.array([0.12, 0.135, 0.14])[None, None, :] * (1 - mask[:, :, None])
        albedo += np.array([0.34, 0.125, 0.035])[None, None, :] * mask[:, :, None]
        height = noise * 0.18 + mask * 0.28
        rough = 0.48 + mask * 0.46
    else:
        scratches = np.clip((np.sin(x * 170 + y * 38) - 0.92) * 10, 0, 1)
        albedo = np.ones((n, n, 3), dtype=np.float32) * np.array([0.16, 0.18, 0.20])
        albedo += low[:, :, None] * 0.055 + scratches[:, :, None] * 0.10
        height = noise * 0.04 - scratches * 0.16
        rough = 0.38 + low * 0.16 + scratches * 0.22
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 3.0
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 3.0
    normal = np.stack((-dx, -dy, np.ones_like(x)), axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    stem = kind + "_Metal"
    return {
        "albedo": save_image(stem + "_Albedo", albedo),
        "normal": save_image(stem + "_Normal", normal * 0.5 + 0.5, True),
        "roughness": save_image(stem + "_Roughness", np.repeat(rough[:, :, None], 3, 2), True),
    }


def pbr_material(name, maps, metallic):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    for key, socket in (("albedo", "Base Color"), ("roughness", "Roughness")):
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = maps[key]
        links.new(tex.outputs["Color"], bsdf.inputs[socket])
    normal_tex = nodes.new("ShaderNodeTexImage")
    normal_tex.image = maps["normal"]
    normal = nodes.new("ShaderNodeNormalMap")
    normal.inputs["Strength"].default_value = 0.75
    links.new(normal_tex.outputs["Color"], normal.inputs["Color"])
    links.new(normal.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def plain_material(name, color, metallic=0.0, roughness=0.8):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def assign_uv(ob, offset=(0, 0)):
    mesh = ob.data
    uv = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        axis = max(range(3), key=lambda i: abs(poly.normal[i]))
        for loop_index in poly.loop_indices:
            co = mesh.vertices[mesh.loops[loop_index].vertex_index].co
            if axis == 0:
                u, v = co.y * 2.2, co.z * 2.2
            else:
                u = co.x * 1.8
                v = (co.y if axis == 2 else co.z) * 2.2
            uv.data[loop_index].uv = (u + offset[0], v + offset[1])


def finish(ob, mat, parent, bevel=0.0, uv_offset=(0, 0)):
    ob.data.materials.append(mat)
    assign_uv(ob, uv_offset)
    if bevel:
        mod = ob.modifiers.new("Small worn edges", "BEVEL")
        mod.width = bevel
        mod.segments = 1
        mod = ob.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    world = ob.matrix_world.copy()
    ob.parent = parent
    ob.matrix_world = world
    return ob


def box(name, loc, dims, mat, parent, bevel=0.004, rot=None, uv_offset=(0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    ob = bpy.context.object
    ob.name = name
    ob.scale = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if rot:
        ob.rotation_euler = rot
    bpy.context.view_layer.update()
    return finish(ob, mat, parent, bevel, uv_offset)


def cylinder(name, loc, radius, depth, mat, parent, rot=(0, 0, 0), vertices=10):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rot)
    ob = bpy.context.object
    ob.name = name
    bpy.context.view_layer.update()
    return finish(ob, mat, parent, 0.001)


def blob(name, loc, scale, mat, parent, seed):
    rng = random.Random(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1, location=loc)
    ob = bpy.context.object
    ob.name = name
    for v in ob.data.vertices:
        v.co *= rng.uniform(0.82, 1.16)
    ob.scale = scale
    for poly in ob.data.polygons:
        poly.use_smooth = True
    bpy.context.view_layer.update()
    return finish(ob, mat, parent)


def nail(name, x, y, z, mat, parent, back=False):
    return cylinder(name, (x, y, z), 0.009, 0.009, mat, parent,
                    (math.pi / 2, 0, 0), 8)


def join_by_material(parent):
    """Batch static pieces without merging the animated lid into the body."""
    groups = {}
    for ob in list(parent.children):
        if ob.type != "MESH":
            continue
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        for modifier in list(ob.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
        groups.setdefault(ob.data.materials[0].name, []).append(ob)
    for material_name, objects in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for ob in objects:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        if len(objects) > 1:
            bpy.ops.object.join()
        objects[0].name = parent.name + "_" + material_name.replace(" ", "_")


def make_chest(kind, wood, metal, accent, moss=None, mud=None):
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    root = bpy.data.objects.new("ForestChest_" + kind, None)
    scene.collection.objects.link(root)
    body = bpy.data.objects.new("Body", None)
    scene.collection.objects.link(body)
    body.parent = root
    lid = bpy.data.objects.new("Lid_Pivot", None)
    scene.collection.objects.link(lid)
    lid.parent = root
    lid.location = HINGE
    lid.empty_display_type = "ARROWS"
    lid.empty_display_size = 0.16
    lid["description"] = "Rear hinge pivot; rotate local X from 0 to -105 degrees to open."
    lid["open_angle_degrees"] = -105.0
    bpy.context.view_layer.update()

    thick = {"Clean": 0.034, "Mossy": 0.044, "Heavy": 0.060}[kind]
    bevel = {"Clean": 0.003, "Mossy": 0.007, "Heavy": 0.006}[kind]
    rng = random.Random(120 + len(kind))
    rows = 5
    row_h = (BODY_TOP - 0.05) / rows
    # Horizontal front and rear planks.
    for side in (-1, 1):
        for row in range(rows):
            z = 0.05 + row_h * (row + 0.5)
            warp = rng.uniform(-0.005, 0.005) if kind == "Mossy" else 0
            ob = box(kind + " front/back plank", (warp, side * (D / 2 - thick / 2), z),
                     (W - 0.035, thick, row_h - 0.007), wood, body, bevel,
                     uv_offset=(rng.random(), rng.random()))
            if kind == "Mossy":
                ob.rotation_euler.y = rng.uniform(-0.008, 0.008)
            for x in (-W * 0.39, W * 0.39):
                nail("Square iron nail", x, side * (D / 2 + 0.005), z, metal, body)
    # Side planks; local X grain follows the depth of the chest.
    for side in (-1, 1):
        for row in range(rows):
            z = 0.05 + row_h * (row + 0.5)
            box(kind + " side plank", (side * (W / 2 - thick / 2), 0, z),
                (D - 0.02, thick, row_h - 0.007), wood, body, bevel,
                (0, 0, math.pi / 2), (rng.random(), rng.random()))
            for y in (-D * 0.32, D * 0.32):
                cylinder("Side nail", (side * (W / 2 + 0.005), y, z), 0.009, 0.009,
                         metal, body, (0, math.pi / 2, 0), 8)
    box("Inset floor", (0, 0, 0.045), (W - 0.06, D - 0.06, 0.055), wood, body, bevel)

    # Separate lid, all geometry preserved in world space then parented to the hinge.
    lid_boards = 4
    for i in range(lid_boards):
        strip = D / lid_boards
        y = -D / 2 + strip * (i + 0.5)
        z = BODY_TOP + (LID_TOP - BODY_TOP) / 2
        warp = rng.uniform(-0.004, 0.004) if kind == "Mossy" else 0
        box(kind + " lid plank", (0, y, z + warp),
            (W, strip - 0.006, LID_TOP - BODY_TOP), wood, lid, bevel,
            uv_offset=(rng.random(), rng.random()))
        for x in (-W * 0.40, W * 0.40):
            cylinder("Lid nail", (x, y, LID_TOP + 0.004), 0.009, 0.008,
                     metal, lid, (0, 0, 0), 8)
    # End caps hide the plank ends and strengthen the silhouette.
    for x in (-W / 2 + 0.022, W / 2 - 0.022):
        box("Lid end cap", (x, 0, BODY_TOP + 0.035), (0.044, D + 0.012, 0.07),
            wood, lid, bevel)

    # Rear hinge barrels sit exactly on the pivot line.
    for x in (-0.32, 0.32):
        cylinder("Rear hinge barrel", (x, HINGE[1], HINGE[2]), 0.022, 0.13,
                 metal, body, (0, math.pi / 2, 0), 12)
        box("Rear hinge body leaf", (x, D / 2 + 0.009, BODY_TOP - 0.07),
            (0.105, 0.015, 0.14), metal, body, 0.003)
        box("Rear hinge lid leaf", (x, D / 2 - 0.055, LID_TOP + 0.006),
            (0.105, 0.15, 0.014), metal, lid, 0.003)

    if kind == "Clean":
        # Small natural wooden toggle, deliberately no grime or moss.
        box("Wooden toggle", (0, -D / 2 - 0.018, BODY_TOP - 0.045),
            (0.10, 0.035, 0.04), accent, body, 0.006)
        cylinder("Toggle pin", (0, -D / 2 - 0.04, BODY_TOP - 0.045), 0.011, 0.12,
                 metal, body, (0, math.pi / 2, 0), 8)
    elif kind == "Mossy":
        # Thin rusty bands and uneven moss islands, concentrated low and in seams.
        for x in (-0.31, 0.31):
            box("Rusty front band", (x, -D / 2 - 0.012, 0.35),
                (0.065, 0.018, 0.58), metal, body, 0.004)
            box("Rusty lid band", (x, 0, LID_TOP + 0.009),
                (0.065, D + 0.025, 0.016), metal, lid, 0.004)
        for i in range(24):
            x = rng.uniform(-W * 0.48, W * 0.48)
            y = -D / 2 - rng.uniform(0.0, 0.025)
            z = rng.uniform(0.035, 0.17) if i < 16 else rng.choice([0.17, 0.29, 0.41])
            blob("Moss in lower seam", (x, y, z),
                 (rng.uniform(0.025, 0.065), 0.012, rng.uniform(0.009, 0.025)), moss, body, i)
        for i in range(10):
            x = rng.uniform(-W * 0.47, W * 0.47)
            y = rng.choice([-D / 2, -D / 6, D / 6, D / 2]) + rng.uniform(-0.015, 0.015)
            blob("Moss in lid seam", (x, y, LID_TOP + 0.014),
                 (rng.uniform(0.025, 0.06), 0.018, 0.010), moss, lid, 50 + i)
        for i in range(12):
            blob("Dried mud at foot", (rng.uniform(-0.53, 0.53), -D / 2 - 0.018, rng.uniform(0.015, 0.065)),
                 (rng.uniform(0.035, 0.08), 0.016, rng.uniform(0.012, 0.035)), mud, body, 80 + i)
    else:
        # Heavy forged corner protectors and full-length lid straps.
        for x in (-W / 2 + 0.04, W / 2 - 0.04):
            for y in (-D / 2 - 0.014, D / 2 + 0.014):
                box("Iron corner upright", (x, y, 0.35), (0.12, 0.026, 0.62), metal, body, 0.005)
                for z in (0.10, 0.34, 0.59):
                    nail("Corner rivet", x, y + (-0.017 if y < 0 else 0.017), z, accent, body)
            box("Iron side foot", (x, 0, 0.065), (0.13, D + 0.05, 0.10), metal, body, 0.005)
        for x in (-0.31, 0.31):
            box("Heavy front strap", (x, -D / 2 - 0.035, 0.36), (0.085, 0.025, 0.61), metal, body, 0.005)
            box("Heavy lid strap", (x, 0, LID_TOP + 0.008), (0.085, D + 0.03, 0.016), metal, lid, 0.004)
            for y in (-0.25, 0, 0.25):
                cylinder("Lid strap rivet", (x, y, LID_TOP + 0.02), 0.012, 0.009,
                         accent, lid, (0, 0, 0), 8)
        box("Lock plate", (0, -D / 2 - 0.052, 0.53), (0.19, 0.035, 0.22), metal, body, 0.012)
        box("Heavy hasp", (0, -D / 2 - 0.056, 0.655), (0.07, 0.035, 0.22), metal, lid, 0.006)
        cylinder("Lock boss", (0, -D / 2 - 0.084, 0.51), 0.042, 0.025,
                 accent, body, (math.pi / 2, 0, 0), 12)
        box("Key slot", (0, -D / 2 - 0.101, 0.51), (0.012, 0.008, 0.045), mud, body, 0.002)

    # Batch by material and parent: a few draw calls, while Body and Lid_Pivot stay separate.
    join_by_material(body)
    join_by_material(lid)

    # Real opening action; frame 1 is the export/default closed pose.
    lid.rotation_mode = "XYZ"
    lid.rotation_euler.x = 0
    lid.keyframe_insert(data_path="rotation_euler", frame=1)
    lid.rotation_euler.x = math.radians(-105)
    lid.keyframe_insert(data_path="rotation_euler", frame=36)
    if lid.animation_data and lid.animation_data.action:
        lid.animation_data.action.name = "Open"
    scene.frame_start, scene.frame_end = 1, 36
    scene.render.fps = 24
    scene.frame_set(1)
    bpy.context.view_layer.update()

    # Counts are measured on evaluated geometry, including bevels.
    depsgraph = bpy.context.evaluated_depsgraph_get()
    triangles = 0
    for ob in scene.objects:
        if ob.type == "MESH":
            evaluated = ob.evaluated_get(depsgraph)
            mesh = evaluated.to_mesh()
            mesh.calc_loop_triangles()
            triangles += len(mesh.loop_triangles)
            evaluated.to_mesh_clear()
    root["triangle_count"] = triangles
    root["dimensions_metres"] = "1.10 x 0.68 x 0.74"
    root["lid_pivot"] = "Lid_Pivot, rear hinges, local X, 0 to -105 degrees"
    print("CHEST_STATS", kind, triangles, "triangles")

    # Pack every texture into the editable source.
    for image in bpy.data.images:
        if image.source == "FILE" and not image.packed_file:
            image.pack()
    blend_path = os.path.join(SOURCE, "ForestChest_" + kind + ".blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "ForestChest_" + kind + ".glb"),
        export_format="GLB", use_selection=True, export_apply=True,
        export_animations=True, export_frame_range=True, export_force_sampling=True)
    setup_studio(scene)
    for frame, suffix in ((1, "Closed"), (36, "Open")):
        scene.frame_set(frame)
        from mathutils import Vector
        target = Vector((0, 0, 0.43 if frame == 1 else 0.78))
        scene.camera.rotation_euler = (target - scene.camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.camera.data.ortho_scale = 1.65 if frame == 1 else 1.95
        scene.render.filepath = os.path.join(OUT, "ForestChest_" + kind + "_" + suffix + ".png")
        bpy.ops.render.render(write_still=True)
    scene.frame_set(1)
    scene.camera.rotation_euler = (Vector((0, 0, 0.43)) - scene.camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera.data.ortho_scale = 1.65
    # Save again with the studio and closed pose, keeping the deliverable reopenable.
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)


def setup_studio(scene):
    world = bpy.data.worlds.new("Neutral forest studio")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.17, 0.19, 0.21, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.45
    scene.world = world
    ground_mat = plain_material("Studio ground", (0.09, 0.105, 0.09), 0, 0.95)
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -0.012))
    plane = bpy.context.object
    plane.name = "Studio only - ground"
    plane.data.materials.append(ground_mat)
    for name, loc, energy, size, color in (
        ("Key", (1.8, -2.5, 3.2), 420, 2.4, (1.0, 0.88, 0.72)),
        ("Fill", (-2.0, -0.7, 1.9), 270, 2.0, (0.72, 0.84, 1.0)),
        ("Rim", (0.6, 2.2, 2.5), 500, 1.8, (0.85, 0.93, 1.0)),
    ):
        data = bpy.data.lights.new(name, "AREA")
        data.energy, data.shape, data.size, data.color = energy, "DISK", size, color
        ob = bpy.data.objects.new(name, data)
        scene.collection.objects.link(ob)
        ob.location = loc
        from mathutils import Vector
        ob.rotation_euler = (Vector((0, 0, 0.4)) - ob.location).to_track_quat("-Z", "Y").to_euler()
    cam_data = bpy.data.cameras.new("Preview camera")
    cam = bpy.data.objects.new("Preview camera", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (1.45, -1.85, 1.28)
    from mathutils import Vector
    cam.rotation_euler = (Vector((0, 0, 0.43)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 1.65
    cam_data.clip_start, cam_data.clip_end = 0.01, 100
    scene.camera = cam
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 900
    scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"


# Maps are generated once and reused by the three independent source scenes.
reset()
maps = {}
for i, kind in enumerate(("Clean", "Mossy", "Heavy")):
    maps[kind + " wood"] = wood_maps(kind, 420 + i)
maps["rust"] = metal_maps("Rust", 710)
maps["iron"] = metal_maps("Iron", 711)
# reset() in make_chest clears materials and images, so create all maps again as
# image datablocks from their saved files after each reset through this cache.
# Instead of regenerating pixels, material creation loads the packed files.
def load_maps(stem):
    result = {}
    for key, suffix, noncolor in (("albedo", "Albedo", False), ("normal", "Normal", True), ("roughness", "Roughness", True)):
        path = os.path.join(TEX, stem + "_" + suffix + ".png")
        image = bpy.data.images.load(path, check_existing=True)
        image.colorspace_settings.name = "Non-Color" if noncolor else "sRGB"
        image.pack()
        result[key] = image
    return result


for kind in ("Clean", "Mossy", "Heavy"):
    # Recreate/load map references after reset.
    reset()
    wood = pbr_material(kind + " wood PBR", load_maps(kind + "_Wood"), 0.0)
    metal_kind = "Rust" if kind == "Mossy" else "Iron"
    metal = pbr_material(kind + " metal PBR", load_maps(metal_kind + "_Metal"), 0.75 if kind != "Mossy" else 0.45)
    accent = plain_material(kind + " accent", (0.20, 0.13, 0.055) if kind == "Clean" else (0.25, 0.19, 0.09), 0.65, 0.48)
    moss = plain_material("Moss", (0.045, 0.095, 0.014), 0, 0.98)
    mud = plain_material("Dried earth and key slots", (0.055, 0.038, 0.021), 0, 0.96)
    make_chest(kind, wood, metal, accent, moss, mud)
print("FOREST_CHESTS_DONE", OUT)
