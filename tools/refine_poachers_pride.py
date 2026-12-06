"""Refined Poacher's Pride: continuous antler bow, string and trophy fangs.

Grip at origin; limbs +Z/-Z in Blender, bending -Y. Replaces only PoachersPride.glb.
Run: blender.exe -b --factory-startup -P tools/refine_poachers_pride.py
"""
import bpy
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


def pbr(stem, albedo, height, rough, metallic=0.0, normal_strength=0.35):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.85
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.85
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
    if metallic == 0:
        bsdf.inputs["Specular IOR Level"].default_value = 0.28
    for suffix, socket in (("Albedo", "Base Color"), ("Roughness", "Roughness")):
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = maps[suffix]
        links.new(tex.outputs["Color"], bsdf.inputs[socket])
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = maps["Normal"]
    normal_node = nodes.new("ShaderNodeNormalMap")
    normal_node.inputs["Strength"].default_value = normal_strength
    links.new(tex.outputs["Color"], normal_node.inputs["Color"])
    links.new(normal_node.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_materials():
    n, rng = 1024, np.random.default_rng(5772)
    broad, fine = noise(n, 12, rng), noise(n, 180, rng)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    grooves = 0.5 + 0.5 * np.sin(x * math.tau * 42 + broad * 7 + np.sin(y * 18) * 0.45)
    pores = rng.random((n, n)).astype(np.float32)
    antler_albedo = np.array([0.25, 0.175, 0.090])[None, None, :] * (0.84 + broad[:, :, None] * 0.12 + grooves[:, :, None] * 0.08)
    antler = pbr("PoachersPride_Antler", antler_albedo, grooves * 0.11 + fine * 0.025,
                  0.48 + broad * 0.22, normal_strength=0.42)
    horn_albedo = np.array([0.055, 0.043, 0.027])[None, None, :] * (0.72 + grooves[:, :, None] * 0.38)
    horn = pbr("PoachersPride_DarkHorn", horn_albedo, grooves * 0.08 + fine * 0.018,
                0.36 + broad * 0.20, normal_strength=0.32)
    grain = noise(n, 78, rng)
    leather_albedo = np.array([0.070, 0.030, 0.014])[None, None, :] * (0.70 + grain[:, :, None] * 0.52)
    leather = pbr("PoachersPride_OiledLeather", leather_albedo, grain * 0.13 + pores * 0.025,
                   0.64 + grain * 0.22)
    cord_albedo = np.array([0.20, 0.135, 0.065])[None, None, :] * (0.75 + fine[:, :, None] * 0.30)
    cord = pbr("PoachersPride_HempCord", cord_albedo, fine * 0.10, np.full((n, n), 0.88))
    bone_albedo = np.array([0.66, 0.59, 0.43])[None, None, :] * (0.82 + fine[:, :, None] * 0.20)
    bone = pbr("PoachersPride_TrophyIvory", bone_albedo, fine * 0.035 + pores * 0.018,
                0.43 + broad * 0.20)
    return antler, horn, leather, cord, bone


ANTLER, HORN, LEATHER, CORD, BONE = make_materials()


def simple(name, color, roughness=0.7):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


STRING = simple("PoachersPride_WaxedString", (0.31, 0.25, 0.15), 0.75)
SERVING = simple("PoachersPride_StringServing", (0.035, 0.025, 0.014), 0.80)


def uv(ob):
    mesh = ob.data
    layer = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        axis = max(range(3), key=lambda i: abs(poly.normal[i]))
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            if axis == 1:
                layer.data[li].uv = (co.x * 10 + 0.5, co.z * 3)
            elif axis == 2:
                layer.data[li].uv = (co.x * 14 + 0.5, co.y * 14 + 0.5)
            else:
                layer.data[li].uv = (co.y * 14 + 0.5, co.z * 4)


def tube_uv(ob, radial):
    layer = ob.data.uv_layers.active or ob.data.uv_layers.new(name="UVMap")
    for poly in ob.data.polygons:
        for li in poly.loop_indices:
            vi = ob.data.loops[li].vertex_index
            row, col = divmod(vi, radial)
            layer.data[li].uv = (col / radial, row * 0.08)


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


def cylinder(name, loc, radius, depth, mat, r2=None, vertices=64, bevel=0.0006):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius, radius2=r2, depth=depth, location=loc)
    ob = bpy.context.object
    ob.name = name
    return finish(ob, mat, bevel, True)


def torus(name, loc, major, minor, mat, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor,
                                    major_segments=64, minor_segments=10,
                                    location=loc, rotation=rotation)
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


def tube(name, points, radii, mat, radial=20, irregular=0.0):
    points = [Vector(p) for p in points]
    vv, ff = [], []
    for i, (point, radius) in enumerate(zip(points, radii)):
        tangent = (points[min(i + 1, len(points) - 1)] - points[max(0, i - 1)]).normalized()
        reference = Vector((1, 0, 0))
        if abs(tangent.dot(reference)) > 0.92:
            reference = Vector((0, 1, 0))
        normal = tangent.cross(reference).normalized()
        binormal = tangent.cross(normal).normalized()
        for j in range(radial):
            angle = math.tau * j / radial
            r = radius * (1 + irregular * math.sin(j * 3.0 + i * 0.32))
            co = point + r * (math.cos(angle) * normal + math.sin(angle) * binormal)
            vv.append(tuple(co))
    for i in range(len(points) - 1):
        for j in range(radial):
            a, b = i * radial + j, i * radial + (j + 1) % radial
            ff.append((a, b, b + radial, a + radial))
    ff.extend((tuple(range(radial - 1, -1, -1)), tuple((len(points) - 1) * radial + j for j in range(radial))))
    me = bpy.data.meshes.new(name)
    me.from_pydata(vv, [], ff)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(mat)
    for poly in me.polygons:
        poly.use_smooth = True
    tube_uv(ob, radial)
    return ob


def limb_point(side, p):
    return Vector((0.006 * math.sin(p * math.pi * 2), -0.205 * p * p, side * 0.72 * p))


# Continuous antler limbs with subtle natural variation and organic tines.
for side in (-1, 1):
    points = [limb_point(side, 0.125 + (0.865 - 0.125) * i / 72) for i in range(73)]
    radii = [0.030 * (1 - 0.77 * (0.125 + (0.865 - 0.125) * i / 72)) for i in range(73)]
    tube("Continuous antler limb", points, radii, ANTLER, radial=24, irregular=0.022)
    horn_points = [limb_point(side, 0.855 + 0.145 * i / 18) for i in range(19)]
    horn_radii = [(0.030 * (1 - 0.77 * (0.855 + 0.145 * i / 18))) * (1.055 - 0.10 * i / 18) for i in range(19)]
    tube("Tapered dark horn tip", horn_points, horn_radii, HORN, radial=24, irregular=0.018)
    for branch_index, p in enumerate((0.30, 0.48, 0.66)):
        base = limb_point(side, p)
        length = 0.075 - p * 0.025
        tine_points, tine_radii = [], []
        for i in range(24):
            t = i / 23
            point = base + Vector(((branch_index % 2 * 2 - 1) * 0.014 * math.sin(t * math.pi / 2),
                                   -length * (t ** 0.85),
                                   side * (0.038 * t + 0.008 * t * t)))
            tine_points.append(point)
            tine_radii.append(0.0095 * (1 - t) ** 0.82 + 0.00012)
        tube("Organic antler tine", tine_points, tine_radii, ANTLER, radial=18, irregular=0.025)
    # Small binding at each horn root.
    p = 0.855
    loc = limb_point(side, p)
    tangent = limb_point(side, p + 0.005) - limb_point(side, p - 0.005)
    binding = torus("Horn root binding", loc, 0.0080, 0.00075, CORD)
    binding.rotation_euler = tangent.to_track_quat("Z", "Y").to_euler()

# Taut string, central serving and two nocking markers.
curve("Taut waxed bowstring", [(0, -0.205, -0.72), (0, -0.205, 0.72)], 0.00070, STRING)
curve("Dark central string serving", [(0, -0.205, -0.043), (0, -0.205, 0.043)], 0.00115, SERVING)
for z in (-0.008, 0.008):
    torus("String nocking marker", (0, -0.205, z), 0.0016, 0.00045, CORD)

# Shaped leather handle and continuous stitched edge.
cylinder("Shaped bow grip", (0, 0, 0), 0.033, 0.170, LEATHER, r2=0.031, bevel=0.002)
points = []
for i in range(501):
    t = i / 500
    angle = t * math.tau * 9
    radius = 0.0312 + 0.0018 * t
    points.append((math.cos(angle) * radius, math.sin(angle) * radius, -0.080 + t * 0.160))
curve("Spiral grip cord", points, 0.0010, CORD)
for z in (-0.087, 0.087):
    torus("Antler grip collar", (0, 0, z), 0.032, 0.0022, ANTLER)

# Draped trophy cord and three curved, tapered fangs with binding at their roots.
cord_points = []
for i in range(45):
    t = i / 44
    cord_points.append((-0.032 + 0.064 * t, -0.018 - 0.008 * math.sin(t * math.pi),
                        -0.095 - 0.014 * math.sin(t * math.pi)))
curve("Draped trophy cord", cord_points, 0.00125, CORD)
for index, x in enumerate((-0.024, 0.0, 0.024)):
    root = Vector((x, -0.026, -0.111 - 0.008 * (index == 1)))
    fang_points, fang_radii = [], []
    for i in range(28):
        t = i / 27
        fang_points.append(root + Vector(((index - 1) * 0.006 * t * t,
                                          -0.009 * math.sin(t * math.pi / 2),
                                          -0.043 * t)))
        fang_radii.append(0.0060 * (1 - t) ** 0.72 + 0.00010)
    tube("Curved trophy fang", fang_points, fang_radii, BONE, radial=20, irregular=0.012)
    curve("Fang attachment loop", [(x, -0.020, -0.102), tuple(root + Vector((0, 0, 0.003)))], 0.0009, CORD)
    for dz in (0.001, 0.004):
        torus("Fang root lashing", root + Vector((0, 0, dz)), 0.0058, 0.00065, CORD)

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
    objects[0].name = "PoachersPride_" + name.replace("PoachersPride_", "")

bpy.ops.object.select_all(action="DESELECT")
for ob in bpy.context.scene.objects:
    ob.select_set(ob.type == "MESH")
path = os.path.join(OUT, "PoachersPride.glb")
bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True)
print("EXPORT_OK", path)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCES, "PoachersPride.blend"))

# Neutral studio renders.
scene = bpy.context.scene
world = bpy.data.worlds.new("Neutral studio")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.20, 0.22, 0.24, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.65
scene.world = world
target = bpy.data.objects.new("Aim", None)
scene.collection.objects.link(target)
target.location = (0, -0.08, 0)
cam_data = bpy.data.cameras.new("Camera")
cam = bpy.data.objects.new("Camera", cam_data)
scene.collection.objects.link(cam)
cam.location = (1.15, -1.65, 0.30)
cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.type = "ORTHO"
cam.data.ortho_scale = 1.68
scene.camera = cam
for loc, energy, size, color in (((0.65, -0.65, 0.85), 140, 0.70, (1, 0.90, 0.76)),
                                 ((-0.60, -0.20, 0.15), 100, 0.65, (0.72, 0.84, 1)),
                                 ((0.40, 0.60, 0.35), 150, 0.60, (0.92, 0.95, 1))):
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
scene.render.filepath = os.path.join(OUT, "PoachersPride_preview.png")
bpy.ops.render.render(write_still=True)
print("PREVIEW_OK", scene.render.filepath)

cam.location = (0.48, -0.85, 0.12)
target.location = (0, -0.035, -0.035)
cam.rotation_euler = (target.location - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.ortho_scale = 0.42
scene.render.resolution_x = 1300
scene.render.resolution_y = 1200
scene.render.filepath = os.path.join(OUT, "PoachersPride_detail.png")
bpy.ops.render.render(write_still=True)
print("DETAIL_OK", scene.render.filepath)
