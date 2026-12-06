import bpy
from collections import defaultdict

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=r'F:\AI_Workspace\Claude\Tithe\assets\characters\Male_Ranger_Feet_Boots.gltf')
for ob in bpy.context.scene.objects:
    if ob.type != 'MESH':
        continue
    mesh = ob.data
    print('MESH', ob.name, len(mesh.vertices), len(mesh.polygons))
    print('COLOR_LAYERS', [(c.name, len(c.data)) for c in mesh.color_attributes])
    for c in mesh.color_attributes:
        vals = [tuple(d.color) for d in c.data]
        print('COLOR_RANGE', c.name, tuple(min(v[i] for v in vals) for i in range(4)), tuple(max(v[i] for v in vals) for i in range(4)))
    adj = defaultdict(set)
    for e in mesh.edges:
        a, b = e.vertices
        adj[a].add(b)
        adj[b].add(a)
    remaining = set(range(len(mesh.vertices)))
    components = []
    while remaining:
        seed = remaining.pop()
        stack = [seed]
        ids = {seed}
        while stack:
            i = stack.pop()
            for j in adj[i]:
                if j in remaining:
                    remaining.remove(j)
                    ids.add(j)
                    stack.append(j)
        coords = [mesh.vertices[i].co for i in ids]
        lo = tuple(min(v[k] for v in coords) for k in range(3))
        hi = tuple(max(v[k] for v in coords) for k in range(3))
        center = tuple(sum(v[k] for v in coords) / len(coords) for k in range(3))
        components.append((len(ids), center, lo, hi))
    for index, item in enumerate(sorted(components, reverse=True)):
        print('PART', index, item)
