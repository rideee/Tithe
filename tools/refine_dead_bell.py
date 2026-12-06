"""Refined Dead Bell: hollow cast-bronze bells and glTF-safe PBR materials.

Grip at origin; blade +Z in Blender / +Y in Godot. Replaces only DeadBell.glb.
Run: blender.exe -b --factory-startup -P tools/refine_dead_bell.py
"""
import bpy
import bmesh
import math
import os
import numpy as np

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
    normal_node.inputs["Strength"].default_value = 0.35
    links.new(tex.outputs["Color"], normal_node.inputs["Color"])
    links.new(normal_node.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_materials():
    n, rng = 1024, np.random.default_rng(1618)
    broad, fine = noise(n, 13, rng), noise(n, 180, rng)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    scratches = np.clip((np.sin(x * 137 + y * 51 + broad * 3) - 0.978) * 34, 0, 1)
    steel_albedo = np.array([0.105, 0.125, 0.155])[None, None, :] * (0.80 + broad[:, :, None] * 0.34)
    steel = pbr("DeadBell_FunerarySteel", steel_albedo, fine * 0.035 - scratches * 0.065,
                0.31 + fine * 0.20 + scratches * 0.13, 0.94)
    edge_albedo = np.array([0.50, 0.54, 0.59])[None, None, :] * (0.94 + fine[:, :, None] * 0.10)
    edge = pbr("DeadBell_HonedSteel", edge_albedo, fine * 0.018 - scratches * 0.04,
               0.19 + fine * 0.12, 1.0)
    patina = np.clip((noise(n, 24, rng) * 0.72 + broad * 0.28 - 0.57) * 5.0, 0, 0.72)
    bronze_albedo = np.array([0.48, 0.265, 0.075])[None, None, :] * (0.72 + broad[:, :, None] * 0.45)
    bronze_albedo = bronze_albedo * (1 - patina[:, :, None]) + np.array([0.055, 0.18, 0.135]) * patina[:, :, None]
    bronze = pbr("DeadBell_AncientBronze", bronze_albedo, fine * 0.05 + patina * 0.035,
                  0.30 + broad * 0.22 + patina * 0.22, 0.78)
    dark_bronze = pbr("DeadBell_BellInterior", bronze_albedo * 0.30, fine * 0.05,
                       0.52 + broad * 0.20, 0.82)
    grain, pores = noise(n, 75, rng), rng.random((n, n)).astype(np.float32)
    leather_albedo = np.array([0.055, 0.025, 0.015])[None, None, :] * (0.70 + grain[:, :, None] * 0.52)
    leather = pbr("DeadBell_BlackLeather", leather_albedo, grain * 0.13 + pores * 0.025,
                   0.67 + grain * 0.20, 0.0)
    return steel, edge, bronze, dark_bronze, leather


STEEL, EDGE, BRONZE, INNER_BRONZE, LEATHER = make_materials()


def simple(name, color, metallic=0, roughness=0.65):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


ENGRAVING = simple("DeadBell_Engraving", (0.012, 0.016, 0.018), 0.65, 0.58)
SEAM = simple("DeadBell_LeatherSeam", (0.012, 0.006, 0.004), 0, 0.90)


def uv(ob):
    mesh = ob.data
    layer = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        axis = max(range(3), key=lambda i: abs(poly.normal[i]))
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            if axis == 1:
                layer.data[li].uv = (co.x * 8 + 0.5, co.z * 2)
            elif axis == 2:
                layer.data[li].uv = (co.x * 12 + 0.5, co.y * 12 + 0.5)
            else:
                layer.data[li].uv = (co.y * 12 + 0.5, co.z * 3)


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


def cylinder(name, loc, radius, depth, mat, r2=None, rotation=(0, 0, 0), vertices=64, bevel=0.0007):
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


def torus(name, loc, major, minor, mat, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor,
                                    major_segments=72, minor_segments=10,
                                    location=loc, rotation=rotation)
    ob = bpy.context.object
    ob.name = name
    return finish(ob, mat, 0, True)


def sphere(name, loc, radius, mat, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=radius, location=loc)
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


# Dense blade with actual fuller geometry and continuous honed bevel facets.
STATIONS = [
    (0.025, 0.067, 0.0120, 0.017),
    (0.120, 0.074, 0.0125, 0.018),
    (0.300, 0.071, 0.0120, 0.017),
    (0.650, 0.064, 0.0105, 0.015),
    (0.850, 0.055, 0.0090, 0.012),
    (1.010, 0.041, 0.0068, 0.007),
    (1.115, 0.022, 0.0040, 0.0025),
    (1.200, 0.00015, 0.00015, 0.00005),
]
verts, faces, face_mats = [], [], []
N = 14
for z, w, t, g in STATIONS:
    section = [(-w, 0), (-w * 0.77, t), (-g, t * 0.94), (-g, t * 0.43),
               (g, t * 0.43), (g, t * 0.94), (w * 0.77, t), (w, 0),
               (w * 0.77, -t), (g, -t * 0.94), (g, -t * 0.43), (-g, -t * 0.43),
               (-g, -t * 0.94), (-w * 0.77, -t)]
    verts.extend((x, y, z) for x, y in section)
for s in range(len(STATIONS) - 1):
    for i in range(N):
        a, b = s * N + i, s * N + (i + 1) % N
        faces.append((a, b, b + N, a + N))
        face_mats.append(1 if i in (0, 6, 7, 13) else 0)
faces.extend((tuple(range(N - 1, -1, -1)), tuple((len(STATIONS) - 1) * N + i for i in range(N))))
face_mats.extend((0, 1))
mesh = bpy.data.meshes.new("Forged fuller blade")
mesh.from_pydata(verts, [], faces)
mesh.update()
blade = bpy.data.objects.new("Long funerary blade", mesh)
bpy.context.collection.objects.link(blade)
blade.data.materials.append(STEEL)
blade.data.materials.append(EDGE)
for poly, index in zip(mesh.polygons, face_mats):
    poly.material_index = index
uv(blade)

# Three restrained toll engravings sit in the fuller rather than floating above it.
for z, width in ((0.82, 0.019), (0.875, 0.016), (0.930, 0.012)):
    t = np.interp(z, [row[0] for row in STATIONS], [row[2] for row in STATIONS])
    for side in (-1, 1):
        curve("Incised toll mark", [(-width, side * (t * 0.435 + 0.0002), z),
                                    (width, side * (t * 0.435 + 0.0002), z)], 0.00075, ENGRAVING)

# Swept forged crossguard arms, with actual bell crowns suspended below them.
box("Guard centre block", (0, 0, 0.022), (0.105, 0.046, 0.043), STEEL, 0.005)
for sign in (-1, 1):
    arm_points = [(0.035, 0.024), (0.075, 0.028), (0.115, 0.043), (0.155, 0.064)]
    vv, ff = [], []
    for x, z in arm_points:
        vv.extend([(sign * x, -0.018, z - 0.010), (sign * x, 0.018, z - 0.010),
                   (sign * x, 0.018, z + 0.010), (sign * x, -0.018, z + 0.010)])
    for i in range(len(arm_points) - 1):
        for j in range(4):
            a, b = i * 4 + j, i * 4 + (j + 1) % 4
            ff.append((a, b, b + 4, a + 4))
    ff.extend(((3, 2, 1, 0), tuple((len(arm_points) - 1) * 4 + j for j in range(4))))
    me = bpy.data.meshes.new("Swept guard arm")
    me.from_pydata(vv, [], ff)
    me.update()
    ob = bpy.data.objects.new("Swept forged guard", me)
    bpy.context.collection.objects.link(ob)
    finish(ob, STEEL, 0.003)
    torus("Guard end collar", (sign * 0.155, 0, 0.064), 0.014, 0.003, BRONZE, (math.pi / 2, 0, 0))


def bell(name, x, top, scale=1.0):
    """Watertight cast shell with an open mouth and a complete inner wall."""
    outer = [(0.0, 0.015), (-0.006, 0.021), (-0.015, 0.025), (-0.030, 0.028),
             (-0.048, 0.034), (-0.063, 0.042), (-0.072, 0.051), (-0.078, 0.054)]
    inner = [(-0.078, 0.047), (-0.071, 0.045), (-0.061, 0.037), (-0.046, 0.029),
             (-0.028, 0.022), (-0.014, 0.019), (-0.006, 0.013), (0.0, 0.009)]
    profile = outer + inner
    segments = 96
    vv, ff, fm = [], [], []
    for z, radius in profile:
        for i in range(segments):
            angle = math.tau * i / segments
            vv.append((x + math.cos(angle) * radius * scale,
                       math.sin(angle) * radius * scale, top + z * scale))
    for row in range(len(profile) - 1):
        for i in range(segments):
            a, b = row * segments + i, row * segments + (i + 1) % segments
            ff.append((a, b, b + segments, a + segments))
            fm.append(1 if row >= len(outer) - 1 else 0)
    ff.append(tuple(range(segments - 1, -1, -1)))
    fm.append(0)
    ff.append(tuple((len(profile) - 1) * segments + i for i in range(segments)))
    fm.append(1)
    me = bpy.data.meshes.new(name + " hollow casting")
    me.from_pydata(vv, [], ff)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(BRONZE)
    ob.data.materials.append(INNER_BRONZE)
    for poly, index in zip(me.polygons, fm):
        poly.material_index = index
        poly.use_smooth = True
    uv(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(me)
    bm.free()
    torus(name + " cast mouth rim", (x, 0, top - 0.077 * scale), 0.051 * scale, 0.0035 * scale, BRONZE)
    for dz, radius in ((-0.021, 0.027), (-0.057, 0.039)):
        torus(name + " raised casting band", (x, 0, top + dz * scale), radius * scale, 0.0011 * scale, BRONZE)
    torus(name + " crown loop", (x, 0, top + 0.012 * scale), 0.010 * scale, 0.0025 * scale,
          BRONZE, (math.pi / 2, 0, 0))
    cylinder(name + " clapper stem", (x, 0, top - 0.048 * scale), 0.0025 * scale,
             0.064 * scale, STEEL, bevel=0.0003)
    sphere(name + " iron clapper", (x, 0, top - 0.081 * scale), 0.010 * scale, STEEL, (1, 1, 1.15))
    # Small cast crosses on four sides; their relief follows the bell surface.
    for angle in (0, math.pi / 2, math.pi, 3 * math.pi / 2):
        radial = np.array((math.cos(angle), math.sin(angle)))
        tangent = np.array((-math.sin(angle), math.cos(angle)))
        centre = np.array((x, 0.0)) + radial * (0.0335 * scale)
        z = top - 0.044 * scale
        vertical = [(centre[0], centre[1], z - 0.009 * scale),
                    (centre[0], centre[1], z + 0.009 * scale)]
        curve(name + " cast cross", vertical, 0.0008 * scale, BRONZE)
        horizontal = []
        for offset in (-0.005 * scale, 0.005 * scale):
            point = centre + tangent * offset
            horizontal.append((point[0], point[1], z + 0.002 * scale))
        curve(name + " cast cross arm", horizontal, 0.0008 * scale, BRONZE)


bell("Left funeral bell", -0.155, 0.030)
bell("Right funeral bell", 0.155, 0.030)

# Long, restrained leather grip with a continuous seam and metal ferrules.
cylinder("Tapered leather grip", (0, 0, -0.150), 0.0195, 0.265, LEATHER, r2=0.0175, bevel=0.0012)
points = []
for i in range(601):
    t = i / 600
    angle = t * math.tau * 10
    radius = 0.0178 + t * 0.0017
    points.append((math.cos(angle) * radius, math.sin(angle) * radius, -0.277 + t * 0.255))
curve("Spiral leather seam", points, 0.0008, SEAM)
for z in (-0.015, -0.282):
    cylinder("Grip bronze ferrule", (0, 0, z), 0.022, 0.018, BRONZE, bevel=0.0012)
    torus("Ferrule worn lip", (0, 0, z - 0.006), 0.0215, 0.0010, BRONZE)
cylinder("Pommel neck", (0, 0, -0.296), 0.014, 0.022, STEEL, bevel=0.001)
bell("Pommel death knell", 0, -0.305, 0.72)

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
    objects[0].name = "DeadBell_" + name.replace("DeadBell_", "")

bpy.ops.object.select_all(action="DESELECT")
for ob in bpy.context.scene.objects:
    ob.select_set(ob.type == "MESH")
path = os.path.join(OUT, "DeadBell.glb")
bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True)
print("EXPORT_OK", path)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCES, "DeadBell.blend"))

# Neutral studio renders.
scene = bpy.context.scene
world = bpy.data.worlds.new("Neutral studio")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.20, 0.22, 0.25, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.65
scene.world = world
target = bpy.data.objects.new("Aim", None)
scene.collection.objects.link(target)
target.location = (0, 0, 0.40)
cam_data = bpy.data.cameras.new("Camera")
cam = bpy.data.objects.new("Camera", cam_data)
scene.collection.objects.link(cam)
cam.location = (0.90, -1.90, 0.72)
cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.type = "ORTHO"
cam.data.ortho_scale = 1.78
scene.camera = cam
for loc, energy, size, color in (((0.8, -0.9, 1.4), 175, 0.85, (1, 0.88, 0.75)),
                                 ((-0.75, -0.25, 0.65), 125, 0.75, (0.70, 0.82, 1)),
                                 ((0.4, 0.8, 0.8), 180, 0.7, (0.90, 0.94, 1))):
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
scene.render.filepath = os.path.join(OUT, "DeadBell_preview.png")
bpy.ops.render.render(write_still=True)
print("PREVIEW_OK", scene.render.filepath)

cam.location = (0.48, -1.85, 0.04)
target.location = (0, 0, -0.08)
cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.ortho_scale = 0.64
scene.render.resolution_x = 1300
scene.render.resolution_y = 1200
scene.render.filepath = os.path.join(OUT, "DeadBell_detail.png")
bpy.ops.render.render(write_still=True)
print("DETAIL_OK", scene.render.filepath)
