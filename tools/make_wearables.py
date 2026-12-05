"""Legendary wearables for Tithe: Penitent Hood, Thief's Hands,
Gravedigger's Boots (skinned Quaternius part variants) and Broken Vow (ring).

Imports the original Ranger parts, recolours them and adds rigid details
bound to single bones, so the rig and animations keep working.
Run: blender.exe -b --factory-startup -P tools/make_wearables.py
"""
import bpy
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHARS = os.path.join(ROOT, "assets", "characters")
PROPS = os.path.join(ROOT, "assets", "props")
DEG = math.pi / 180.0


def reset():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat)


def material(name, color, metallic=0.0, roughness=0.7):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def box(name, loc, scale, mat):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    ob = bpy.context.active_object
    ob.name = name
    ob.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    ob.data.materials.append(mat)
    return ob


def ball(name, loc, radius, mat, scale=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=radius, location=loc)
    ob = bpy.context.active_object
    ob.name = name
    if scale:
        ob.scale = scale
    ob.data.materials.append(mat)
    return ob


def torus(name, loc, major, minor, mat, rotation=(0, 0, 0), scale=None):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor,
                                    major_segments=20, minor_segments=6,
                                    location=loc, rotation=rotation)
    ob = bpy.context.active_object
    ob.name = name
    if scale:
        ob.scale = scale
    ob.data.materials.append(mat)
    return ob


def import_part(name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(CHARS, name + ".gltf"))
    new = set(bpy.data.objects) - before
    rig = next(o for o in new if o.type == "ARMATURE")
    meshes = [o for o in new if o.type == "MESH"]
    return rig, meshes


def bone_pos(rig, *names):
    for name in names:
        if name in rig.data.bones:
            return rig.matrix_world @ rig.data.bones[name].head_local
    raise KeyError(names)


def bind(ob, rig, bone):
    """Rigid-bind a detail mesh to one bone, in armature space."""
    ob.parent = rig
    ob.matrix_parent_inverse.identity()
    group = ob.vertex_groups.new(name=bone)
    group.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    mod = ob.modifiers.new("Skin", "ARMATURE")
    mod.object = rig
    return ob


def recolour(meshes, color, roughness=0.85, name="UniqueCloth"):
    mat = material(name, color, roughness=roughness)
    for ob in meshes:
        if ob.type == "MESH":
            ob.data.materials.clear()
            ob.data.materials.append(mat)
    return mat


def export_part(name):
    for ob in bpy.context.scene.objects:
        ob.select_set(ob.type in {"MESH", "ARMATURE"})
    path = os.path.join(CHARS, name + ".gltf")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE",
                              use_selection=True, export_animations=False)
    print("EXPORT_OK:", path)


def preview(name, target, cam_loc, res=(800, 900)):
    scene = bpy.context.scene
    bpy.ops.object.camera_add(location=cam_loc)
    camera = bpy.context.active_object
    aim = bpy.data.objects.new("Aim", None)
    bpy.context.collection.objects.link(aim)
    aim.location = target
    tr = camera.constraints.new("TRACK_TO")
    tr.target = aim
    tr.track_axis = "TRACK_NEGATIVE_Z"
    tr.up_axis = "UP_Y"
    scene.camera = camera
    for loc, energy, size in [((1.5, -2.0, 2.2), 150, 1.5), ((-1.5, 1.0, 1.5), 90, 1.2)]:
        bpy.ops.object.light_add(type="AREA", location=loc)
        light = bpy.context.active_object
        light.data.energy = energy
        light.data.shape = "DISK"
        light.data.size = size
        con = light.constraints.new("TRACK_TO")
        con.target = aim
        con.track_axis = "TRACK_NEGATIVE_Z"
        con.up_axis = "UP_Y"
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.world = bpy.data.worlds.new("Dark")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.05, 0.06, 1.0)
    scene.render.filepath = os.path.join(PROPS, name + "_preview.png")
    bpy.ops.render.render(write_still=True)
    print("PREVIEW_OK:", scene.render.filepath)


# ------------------------------------------------------------- Penitent Hood
def penitent_hood(gender):
    reset()
    rig, meshes = import_part(gender + "_Ranger_Head_Hood")
    recolour(meshes, (0.135, 0.115, 0.10), name="PenitentAsh")
    head = bone_pos(rig, "Head", "head")
    # Hemp rope around the base of the hood, with a hanging knot in front.
    rope = material("HempRope", (0.42, 0.33, 0.20))
    z = head.z - 0.095
    ob = torus("CiliceRope", (head.x, head.y, z), 0.105, 0.012, rope, scale=(1.0, 1.05, 1.0))
    bind(ob, rig, "Head" if "Head" in rig.data.bones else "head")
    for i in range(2):
        ob = torus("RopeWrap", (head.x, head.y, z - 0.020 - i * 0.02), 0.103, 0.010, rope)
        bind(ob, rig, "Head" if "Head" in rig.data.bones else "head")
    ob = ball("RopeKnot", (head.x + 0.03, head.y + 0.105, z - 0.02), 0.022, rope)
    bind(ob, rig, "Head" if "Head" in rig.data.bones else "head")
    ob = torus("KnotLoop", (head.x + 0.03, head.y + 0.11, z - 0.06), 0.025, 0.008, rope,
               rotation=(80 * DEG, 0, 20 * DEG))
    bind(ob, rig, "Head" if "Head" in rig.data.bones else "head")
    export_part("PenitentHood_" + gender)
    preview("PenitentHood_" + gender, (0, 0, head.z - 0.05), (0.9, 1.6, head.z + 0.35))


# ------------------------------------------------------------- Thief's Hands
def thiefs_hands(gender):
    reset()
    rig, meshes = import_part(gender + "_Ranger_Arms")
    recolour(meshes, (0.075, 0.065, 0.055), name="ThiefLeather")
    brass = material("ThiefBrass", (0.55, 0.38, 0.16), metallic=1.0, roughness=0.4)
    for side in ("l", "r"):
        hand = bone_pos(rig, "hand_" + side)
        wrist = bone_pos(rig, "lowerarm_" + side)
        # Palms face down in the T-pose, so the back of the hand is up (+Z).
        for i in range(3):
            ob = box("KnuckleStud", (hand.x + (i - 1) * 0.022, hand.y, hand.z + 0.022),
                     (0.016, 0.016, 0.012), brass)
            bind(ob, rig, "hand_" + side)
        # A wrist strap around the forearm axis (X in the T-pose) + buckle on top.
        ob = torus("WristStrap", wrist, 0.05, 0.010,
                   material("ThiefStrap", (0.03, 0.025, 0.02)), rotation=(0, 90 * DEG, 0))
        bind(ob, rig, "lowerarm_" + side)
        ob = box("WristBuckle", (wrist.x, wrist.y, wrist.z + 0.042), (0.034, 0.026, 0.010), brass)
        bind(ob, rig, "lowerarm_" + side)
    export_part("ThiefsHands_" + gender)
    hand = bone_pos(rig, "hand_r")
    preview("ThiefsHands_" + gender, (hand.x, hand.y, hand.z),
            (hand.x + 0.45, hand.y - 0.35, hand.z + 0.75))


# --------------------------------------------------------- Gravedigger's Boots
def gravediggers_boots(gender):
    reset()
    part = gender + ("_Ranger_Feet_Boots" if gender == "Male" else "_Ranger_Feet")
    rig, meshes = import_part(part)
    recolour(meshes, (0.10, 0.075, 0.05), name="GraveMud")
    iron = material("GraveIron", (0.22, 0.23, 0.25), metallic=0.9, roughness=0.45)
    strap = material("GraveStrap", (0.05, 0.035, 0.025))
    for side in ("l", "r"):
        foot = bone_pos(rig, "foot_" + side)
        # Iron toe cap at the toes (the character faces Blender -Y).
        ob = ball("ToeCap", (foot.x, foot.y - 0.105, foot.z - 0.02), 0.05, iron,
                  scale=(1.0, 1.2, 0.5))
        bind(ob, rig, "foot_" + side)
        for dz, dy in ((0.02, 0.0), (0.075, 0.02)):
            ob = torus("BootStrap", (foot.x, foot.y + 0.02, foot.z + dz), 0.052, 0.007, strap,
                       rotation=(15 * DEG, 0, 0))
            bind(ob, rig, "foot_" + side)
        # A tiny bone tag on a cord: a grave token.
        ob = box("GraveToken", (foot.x + 0.05, foot.y + 0.02, foot.z + 0.09),
                 (0.012, 0.006, 0.035), material("GraveBone", (0.7, 0.66, 0.55)))
        bind(ob, rig, "foot_" + side)
    export_part("GravediggersBoots_" + gender)
    preview("GravediggersBoots_" + gender, (0, -0.05, 0.1), (0.7, -1.1, 0.55))


# ----------------------------------------------------------------- Broken Vow
def broken_vow():
    reset()
    silver = material("VowSilver", (0.70, 0.72, 0.76), metallic=0.45, roughness=0.35)
    dark = material("VowGem", (0.30, 0.02, 0.04), metallic=0.3, roughness=0.15)
    # One band with a visible crack at the top (a gap around 90 degrees).
    verts, faces = [], []
    steps = 40
    for i in range(steps + 1):
        ang = (100 + i * (340.0 / steps)) * DEG
        for r, z in ((0.078, -0.011), (0.122, -0.011), (0.122, 0.011), (0.078, 0.011)):
            verts.append((r * math.cos(ang), r * math.sin(ang), z))
    for i in range(steps):
        a, b = i * 4, (i + 1) * 4
        for j in range(4):
            faces.append((a + j, b + j, b + (j + 1) % 4, a + (j + 1) % 4))
    faces += [(3, 2, 1, 0), tuple(steps * 4 + j for j in range(4))]
    me = bpy.data.meshes.new("BandArc")
    me.from_pydata(verts, [], faces)
    me.update()
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("BandArc", me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(silver)
    # The split gem, its halves pushed apart at the crack, in the ring's plane.
    for sign in (1, -1):
        ob = ball("GemHalf", (sign * 0.024, 0.128, 0), 0.026, dark,
                  scale=(0.55, 1.0, 0.8))
        ob.rotation_euler.z = sign * 18 * DEG
    export_path = os.path.join(PROPS, "BrokenVow.glb")
    for ob in bpy.context.scene.objects:
        ob.select_set(ob.type == "MESH")
    bpy.ops.export_scene.gltf(filepath=export_path, export_format="GLB", use_selection=True)
    print("EXPORT_OK:", export_path)
    preview("BrokenVow", (0, 0, 0.05), (0.35, -0.5, 0.4), res=(800, 800))


for g in ("Male", "Female"):
    print("BUILD hood", g)
    penitent_hood(g)
    print("BUILD hands", g)
    thiefs_hands(g)
    print("BUILD boots", g)
    gravediggers_boots(g)
print("BUILD ring")
broken_vow()
print("ALL_DONE")
