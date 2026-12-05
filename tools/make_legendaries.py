"""Six legendary weapon models for Tithe (Godot 4, glTF), own work, CC0.

Widowmaker (war axe), Dead Bell (great sword), Last Confession (stiletto),
Plague Sisters (dagger), Poacher's Pride (long bow), Martyr's Shield.
Grip at the origin, blade along Blender +Z (glTF +Y), matching WeaponMesh.
Run: blender.exe -b --factory-startup -P tools/make_legendaries.py
"""
import bpy
import math
import os

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "props")
DEG = math.pi / 180.0


def reset():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def material(name, color, metallic=0.0, roughness=0.5, emission=0.0):
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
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


STEEL = material("LegSteel", (0.42, 0.45, 0.50), metallic=0.9, roughness=0.32)
DARK_STEEL = material("LegDarkSteel", (0.11, 0.12, 0.15), metallic=0.9, roughness=0.4)
SILVER = material("LegSilver", (0.72, 0.74, 0.78), metallic=1.0, roughness=0.25)
BRONZE = material("LegBronze", (0.55, 0.36, 0.16), metallic=1.0, roughness=0.42)
GOLD = material("LegGold", (0.83, 0.58, 0.22), metallic=1.0, roughness=0.3)
WOOD = material("LegWood", (0.16, 0.10, 0.06), roughness=0.85)
BLACK_WOOD = material("LegBlackWood", (0.07, 0.05, 0.045), roughness=0.8)
LEATHER = material("LegLeather", (0.09, 0.05, 0.03), roughness=0.85)
BONE = material("LegBone", (0.78, 0.72, 0.58), roughness=0.6)
CLOTH = material("LegMourning", (0.03, 0.03, 0.035), roughness=0.95)
PATINA = material("LegPatina", (0.16, 0.30, 0.22), metallic=0.8, roughness=0.5)
GLOW_GOLD = material("LegGlowGold", (1.0, 0.62, 0.15), emission=2.5)
GLOW_GREEN = material("LegGlowGreen", (0.35, 1.0, 0.3), emission=2.5)
GLOW_PALE = material("LegGlowPale", (0.65, 0.8, 1.0), emission=2.0)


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


def cyl(name, loc, radius, depth, mat, vertices=16, rotation=(0, 0, 0), r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth,
                                          location=loc, rotation=rotation)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius, radius2=r2,
                                       depth=depth, location=loc, rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    return assign(obj, mat)


def ball(name, loc, radius, mat, scale=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    if scale:
        obj.scale = scale
    return assign(obj, mat)


def torus(name, loc, major, minor, mat, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor,
                                    major_segments=20, minor_segments=6,
                                    location=loc, rotation=rotation)
    return assign(bpy.context.active_object, mat)


def mesh_obj(name, verts, faces, mats, face_mats=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    for m in mats:
        me.materials.append(m)
    if face_mats:
        for poly, idx in zip(me.polygons, face_mats):
            poly.material_index = idx
    return ob


def rod(name, a, b, radius, mat, r2=None):
    """Cylinder between two points."""
    import mathutils
    a, b = mathutils.Vector(a), mathutils.Vector(b)
    d = b - a
    ob = cyl(name, (a + b) / 2.0, radius, d.length, mat, r2=r2)
    ob.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return ob


def section_blade(name, stations, mats, fuller=0.0):
    """stations: (z, half width, half thickness); fuller = groove half width."""
    verts, faces, fm = [], [], []
    n = 14 if fuller else 8
    for z, w, t in stations:
        if fuller:
            g = min(fuller, w * 0.5)
            pts = [(-w, 0), (-w * 0.72, t), (-g, t * 0.92), (-g, t * 0.45),
                   (g, t * 0.45), (g, t * 0.92), (w * 0.72, t), (w, 0),
                   (w * 0.72, -t), (g, -t * 0.92), (g, -t * 0.45), (-g, -t * 0.45),
                   (-g, -t * 0.92), (-w * 0.72, -t)]
        else:
            pts = [(-w, 0), (-w * 0.6, t), (w * 0.6, t), (w, 0),
                   (w * 0.6, -t), (-w * 0.6, -t), (0, -t), (0, t)]
            # diamond-ish section, 8 points
            pts = [(-w, 0), (0, t), (w, 0), (0, -t),
                   (-w * 0.55, 0), (0, t * 0.55), (w * 0.55, 0), (0, -t * 0.55)][:4] if False else pts
        for x, d in pts:
            verts.append((x, d, z))
    for s in range(len(stations) - 1):
        for i in range(n):
            a, b = s * n + i, s * n + (i + 1) % n
            faces.append((a, b, b + n, a + n))
            fm.append(1 if (len(mats) > 1 and i in (0, n // 2 - 1)) else 0)
    faces.append(tuple(range(n - 1, -1, -1)))
    fm.append(0)
    faces.append(tuple((len(stations) - 1) * n + i for i in range(n)))
    fm.append(0)
    return mesh_obj(name, verts, faces, mats, fm)


def preview(name, target_z, cam_loc, res=(800, 1000)):
    scene = bpy.context.scene
    bpy.ops.object.camera_add(location=cam_loc)
    camera = bpy.context.active_object
    target = bpy.data.objects.new("Aim", None)
    bpy.context.collection.objects.link(target)
    target.location = (0, 0, target_z)
    track = camera.constraints.new("TRACK_TO")
    track.target = target
    track.track_axis = "TRACK_NEGATIVE_Z"
    track.up_axis = "UP_Y"
    scene.camera = camera
    for loc, energy, size in [((1.2, -1.0, 1.6), 110, 1.2), ((-1.0, 0.6, 0.9), 70, 1.0), ((0.4, 1.0, 0.2), 55, 0.8)]:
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
    scene.cycles.samples = 40
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.world = bpy.data.worlds.new("Dark")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.035, 0.035, 0.045, 1.0)
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = 0.4
    scene.render.filepath = os.path.join(OUT_DIR, name + "_preview.png")
    bpy.ops.render.render(write_still=True)
    print("PREVIEW_OK:", scene.render.filepath)


def export(name):
    for obj in bpy.context.scene.objects:
        obj.select_set(obj.type == "MESH")
    path = os.path.join(OUT_DIR, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True)
    print("EXPORT_OK:", path)


# ---------------------------------------------------------------- Widowmaker
def widowmaker():
    reset()
    # Haft: dark wood, mourning cloth bands, steel shoe.
    cyl("Haft", (0, 0, 0.22), 0.020, 1.04, BLACK_WOOD)
    cyl("Shoe", (0, 0, -0.30), 0.022, 0.07, DARK_STEEL)
    for i in range(5):
        torus("MourningBand", (0, 0, 0.02 + i * 0.045), 0.021, 0.004, CLOTH)
    cyl("Socket", (0, 0, 0.66), 0.026, 0.20, DARK_STEEL)
    # Great crescent blade on one side: outer arc bright, inner body dark.
    verts, faces, fm = [], [], []
    steps = 14
    cx, cz = 0.10, 0.62  # arc centre
    for i in range(steps + 1):
        ang = (-95 + i * 190 / steps) * DEG  # sweeping crescent
        outer = (cx + 0.30 * math.cos(ang), 0, cz + 0.30 * math.sin(ang))
        inner = (cx + 0.10 * math.cos(ang), 0, cz + 0.10 * math.sin(ang))
        verts += [outer, (outer[0], 0.012, outer[2]), inner, (inner[0], 0.006, inner[2]),
                  (outer[0], -0.012, outer[2]), (inner[0], -0.006, inner[2])]
    for i in range(steps):
        a, b = i * 6, (i + 1) * 6
        faces += [(a, b, b + 1, a + 1), (a + 1, b + 1, b + 3, a + 3),
                  (a + 2, a + 3, b + 3, b + 2), (a + 4, b + 4, b, a),
                  (a + 5, b + 5, b + 4, a + 4), (a + 2, b + 2, b + 5, a + 5)]
        fm += [1, 0, 0, 1, 0, 0]
    mesh_obj("Crescent", verts, faces, [DARK_STEEL, SILVER], fm)
    # Back spike and top point.
    cyl("BackSpike", (-0.11, 0, 0.66), 0.035, 0.22, DARK_STEEL, r2=0.001,
        rotation=(0, -90 * DEG, 0))
    cyl("TopSpike", (0.0, 0, 0.86), 0.024, 0.22, DARK_STEEL, r2=0.001)
    # A thin gold wedding ring hanging at the socket: the widow's ring.
    torus("WidowRing", (0.045, 0, 0.52), 0.020, 0.0035, GOLD, rotation=(90 * DEG, 0, 0))
    export("Widowmaker")
    preview("Widowmaker", 0.35, (1.1, -1.7, 0.6))


# ---------------------------------------------------------------- Dead Bell
def dead_bell():
    reset()
    section_blade("Blade", [(0.03, 0.070, 0.012), (0.16, 0.074, 0.012),
                            (0.85, 0.058, 0.010), (1.05, 0.034, 0.007), (1.20, 0, 0)],
                  [DARK_STEEL, STEEL], fuller=0.016)
    # Engraved toll marks: three pale lines near the tip.
    for z in (0.86, 0.91, 0.96):
        w = 0.040 if z < 0.9 else 0.030
        for side in (1, -1):
            box("Toll", (0, side * 0.0105, z), (w * 1.4, 0.001, 0.006), STEEL)
    # Crossguard: two bronze bells hanging mouth-down.
    box("GuardBar", (0, 0, 0.015), (0.30, 0.045, 0.035), DARK_STEEL)
    for sign in (1, -1):
        x = sign * 0.145
        cyl("Bell", (x, 0, -0.010), 0.020, 0.055, BRONZE, r2=0.042)  # body
        torus("BellLip", (x, 0, -0.038), 0.041, 0.006, BRONZE)
        ball("Clapper", (x, 0, -0.045), 0.010, DARK_STEEL)
        torus("BellLoop", (x, 0, 0.045), 0.012, 0.004, BRONZE, rotation=(90 * DEG, 0, 0))
    cyl("Grip", (0, 0, -0.13), 0.018, 0.26, LEATHER)
    for i in range(8):
        torus("GripWrap", (0, 0, -0.02 - i * 0.030), 0.0185, 0.0022, BLACK_WOOD)
    cyl("GripCollar", (0, 0, -0.012), 0.021, 0.016, BRONZE)
    # Pommel: a third, small bell.
    cyl("PommelBell", (0, 0, -0.30), 0.016, 0.045, BRONZE, r2=0.034)
    torus("PommelLip", (0, 0, -0.322), 0.033, 0.005, BRONZE)
    ball("PommelClapper", (0, 0, -0.330), 0.009, DARK_STEEL)
    export("DeadBell")
    preview("DeadBell", 0.40, (1.3, -1.9, 0.7))


# ---------------------------------------------------------------- Last Confession
def last_confession():
    reset()
    # A slender needle with three edges.
    section_blade("Needle", [(0.02, 0.016, 0.008), (0.06, 0.020, 0.009),
                             (0.38, 0.012, 0.006), (0.52, 0.0, 0.0)],
                  [STEEL, SILVER])
    for side in (1, -1):
        box("BloodGroove", (0, side * 0.0075, 0.20), (0.003, 0.001, 0.26), DARK_STEEL)
    # The crossguard is a small cross.
    box("CrossV", (0, 0, 0.012), (0.012, 0.014, 0.10), SILVER)
    box("CrossH", (0, 0, 0.030), (0.085, 0.014, 0.012), SILVER)
    cyl("Grip", (0, 0, -0.065), 0.012, 0.13, LEATHER)
    for i in range(5):
        torus("GripWire", (0, 0, -0.015 - i * 0.024), 0.0125, 0.0018, BRONZE)
    # Rosary bead pommel and a short rosary chain hanging from it.
    ball("RosaryBead", (0, 0, -0.145), 0.016, BLACK_WOOD)
    for i in range(4):
        ball("ChainBead", (0.012 + i * 0.004, 0, -0.165 - i * 0.014), 0.005, BONE)
    box("RosaryCross", (0.028, 0, -0.235), (0.004, 0.003, 0.020), BRONZE)
    box("RosaryCrossH", (0.028, 0, -0.230), (0.014, 0.003, 0.004), BRONZE)
    export("LastConfession")
    preview("LastConfession", 0.12, (0.65, -1.0, 0.25))


# ---------------------------------------------------------------- Plague Sisters
def plague_sisters():
    reset()
    # Curved, sickle-like blade, green with patina; the glow seeps from the vein.
    verts, faces, fm = [], [], []
    steps = 10
    for i in range(steps + 1):
        p = i / steps
        z = 0.03 + 0.42 * p
        x = 0.16 * p * p  # curve towards the edge
        w = 0.030 * (1.0 - 0.75 * p) * (1.0 if p < 0.98 else 0.02)
        t = 0.008 * (1.0 - 0.6 * p)
        verts += [(x - w, 0, z), (x, t, z), (x + w * 0.5, 0, z), (x, -t, z)]
    for i in range(steps):
        a, b = i * 4, (i + 1) * 4
        for j in range(4):
            faces.append((a + j, b + j, b + (j + 1) % 4, a + (j + 1) % 4))
            fm.append(1 if j == 2 else 0)
    faces += [(3, 2, 1, 0), tuple(steps * 4 + j for j in range(4))]
    fm += [0, 0]
    mesh_obj("Sickle", verts, faces, [PATINA, STEEL], fm)
    rod("Vein", (0.004, 0.006, 0.06), (0.115, 0.003, 0.40), 0.0022, GLOW_GREEN)
    # Guard: two bronze thorn leaves and a festering green gem.
    for sign in (1, -1):
        rod("Thorn", (0, 0, 0.02), (sign * 0.055, 0, 0.005), 0.008, BRONZE, r2=0.001)
    ball("PlagueGem", (0, -0.010, 0.012), 0.014, GLOW_GREEN, scale=(1.0, 0.55, 1.2))
    cyl("Grip", (0, 0, -0.055), 0.013, 0.11, LEATHER)
    for i in range(4):
        torus("GripWrap", (0, 0, -0.010 - i * 0.026), 0.0135, 0.002, PATINA)
    ball("PommelDrop", (0, 0, -0.125), 0.015, PATINA, scale=(1, 1, 1.4))
    export("PlagueSisters")
    preview("PlagueSisters", 0.12, (0.65, -1.0, 0.30))


# ---------------------------------------------------------------- Poacher's Pride
def poachers_pride():
    reset()
    # Antler limbs with small tines; the grip is at the origin, limbs along Z,
    # bending towards Blender -Y (= Godot +Z, towards the archer).
    half, bend = 0.72, 0.20
    tips = []
    for side in (1, -1):
        last = (0, 0, 0)
        for i in range(1, 7):
            p = i / 6.0
            point = (0, -bend * p * p, side * half * p)
            rod("Antler", last, point, 0.030 * (1 - 0.75 * p), BONE,
                r2=0.030 * (1 - 0.75 * min(p + 1 / 6.0, 1.0)))
            if i in (2, 3, 4):
                # A small antler tine pointing back and outwards.
                tine_end = (point[0] + 0.02, point[1] - 0.075, point[2] + side * 0.03)
                rod("Tine", point, tine_end, 0.010 * (1 - 0.5 * p), BONE, r2=0.001)
            last = point
        tips.append(last)
        # Dark horn tips.
        rod("HornTip", (0, -bend * 0.72, side * half * 0.85), tips[-1], 0.010, BLACK_WOOD, r2=0.003)
    rod("String", tips[0], tips[1], 0.0016, BONE)
    cyl("Grip", (0, 0, 0), 0.024, 0.16, LEATHER)
    for i in range(5):
        torus("GripWrap", (0, 0, -0.06 + i * 0.03), 0.0245, 0.0025, WOOD)
    # Trophy teeth on a short string below the grip.
    for i in range(3):
        x = (i - 1) * 0.022
        ball("Tooth", (x, -0.02, -0.115 - 0.01 * (i % 2)), 0.009, BONE, scale=(0.8, 0.8, 1.6))
    rod("TrophyCord", (-0.024, -0.01, -0.075), (0.024, -0.01, -0.075), 0.002, LEATHER)
    for i in range(3):
        rod("CordDrop", ((i - 1) * 0.022, -0.01, -0.075), ((i - 1) * 0.022, -0.02, -0.105 - 0.01 * (i % 2)), 0.0015, LEATHER)
    export("PoachersPride")
    preview("PoachersPride", 0.0, (1.6, -1.1, 0.25), res=(1000, 1100))


# ---------------------------------------------------------------- Martyr's Shield
def martyrs_shield():
    reset()
    # Heater shield in the XZ plane, facing Blender -Y (Godot +Z).
    # Outline: flat top, straight sides, rounded point at the bottom.
    outline = [(-0.26, 0.28), (0.26, 0.28), (0.26, -0.02)]
    for i in range(1, 9):
        ang = math.pi * i / 8.0
        outline.append((0.26 * math.cos(ang), -0.02 - 0.30 * math.sin(ang)))
    outline.append((-0.26, -0.02))
    n = len(outline)
    verts = [(x, -0.02, z) for x, z in outline] + [(x, 0.02, z) for x, z in outline]
    faces = [tuple(range(n - 1, -1, -1)), tuple(n + i for i in range(n))]
    fm = [0, 0]
    for i in range(n):
        faces.append((i, (i + 1) % n, (i + 1) % n + n, i + n))
        fm.append(1)
    mesh_obj("ShieldBody", verts, faces, [WOOD, DARK_STEEL], fm)
    # Plank seams on the face.
    for x in (-0.156, -0.052, 0.052, 0.156):
        box("PlankSeam", (x, -0.021, 0.05), (0.004, 0.002, 0.44), BLACK_WOOD)
    # Iron frame strips along the top and sides.
    box("TopBand", (0, -0.022, 0.27), (0.53, 0.012, 0.035), DARK_STEEL)
    for sign in (1, -1):
        box("SideBand", (sign * 0.255, -0.022, 0.13), (0.025, 0.012, 0.30), DARK_STEEL)
    # The martyr's cross and its warm halo.
    box("CrossV", (0, -0.030, 0.02), (0.045, 0.020, 0.42), DARK_STEEL)
    box("CrossH", (0, -0.030, 0.10), (0.30, 0.020, 0.045), DARK_STEEL)
    torus("Halo", (0, -0.028, 0.10), 0.105, 0.006, GLOW_GOLD, rotation=(90 * DEG, 0, 0))
    ball("HeartGem", (0, -0.042, 0.10), 0.020, GLOW_GOLD, scale=(1.0, 0.5, 1.0))
    # Rivets along the top band.
    for x in (-0.22, -0.11, 0.0, 0.11, 0.22):
        ball("Rivet", (x, -0.030, 0.27), 0.008, STEEL)
    export("MartyrsShield")
    preview("MartyrsShield", 0.0, (0.7, -1.6, 0.35), res=(900, 1000))


for job in (widowmaker, dead_bell, last_confession, plague_sisters, poachers_pride, martyrs_shield):
    print("BUILD:", job.__name__)
    job()
print("ALL_DONE")
