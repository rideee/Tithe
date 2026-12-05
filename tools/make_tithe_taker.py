"""Tithe Taker - legendary broad sword for Tithe (Godot 4, glTF).

Concept: a tax collector's sword. Blued-steel blade with a central coin-slot
fuller; real gold coins are half-swallowed by the blade. Gilded grasping-claw
crossguard, oxblood leather grip, and a big tithe coin as the pommel.
A faint golden line glows in the slot (the piercing wave power).

Blender is Z-up; the glTF exporter maps +Z to +Y, so the grip sits at the
origin and the blade points along +Y in Godot, matching WeaponMesh.
Run: blender.exe -b --factory-startup -P tools/make_tithe_taker.py
"""
import bpy
import math
import os
import random

random.seed(7)
OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "props")

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)


def material(name, color, metallic=0.0, roughness=0.5, emission=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat


STEEL = material("BluedSteel", (0.10, 0.115, 0.15), metallic=0.9, roughness=0.38)
EDGE = material("HonedEdge", (0.55, 0.58, 0.62), metallic=1.0, roughness=0.25)
GOLD = material("TitheGold", (0.83, 0.55, 0.18), metallic=1.0, roughness=0.32)
DARK_GOLD = material("OldGilding", (0.45, 0.30, 0.10), metallic=1.0, roughness=0.45)
LEATHER = material("OxbloodLeather", (0.045, 0.016, 0.013), roughness=0.85)
GLOW = material("SlotGlow", (1.0, 0.62, 0.15), emission=2.5)


def assign(obj, mat):
    obj.data.materials.append(mat)
    return obj


def box(name, loc, scale, mat):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return assign(obj, mat)


def cylinder(name, loc, radius, depth, mat, vertices=24, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth,
                                      location=loc, rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    return assign(obj, mat)


# ---------------------------------------------------------------- blade
# Cross-section: honed outer bevels, flat faces, a recessed central fuller.
def section(w, t, g):
    return [
        (-w, 0.0), (-w * 0.72, t), (-g, t * 0.92), (-g, t * 0.45),
        (g, t * 0.45), (g, t * 0.92), (w * 0.72, t), (w, 0.0),
        (w * 0.72, -t), (g, -t * 0.92), (g, -t * 0.45), (-g, -t * 0.45),
        (-g, -t * 0.92), (-w * 0.72, -t),
    ]


STATIONS = [  # height, half width, half thickness
    (0.03, 0.058, 0.0115),
    (0.14, 0.062, 0.0115),
    (0.62, 0.052, 0.0095),
    (0.80, 0.040, 0.0075),
    (0.90, 0.020, 0.0045),
    (0.99, 0.0, 0.0),
]
FULLER = 0.013

verts, faces = [], []
for z, w, t in STATIONS:
    g = min(FULLER, w * 0.5)
    for x, d in section(w, t, g):
        verts.append((x, d, z))
n = len(section(1, 1, FULLER))
for s in range(len(STATIONS) - 1):
    for i in range(n):
        a, b = s * n + i, s * n + (i + 1) % n
        faces.append((a, b, b + n, a + n))
faces.append(tuple(range(n - 1, -1, -1)))
faces.append(tuple((len(STATIONS) - 1) * n + i for i in range(n)))
mesh = bpy.data.meshes.new("BladeMesh")
mesh.from_pydata(verts, [], faces)
mesh.update()
blade = bpy.data.objects.new("Blade", mesh)
bpy.context.collection.objects.link(blade)
blade.data.materials.append(STEEL)
blade.data.materials.append(EDGE)
# Honed bevel strips (section indices 0, 6, 7, 13) get the bright steel.
for poly in blade.data.polygons:
    idx = poly.index % n
    if poly.index < (len(STATIONS) - 1) * n and idx in (0, 6, 7, 13):
        poly.material_index = 1

# Glowing hairline inside the slot, on both faces.
for side in (1, -1):
    box("SlotGlow", (0, side * 0.0052, 0.40), (0.007, 0.0015, 0.66), GLOW)

# Gold coins half-swallowed by the blade, along the fuller. They pierce the
# blade and protrude a few millimetres on both faces, like riveted tribute.
for i, z in enumerate((0.17, 0.29, 0.41, 0.53, 0.65)):
    coin = cylinder("BladeCoin%d" % i, (random.uniform(-0.004, 0.004), 0, z),
                    0.019, 0.030, GOLD, vertices=20,
                    rotation=(math.radians(90), 0, random.uniform(-0.25, 0.25)))
    coin.rotation_euler.x = math.radians(90 + random.uniform(-12, 12))

# ---------------------------------------------------------------- guard
# Gilded arms sweeping down, ending in upturned grasping claws.
def guard_arm(sign):
    points = [  # x offset, z height, half width, half depth
        (0.030, 0.012, 0.024, 0.016),
        (0.075, -0.004, 0.020, 0.014),
        (0.120, -0.028, 0.016, 0.012),
        (0.152, -0.030, 0.013, 0.010),
        (0.168, -0.006, 0.011, 0.009),
        (0.172, 0.020, 0.004, 0.005),
    ]
    vs, fs = [], []
    for x, z, w, d in points:
        vs += [(sign * x - 0.0, -d, z - w), (sign * x, d, z - w),
               (sign * x, d, z + w), (sign * x, -d, z + w)]
        # width along z, depth along y
    for s in range(len(points) - 1):
        for i in range(4):
            a, b = s * 4 + i, s * 4 + (i + 1) % 4
            fs.append((a, b, b + 4, a + 4))
    fs += [(3, 2, 1, 0), tuple((len(points) - 1) * 4 + i for i in range(4))]
    me = bpy.data.meshes.new("GuardArm")
    me.from_pydata(vs, [], fs)
    me.update()
    ob = bpy.data.objects.new("GuardClaw", me)
    bpy.context.collection.objects.link(ob)
    assign(ob, GOLD)
    # Recompute normals so both mirrored arms shade correctly.
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.select_set(False)


guard_arm(1)
guard_arm(-1)
box("GuardCore", (0, 0, 0.012), (0.075, 0.034, 0.05), DARK_GOLD)
box("GuardCoreBand", (0, 0, 0.012), (0.078, 0.036, 0.014), GOLD)

# ---------------------------------------------------------------- grip
cylinder("Grip", (0, 0, -0.085), 0.0165, 0.17, LEATHER, vertices=16)
for i in range(7):
    z = -0.014 - i * 0.023
    bpy.ops.mesh.primitive_torus_add(major_radius=0.0168, minor_radius=0.0021,
                                    major_segments=20, minor_segments=6,
                                    location=(0, 0, z), rotation=(0.12, 0, 0))
    assign(bpy.context.active_object, DARK_GOLD)
cylinder("GripCollar", (0, 0, -0.006), 0.019, 0.014, GOLD, vertices=16)
cylinder("GripFerrule", (0, 0, -0.168), 0.018, 0.012, GOLD, vertices=16)

# Pommel: a big tithe coin with an embossed cross, facing the viewer.
cylinder("PommelCoin", (0, 0, -0.196), 0.034, 0.011, GOLD, vertices=28,
         rotation=(math.radians(90), 0, 0))
box("CoinCrossV", (0, -0.0062, -0.196), (0.006, 0.002, 0.034), DARK_GOLD)
box("CoinCrossH", (0, -0.0062, -0.190), (0.024, 0.002, 0.006), DARK_GOLD)
box("CoinCrossV2", (0, 0.0062, -0.196), (0.006, 0.002, 0.034), DARK_GOLD)
box("CoinCrossH2", (0, 0.0062, -0.190), (0.024, 0.002, 0.006), DARK_GOLD)

# ---------------------------------------------------------------- export
for obj in bpy.context.scene.objects:
    obj.select_set(obj.type == "MESH")
glb_path = os.path.join(OUT_DIR, "TitheTaker.glb")
bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", use_selection=True)
print("EXPORT_OK:", glb_path)

# ---------------------------------------------------------------- preview
scene = bpy.context.scene
bpy.ops.object.camera_add(location=(1.15, -1.5, 0.75))
camera = bpy.context.active_object
target = bpy.data.objects.new("Aim", None)
bpy.context.collection.objects.link(target)
target.location = (0, 0, 0.38)
track = camera.constraints.new("TRACK_TO")
track.target = target
track.track_axis = "TRACK_NEGATIVE_Z"
track.up_axis = "UP_Y"
scene.camera = camera

for loc, energy, size in [((1.2, -1.0, 1.6), 120, 1.2), ((-1.0, 0.6, 0.9), 80, 1.0), ((0.4, 1.0, 0.2), 60, 0.8)]:
    bpy.ops.object.light_add(type="AREA", location=loc)
    light = bpy.context.active_object
    light.data.energy = energy
    light.data.shape = "DISK"
    light.data.size = size
    tr = light.constraints.new("TRACK_TO")
    tr.target = target
    tr.track_axis = "TRACK_NEGATIVE_Z"
    tr.up_axis = "UP_Y"

scene.render.engine = "CYCLES"
scene.cycles.samples = 48
scene.cycles.use_denoising = True
scene.render.resolution_x = 1000
scene.render.resolution_y = 1300
scene.render.film_transparent = False
scene.world = bpy.data.worlds.new("Dark")
scene.world.use_nodes = True
scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.035, 0.035, 0.045, 1.0)
scene.world.node_tree.nodes["Background"].inputs[1].default_value = 0.4
scene.render.filepath = os.path.join(OUT_DIR, "TitheTaker_preview.png")
bpy.ops.render.render(write_still=True)
print("PREVIEW_OK:", scene.render.filepath)
