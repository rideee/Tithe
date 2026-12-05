"""A ribbed, riveted iron cap for Tithe, replacing the plain procedural dome.

The origin is the centre of the head. Blender +Z exports to Godot +Y and
Blender -Y exports to Godot +Z (the face). Fits ItemModel.CAP_RADII.
Run: blender.exe -b --factory-startup -P tools/make_iron_cap.py
"""
import bpy
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROPS = os.path.join(ROOT, "assets", "props")
RX, RY, RZ = 0.116, 0.14, 0.132

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
for mat in list(bpy.data.materials):
    bpy.data.materials.remove(mat)


def material(name, color, metallic, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


steel = material("Steel", (0.19, 0.21, 0.25), 0.65, 0.38)
dark = material("DarkSteel", (0.055, 0.065, 0.08), 0.72, 0.32)
brass = material("Brass", (0.38, 0.25, 0.095), 0.72, 0.38)


def mesh_object(name, verts, faces, mat):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(mat)
    return ob


def bevel(ob, width=0.0015, segments=2):
    mod = ob.modifiers.new("Soft forged edges", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod = ob.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")


def curve(name, points, radius, mat):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.resolution_u = 1
    data.bevel_depth = radius
    data.bevel_resolution = 2
    spline = data.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for point, co in zip(spline.points, points):
        point.co = (*co, 1.0)
    ob = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(mat)
    return ob


def ball(name, loc, radius, mat, scale=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, radius=radius, location=loc)
    ob = bpy.context.object
    ob.name = name
    if scale:
        ob.scale = scale
    ob.data.materials.append(mat)
    for poly in ob.data.polygons:
        poly.use_smooth = True
    return ob


def torus(name, z, radial, tube, mat):
    bpy.ops.mesh.primitive_torus_add(major_segments=48, minor_segments=8,
        major_radius=radial, minor_radius=tube, location=(0, 0, z))
    ob = bpy.context.object
    ob.name = name
    ob.scale.y = RY / RX
    ob.data.materials.append(mat)
    for poly in ob.data.polygons:
        poly.use_smooth = True
    return ob


# Eight subtly raised plates. Narrow gaps leave dark grooves below the ribs.
for panel in range(8):
    verts, faces = [], []
    rows, cols = 12, 5
    for row in range(rows + 1):
        phi = 0.035 + (math.pi / 2 - 0.035) * row / rows
        for col in range(cols + 1):
            u = col / cols
            theta = (panel + 0.035 + 0.93 * u) * math.tau / 8
            lift = 1.0 + 0.022 * math.sin(math.pi * u) * math.sin(phi)
            verts.append((RX * math.sin(phi) * math.cos(theta) * lift,
                          RY * math.sin(phi) * math.sin(theta) * lift,
                          RZ * math.cos(phi) * lift))
    for row in range(rows):
        for col in range(cols):
            a = row * (cols + 1) + col
            faces.append((a, a + 1, a + cols + 2, a + cols + 1))
    ob = mesh_object("Steel plate", verts, faces, steel)
    for poly in ob.data.polygons:
        poly.use_smooth = True
    solid = ob.modifiers.new("Forged thickness", "SOLIDIFY")
    solid.thickness = 0.0025

# Raised ribs running from the crown to the rim.
for rib in range(8):
    theta = rib * math.tau / 8
    points = []
    for i in range(17):
        phi = 0.045 + (math.pi / 2 - 0.045) * i / 16
        points.append((RX * 1.025 * math.sin(phi) * math.cos(theta),
                       RY * 1.025 * math.sin(phi) * math.sin(theta),
                       RZ * 1.025 * math.cos(phi)))
    curve("Dark rib", points, 0.0024, dark)

# Crown, broad lower band and a narrow upper band.
ball("Dark crown", (0, 0, RZ * 1.01), 0.009, dark, (1.0, 1.0, 0.45))
torus("Brass lower rim", 0.0, RX * 1.01, 0.005, brass)
torus("Dark upper rim", 0.017, RX * math.sin(math.acos(0.017 / RZ)) * 1.018, 0.0022, dark)

for i in range(16):
    theta = i * math.tau / 16
    ball("Brass rivet", (RX * 1.055 * math.cos(theta), RY * 1.055 * math.sin(theta), 0.002),
         0.0035, brass, (1.0, 1.0, 0.8))

# A tapered nasal guard with a forged ridge, not a plain rectangular strip.
verts = [
    (-0.014, -RY * 1.025, 0.022), (0.014, -RY * 1.025, 0.022),
    (0.011, -RY * 1.055, -0.037), (0.0, -RY * 1.065, -0.078),
    (-0.011, -RY * 1.055, -0.037),
    (-0.014, -RY * 1.085, 0.022), (0.014, -RY * 1.085, 0.022),
    (0.011, -RY * 1.115, -0.037), (0.0, -RY * 1.125, -0.078),
    (-0.011, -RY * 1.115, -0.037),
]
faces = [(0, 4, 3, 2, 1), (5, 6, 7, 8, 9)]
for i in range(5):
    faces.append((i, (i + 1) % 5, (i + 1) % 5 + 5, i + 5))
nasal = mesh_object("Dark nasal", verts, faces, dark)
bevel(nasal, 0.002)
curve("Brass nasal ridge", [(0, -RY * 1.09, 0.019), (0, -RY * 1.12, -0.035),
                            (0, -RY * 1.13, -0.075)], 0.0016, brass)

# Small side washers make the helmet readable in profile.
for side in (-1, 1):
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.009, depth=0.003,
        location=(side * RX * 1.02, -0.012, -0.002), rotation=(0, math.pi / 2, 0))
    ob = bpy.context.object
    ob.name = "Brass side washer"
    ob.data.materials.append(brass)
    bevel(ob, 0.0008, 1)
    ball("Dark side pin", (side * RX * 1.04, -0.012, -0.002), 0.0035, dark)

# Convert and join by material: only three draw calls in Godot.
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.convert(target="MESH")
bpy.ops.object.select_all(action="DESELECT")
for mat, name in ((steel, "Steel"), (dark, "DarkSteel"), (brass, "Brass")):
    objects = [o for o in bpy.context.scene.objects if o.type == "MESH" and mat in list(o.data.materials)]
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    joined = bpy.context.object
    joined.name = name
    joined.data.materials.clear()
    joined.data.materials.append(mat)
    joined.select_set(False)

bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=os.path.join(PROPS, "IronCap.glb"),
    export_format="GLB", use_selection=True, export_apply=True)

# Studio preview; this geometry is not exported.
bpy.ops.object.select_all(action="DESELECT")
for ob in list(bpy.context.scene.objects):
    ob.select_set(True)
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -0.086))
plane = bpy.context.object
plane.data.materials.append(material("Backdrop", (0.055, 0.065, 0.08), 0.0, 0.85))

world = bpy.context.scene.world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.12, 0.14, 0.18, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.35


def area(name, loc, power, color, size):
    data = bpy.data.lights.new(name, "AREA")
    data.energy = power
    data.color = color
    data.shape = "DISK"
    data.size = size
    ob = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(ob)
    ob.location = loc
    direction = bpy.mathutils.Vector((0, 0, 0.025)) - ob.location if hasattr(bpy, "mathutils") else None
    if direction is None:
        from mathutils import Vector
        direction = Vector((0, 0, 0.025)) - ob.location
    ob.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


# Tiny real-world scale needs modest light power.
area("Key", (0.28, -0.38, 0.42), 18, (0.82, 0.9, 1.0), 0.28)
area("Warm fill", (-0.3, -0.15, 0.15), 10, (1.0, 0.76, 0.48), 0.24)
area("Rim", (0.1, 0.3, 0.3), 22, (0.65, 0.78, 1.0), 0.2)

cam_data = bpy.data.cameras.new("Camera")
cam = bpy.data.objects.new("Camera", cam_data)
bpy.context.collection.objects.link(cam)
cam.location = (0.34, -0.48, 0.24)
from mathutils import Vector
cam.rotation_euler = (Vector((0, 0, 0.025)) - cam.location).to_track_quat("-Z", "Y").to_euler()
cam_data.type = "ORTHO"
cam_data.ortho_scale = 0.39
bpy.context.scene.camera = cam
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 48
scene.render.resolution_x = 900
scene.render.resolution_y = 900
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = os.path.join(PROPS, "IronCap_preview.png")
bpy.ops.render.render(write_still=True)
print("Iron cap exported and rendered")
