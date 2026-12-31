"""One 2 m picket fence panel: blender -b --factory-startup -P tools/build_fence.py
UV.x sits inside a single plank of the texture, UV2 = (board id, height) for paint and moss."""
import bpy, os, random, math
from mathutils import Matrix, Vector
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
bpy.ops.wm.read_factory_settings(use_empty=True); random.seed(7)
objs = []
def board(verts2d, thick, m):
    n = len(verts2d); v = [Vector((x, s * thick / 2, z)) for s in (-1, 1) for x, z in verts2d]
    f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    me = bpy.data.meshes.new("b"); me.from_pydata(v, [], f); o = bpy.data.objects.new("b", me); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(); bpy.ops.object.mode_set(mode="OBJECT")
    b = o.modifiers.new("b", "BEVEL"); b.width = .005; b.segments = 3; bpy.ops.object.modifier_apply(modifier="b")
    bpy.ops.object.shade_smooth_by_angle(angle=.6)
    xs = [p[0] for p in verts2d]; w = max(xs) - min(xs); cx = (max(xs) + min(xs)) / 2
    vertical = max(p[1] for p in verts2d) - min(p[1] for p in verts2d) > w
    u1 = me.uv_layers.new(name="UVMap"); u2 = me.uv_layers.new(name="UV2"); k = random.randrange(9); off = random.random(); rid = random.random()
    for l in me.loops:
        c = me.vertices[l.vertex_index].co; a, g = (c.x - cx, c.z) if vertical else (c.z - verts2d[0][1], c.x)
        u1.data[l.index].uv = ((k + .5) / 9 + (a + c.y * .5) * .75, g * .45 + off)
        u2.data[l.index].uv = (rid, 0)
    o.matrix_world = m; bpy.ops.object.transform_apply(); 
    for l in me.loops: u2.data[l.index].uv = (rid, me.vertices[l.vertex_index].co.z)
    o.select_set(False); objs.append(o)
for i in range(13):
    h = .92 + random.uniform(-.012, .012); w = .043
    p = [(-w, .05), (w, .05), (w, h - .06), (w * .45, h - .012), (0, h), (-w * .45, h - .012), (-w, h - .06)]
    m = Matrix.Translation((-1 + (i + .5) * 2 / 13, -.032, 0)) @ Matrix.Rotation(random.gauss(0, .012), 4, "Y") @ Matrix.Rotation(random.gauss(0, .01), 4, "X")
    if i == 8: m = m @ Matrix.Rotation(.06, 4, "Y")
    board(p, .020, m)
for z in (.24, .68): board([(-1.0, z), (1.0, z), (1.0, z + .075), (-1.0, z + .075)], .034, Matrix())
board([(-.052, -.1), (.052, -.1), (.052, 1.03), (.036, 1.06), (-.036, 1.06), (-.052, 1.03)], .104, Matrix.Translation((-1, .0, 0)))
for o in objs: o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join()
os.makedirs(os.path.join(ROOT, "assets/models/fence"), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets/models/fence/fence.glb"), export_format="GLB")
print("FENCE", len(bpy.context.object.data.polygons))
