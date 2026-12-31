"""Thins the 3.9M-triangle Poly Haven jacaranda to game budget: blender -b -P tools/build_tree.py
Keeps a random subset of whole leaf cards, enlarged so the canopy stays full, and decimates bark."""
import bpy, os, random, collections
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets/models/jacaranda_tree/jacaranda_tree.gltf"))
o = next(x for x in bpy.data.objects if x.type == "MESH"); bpy.context.view_layer.objects.active = o; o.select_set(True)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.separate(type="MATERIAL"); bpy.ops.object.mode_set(mode="OBJECT")
import numpy as np
random.seed(4)
for x in [x for x in bpy.data.objects if x.type == "MESH"]:
    n = len(x.data.polygons); mat = x.data.materials[0].name; bpy.context.view_layer.objects.active = x
    if "leaves" in mat:
        me = x.data; nv = len(me.vertices)
        e = np.empty(len(me.edges) * 2, int); me.edges.foreach_get("vertices", e); e = e.reshape(-1, 2)
        lab = np.arange(nv)
        while True:                       # connected components = leaf cards
            m = np.minimum(lab[e[:, 0]], lab[e[:, 1]]); new = lab.copy()
            np.minimum.at(new, e[:, 0], m); np.minimum.at(new, e[:, 1], m); new = new[new]
            if (new == lab).all(): break
            lab = new
        ids, inv = np.unique(lab, return_inverse=True)
        KEEP = min(1.0, 330000 / n); keep = np.random.default_rng(4).random(len(ids)) < KEEP
        co = np.empty(nv * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
        cnt = np.bincount(inv); cen = np.stack([np.bincount(inv, co[:, i]) / cnt for i in range(3)], 1)
        k = min(KEEP ** -0.5 * .85, 2.2)
        co = cen[inv] + (co - cen[inv]) * k; me.vertices.foreach_set("co", co.ravel())
        me.vertices.foreach_set("select", ~keep[inv]); 
        import bmesh
        bm = bmesh.new(); bm.from_mesh(me); drop = ~keep[inv]; bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(drop)[0]], context="VERTS"); bm.to_mesh(me); bm.free()
        print("LEAVES cards", len(ids), "keep", KEEP, "scale", k)
    elif n > 60000:
        d = x.modifiers.new("d", "DECIMATE"); d.ratio = (110000 if "branch" in mat else 40000) / n; bpy.ops.object.modifier_apply(modifier="d")
    x.name = mat; print("TREE", mat, n, "->", len(x.data.polygons), x.data.vertices[0].co)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets/models/tree/tree.glb"), export_format="GLB", export_apply=True)
