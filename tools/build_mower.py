"""Builds the robot mower: blender -b --factory-startup -P tools/build_mower.py -- [--render out.png] [--no-bake] [--only=mower|dock] [--hq]

--only bakes and exports just that model. --hq restores 4K supersampled baking for release assets.

The shell is one analytic surface. Every detail that sits on it (visor, eyes,
stripes, vents, LEDs) is a patch projected onto that surface, so nothing floats
or clips. Front of the mower is +Y, which glTF turns into Godot's -Z.
"""
import bpy, math, sys, os
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ONLY = next((a.split("=")[1] for a in ARGS if a.startswith("--only=")), "")
HQ = "--hq" in ARGS
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets/models/mower")

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

A, B, H, Z0 = 0.185, 0.30, 0.150, 0.098   # half width, half length, dome height, rim height
N, P = 3.3, 2.7                            # plan squareness, dome squareness


# ---------- analytic shell ----------
def deform(p):
    x, y, z = p
    k = y / B
    x *= 1.0 - 0.10 * max(k, 0) ** 2                 # nose tapers
    z = Z0 + (z - Z0) * (1.0 - 0.17 * k - 0.05 * k * k)  # nose lower than tail
    return Vector((x, y, z))

def plan(x, y): return (abs(x / A) ** N + abs(y / B) ** N) ** (1 / N)

def from_top(x, y):
    r = min(plan(x, y), 0.9999)
    return deform((x, y, Z0 + H * (1 - r ** P) ** (1 / P)))

def from_front(x, h, sign=1):
    r = (1 - min(max(h, 0), .999) ** P) ** (1 / P)
    return deform((x, sign * B * max(r ** N - abs(x / A) ** N, 1e-6) ** (1 / N), Z0 + H * h))

def from_side(y, h, sign=1):
    r = (1 - min(max(h, 0), .999) ** P) ** (1 / P)
    return deform((sign * A * max(r ** N - abs(y / B) ** N, 1e-6) ** (1 / N), y, Z0 + H * h))

def normal(f, u, v, outward):
    e = 1e-3
    n = (f(u + e, v) - f(u - e, v)).cross(f(u, v + e) - f(u, v - e)).normalized()
    return n if n.dot(outward) > 0 else -n


# ---------- mesh helpers ----------
def mesh(name, verts, faces, mat, sharp=35):
    m = bpy.data.meshes.new(name)
    m.from_pydata(verts, [], faces)
    m.validate()
    o = bpy.data.objects.new(name, m)
    scene.collection.objects.link(o)
    m.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=1e-6)
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(sharp))
    return o

def rings(name, loops, mat, cap0=True, cap1=True, closed=True, sharp=35):
    n = len(loops[0]); v = [p for l in loops for p in l]; f = []
    for i in range(len(loops) - 1):
        for j in range(n if closed else n - 1):
            k = (j + 1) % n
            f.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
    if cap0: f.append(tuple(range(n)))
    if cap1: f.append(tuple((len(loops) - 1) * n + j for j in range(n)))
    return mesh(name, v, f, mat, sharp)

def patch(name, f, cu, cv, ru, rv, mat, lift=0.003, sq=4.0, outward=(0, 0, 1), seg=64, bevel=0.12, out_n=None):
    """Rounded pad hugging surface f, centred at (cu, cv), with a soft bevelled edge."""
    outward = Vector(outward); loops = []
    prof = [(1.0, -0.004)] + [(1 - bevel * (1 - math.cos(a)), lift * math.sin(a))
            for a in [i * math.pi / 10 for i in range(6)]] + [(s, lift) for s in (.7, .5, .3, .12)]
    for s, h in prof:
        l = []
        for j in range(seg):
            t = 2 * math.pi * j / seg; c, d = math.cos(t), math.sin(t)
            u = cu + ru * s * math.copysign(abs(c) ** (2 / sq), c)
            v = cv + rv * s * math.copysign(abs(d) ** (2 / sq), d)
            l.append(f(u, v) + normal(f, u, v, outward) * h)
        loops.append(l)
    return rings(name, loops, mat, cap0=False)

def lathe(name, prof, mat, axis="X", seg=72, at=(0, 0, 0), sharp=35):
    """prof: (radius, offset along axis)."""
    loops = []
    for r, a in prof:
        l = []
        for j in range(seg):
            t = 2 * math.pi * j / seg; c, s = r * math.cos(t), r * math.sin(t)
            p = {"X": (a, c, s), "Y": (c, a, s), "Z": (c, s, a)}[axis]
            l.append(Vector(p) + Vector(at))
        loops.append(l)
    return rings(name, loops, mat, sharp=sharp)

def tube(name, path, r, mat, seg=16, flat=1.0):
    path = [Vector(p) for p in path]; loops = []
    ref = Vector((0, 0, 1)); n = len(path)
    ends = 5
    for i, p in enumerate(path):
        t = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        if abs(t.dot(ref)) > .95: ref = Vector((0, 1, 0))
        s = t.cross(ref).normalized(); u = s.cross(t).normalized()
        def ring(q, k): return [q + (s * math.cos(a) * flat + u * math.sin(a)) * r * k
                                for a in [2 * math.pi * j / seg for j in range(seg)]]
        if i == 0:
            loops += [ring(p - t * r * math.cos(a), max(math.sin(a), .02)) for a in [k * math.pi / 2 / ends for k in range(ends)]]
        loops.append(ring(p, 1))
        if i == n - 1:
            loops += [ring(p + t * r * math.sin(a), max(math.cos(a), .02)) for a in [k * math.pi / 2 / ends for k in range(1, ends + 1)]]
    return rings(name, loops, mat, sharp=50)

def fillet(pts, r=.004, n=4):
    """Round the inner corners of a lathe profile."""
    out = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        a, b, c = Vector(a), Vector(b), Vector(c)
        d = min(r, (a - b).length * .45, (c - b).length * .45)
        p, q = b + (a - b).normalized() * d, b + (c - b).normalized() * d
        for i in range(n + 1):
            t = i / n; out.append(tuple((1 - t) ** 2 * p + 2 * t * (1 - t) * b + t * t * q))
    return out + [pts[-1]]


# ---------- materials: paint with worn edges, dust in the crevices ----------
def worn(name, col, rough, metal=0.0, chip=(.16, .15, .14), chip_amt=.5, dirt_amt=.8, coat=True):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; N_ = nt.nodes; L = nt.links; bsdf = N_["Principled BSDF"]
    def node(t, **kw):
        n = N_.new(t)
        for k, v in kw.items(): setattr(n, k, v)
        return n
    def ramp(src, a, b):
        r = node("ShaderNodeMapRange"); r.inputs["From Min"].default_value = a; r.inputs["From Max"].default_value = b
        L.new(src, r.inputs["Value"]); return r.outputs["Result"]
    def math_(op, a, b):
        n = node("ShaderNodeMath", operation=op)
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            else: L.new(v, n.inputs[i])
        return n.outputs[0]
    def mix(f, a, b):
        n = node("ShaderNodeMix", data_type="RGBA"); L.new(f, n.inputs["Factor"])
        for s, v in (("A", a), ("B", b)):
            i = next(i for i in n.inputs if i.name == s and i.type == "RGBA")
            if isinstance(v, tuple): i.default_value = (*v, 1)
            else: L.new(v, i)
        return next(o for o in n.outputs if o.type == "RGBA")
    tc = node("ShaderNodeTexCoord").outputs["Object"]
    def noise(scale, detail=6, stretch=None):
        n = node("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = scale; n.inputs["Detail"].default_value = detail
        v = tc
        if stretch:
            mp = node("ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch; L.new(tc, mp.inputs["Vector"]); v = mp.outputs[0]
        L.new(v, n.inputs["Vector"]); return n.outputs["Fac"]
    # edges: difference between the bevelled and the true normal
    bev = node("ShaderNodeBevel", samples=8 if HQ else 4); bev.inputs["Radius"].default_value = .006
    geo = node("ShaderNodeNewGeometry")
    dot = node("ShaderNodeVectorMath", operation="DOT_PRODUCT")
    L.new(bev.outputs[0], dot.inputs[0]); L.new(geo.outputs["Normal"], dot.inputs[1])
    edge = ramp(math_("SUBTRACT", 1.0, dot.outputs["Value"]), .01, .12)
    chips = ramp(math_("ADD", math_("MULTIPLY", edge, .34), noise(42, 9)), .70, .73)
    chips = math_("MULTIPLY", chips, chip_amt * 1.6)
    scr = math_("MULTIPLY", ramp(noise(60, 3, (1, .05, 1)), .66, .72), .22 * chip_amt)
    ao = node("ShaderNodeAmbientOcclusion", samples=16 if HQ else 4); ao.inputs["Distance"].default_value = .05
    cav = ramp(ao.outputs["AO"], .85, .35)
    pos = node("ShaderNodeSeparateXYZ"); L.new(tc, pos.inputs[0])
    low = ramp(pos.outputs["Z"], .17, .03)
    dirt = math_("MULTIPLY", math_("ADD", math_("MULTIPLY", cav, .8), math_("MULTIPLY", low, .55)), ramp(noise(16, 8), .30, .68))
    dirt = math_("MINIMUM", math_("MULTIPLY", dirt, dirt_amt), .85)
    tone = mix(ramp(noise(7, 3), .3, .7), tuple(c * .90 for c in col), tuple(min(c * 1.05, 1) for c in col))
    c1 = mix(scr, tone, tuple(min(c * 1.3 + .05, 1) for c in col))
    c2 = mix(chips, c1, chip)
    c3 = mix(dirt, c2, (.115, .085, .045))
    rgh = math_("ADD", math_("ADD", rough, math_("MULTIPLY", noise(26, 6), .14)), math_("ADD", math_("MULTIPLY", dirt, .45), math_("MULTIPLY", chips, .2)))
    met = math_("MULTIPLY", math_("SUBTRACT", 1.0, dirt), metal)
    L.new(c3, bsdf.inputs["Base Color"]); L.new(rgh, bsdf.inputs["Roughness"]); L.new(met, bsdf.inputs["Metallic"])
    orm = node("ShaderNodeCombineColor", name="ORM")
    L.new(ao.outputs["AO"], orm.inputs[0]); L.new(rgh, orm.inputs[1]); L.new(met, orm.inputs[2])
    col_out = node("ShaderNodeEmission", name="EMIT_COL"); L.new(c3, col_out.inputs[0])
    orm_out = node("ShaderNodeEmission", name="EMIT_ORM"); L.new(orm.outputs[0], orm_out.inputs[0])
    return m

def plain(name, col, rough, metal=0, emit=0, coat=0):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal; b.inputs["Coat Weight"].default_value = coat
    b.inputs["Emission Color"].default_value = (*col, 1); b.inputs["Emission Strength"].default_value = emit
    return m

CREAM = worn("Cream", (.80, .70, .52), .24)
CORAL = worn("Coral", (.78, .135, .035), .26)
DARK = worn("Dark", (.030, .032, .036), .52, chip=(.20, .19, .18), chip_amt=.35)
RUBBER = worn("Rubber", (.018, .018, .019), .80, chip_amt=0, dirt_amt=1.1)
STEEL = worn("Steel", (.62, .60, .57), .26, metal=1.0, chip=(.30, .13, .05), chip_amt=.55, dirt_amt=.6)
GLASS = plain("VisorGlass", (.006, .008, .011), .05, coat=1)
EYE = plain("Eye", (1.0, .62, .22), .4, emit=5)
LED = plain("Led", (.45, 1.0, .35), .4, emit=3)

groups = {}
def add(group, *objs): groups.setdefault(group, []).extend(objs); return objs

# ---------- shell ----------
SEG = 128
def outline(s, z, inset=0):
    l = []
    for j in range(SEG):
        t = 2 * math.pi * j / SEG; c, d = math.cos(t), math.sin(t)
        x = (A * s - inset) * math.copysign(abs(c) ** (2 / N), c); y = (B * s - inset) * math.copysign(abs(d) ** (2 / N), d)
        l.append(deform((x, y, z)))
    return l
dome = [outline(1, Z0, .010), outline(1, Z0, .003), outline(1, Z0 + .0015, .0008)]
for i in range(1, 40):
    a = i / 40 * math.pi / 2
    dome.append(outline(math.cos(a) ** (2 / P), Z0 + H * math.sin(a) ** (2 / P)))
add("Body", rings("shell", dome, CREAM))
# recessed seam, then the dark lower skirt that flares over the blades
skirt = [(.955, Z0 + .004), (.955, Z0 - .006), (.985, Z0 - .008), (1.008, Z0 - .012), (1.015, Z0 - .020), (1.03, .060), (1.035, .050), (1.028, .044), (1.0, .042), (.90, .046)]
add("Body", rings("skirt", [outline(s, z) for s, z in skirt], DARK))

# ---------- face ----------
add("Glass", patch("visor", from_front, 0, .50, .128, .27, GLASS, lift=.004, sq=4.5, outward=(0, 1, 0), bevel=.06, seg=96))
add("Body", patch("visor_frame", from_front, 0, .50, .140, .335, DARK, lift=.0022, sq=4.5, outward=(0, 1, 0), bevel=.05, seg=96))
for s, n in ((-1, "EyeL"), (1, "EyeR")):
    add(n, patch(n, from_front, s * .056, .50, .020, .150, EYE, lift=.0056, sq=2.4, outward=(0, 1, 0), bevel=.25))

# ---------- top ----------
for s in (-1, 1):   # twin racing stripes
    add("Body", patch("stripe", from_top, s * .026, .035, .0135, .170, CORAL, lift=.0022, sq=14, bevel=.10, seg=128))
add("Body", patch("btn_pad", from_top, 0, -.155, .062, .062, DARK, lift=.004, sq=2.0, bevel=.10))
c = from_top(0, -.155); nrm = normal(from_top, 0, -.155, Vector((0, 0, 1)))
btn = lathe("button", fillet([(.0, .024), (.030, .022), (.037, .016), (.037, .0)][::-1], .006), CORAL, "Z", at=(0, 0, 0))
ring = lathe("btn_ring", fillet([(.047, 0), (.047, .008), (.041, .008), (.041, 0)], .002), STEEL, "Z")
for o in (btn, ring): o.rotation_mode = "QUATERNION"; o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(nrm); o.location = c
add("Body", btn, ring)
for s in (-1, 1):
    for i in range(5):
        add("Body", patch("vent", from_top, s * .105, -.175 + i * .021, .030, .0052, DARK, lift=.0014, sq=5, bevel=.3, seg=40))
add("Body", patch("led_plate", from_top, .101, .055, .017, .078, DARK, lift=.0022, sq=6, bevel=.10))
for i in range(5):
    add(f"Led{i}", patch(f"Led{i}", from_top, .101, -.001 + i * .028, .0088, .0088, LED, lift=.0046, sq=3, bevel=.3, seg=32))
for x, y in ((-.115, .13), (-.098, .03), (-.148, -.23), (.148, -.23)):    # screws
    c = from_top(x, y); q = Vector((0, 0, 1)).rotation_difference(normal(from_top, x, y, Vector((0, 0, 1))))
    o = lathe("screw", fillet([(.0065, -.002), (.0065, .0016), (.0030, .0022), (.0026, .0008), (0.0002, .0008)], .0006), STEEL, "Z", seg=24)
    o.rotation_mode = "QUATERNION"; o.rotation_quaternion = q; o.location = c; add("Body", o)
# side badge stripes
for s in (-1, 1):
    add("Body", patch("side", lambda y, h, s=s: from_side(y, h, s), .10, .36, .080, .085, CORAL, lift=.0022, sq=9, outward=(s, 0, 0), bevel=.08))

# ---------- bumper, handle ----------
def bump(t):
    c, d = math.cos(t), math.sin(t)
    p = deform(((A + .016) * math.copysign(abs(c) ** (2 / N), c), (B + .018) * abs(d) ** (2 / N), .072)); p.z = .072; return p
add("Body", tube("bumper", [bump(math.radians(a)) for a in range(28, 153, 3)], .0115, CORAL, flat=.8))
hp = [from_top(-.088, -.235) - Vector((0, 0, .004))]
top = hp[0].z + .042
for i in range(9):
    a = i / 8 * math.pi / 2; hp.append(Vector((-.088 + .022 * (1 - math.cos(a)), -.235, top - .022 + .022 * math.sin(a))))
hp += [Vector((-p.x, p.y, p.z)) for p in hp[::-1]]
add("Body", tube("handle", hp, .0095, DARK))
add("Body", tube("handle_grip", [Vector((x, -.235, top)) for x in (-.045, -.02, .02, .045)], .0125, RUBBER))

# ---------- antenna (own pivot so it can wobble) ----------
base = from_top(-.128, -.055)
ant = lathe("ant_base", fillet([(.012, -.004), (.012, .006), (.006, .012), (.0045, .024), (.0001, .025)], .002), DARK, "Z", 32)
rod = tube("ant_rod", [(0, 0, .02), (0, 0, .08), (0, 0, .135)], .0021, STEEL, 10)
tip = lathe("ant_tip", [(max(.0105 * math.sin(a), .0002), .142 - .0105 * math.cos(a)) for a in [i * math.pi / 16 for i in range(17)]], CORAL, "Z", 32)
add("Antenna", ant, rod, tip)

# ---------- wheels ----------
def wheel(group, r, w, lugs, s):
    R = r - .008
    tyre = lathe("tyre", fillet([(R * .64, -w * .40), (R * .80, -w * .50), (R * .95, -w * .47), (R, -w * .36), (R, w * .36), (R * .95, w * .47), (R * .80, w * .50), (R * .64, w * .40)], .005), RUBBER, "X")
    out = [tyre]
    for i in range(lugs):
        for side in (-1, 1):      # chevron tread
            t0 = 2 * math.pi * (i + (.5 if side > 0 else 0)) / lugs
            v = []
            for lift, k in ((-.004, 1.0), (.005, 1.0), (.008, .80)):
                for du, dv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    ax = side * w * (.245 + .235 * dv * (k if lift > .006 else 1))
                    t = t0 + du * k * (math.pi / lugs) * .50 + (ax / w) * side * .30
                    q = R + lift - (.006 if abs(ax) > w * .42 else 0)
                    v.append(Vector((ax, q * math.cos(t), q * math.sin(t))))
            f = [(8, 9, 10, 11)] + [(l * 4 + j, l * 4 + (j + 1) % 4, l * 4 + 4 + (j + 1) % 4, l * 4 + 4 + j) for l in (0, 1) for j in range(4)]
            out.append(mesh("lug", v, f, RUBBER, 25))
    hub = [(R * .68, w * .30), (R * .68, w * .43), (R * .60, w * .45), (R * .56, w * .30), (R * .30, w * .26), (R * .26, w * .46), (R * .14, w * .50), (.0002, w * .50)]
    out.append(lathe("hub", fillet([(a, b * s) for a, b in hub], .003), CREAM, "X"))
    out.append(lathe("hub_back", fillet([(R * .68, -s * w * .3), (.0002, -s * w * .3)], .003), DARK, "X", 48))
    out.append(lathe("cap", fillet([(R * .15, s * w * .49), (R * .15, s * w * .545), (.0002, s * w * .56)], .002), CORAL, "X", 32))
    for i in range(5):
        t = 2 * math.pi * i / 5
        out.append(lathe("bolt", fillet([(.0050, s * w * .25), (.0050, s * w * .33), (.0002, s * w * .34)], .001), STEEL, "X", 6 if r > .08 else 12, at=(0, R * .43 * math.cos(t), R * .43 * math.sin(t)), sharp=20))
    add(group, *out)
WR, WW = .118, .066
wheel("WheelL", WR, WW, 15, -1); wheel("WheelR", WR, WW, 15, 1)
wheel("CasterL", .050, .034, 11, -1); wheel("CasterR", .050, .034, 11, 1)
WHEEL_AT = {"WheelL": (-.236, -.145, WR), "WheelR": (.236, -.145, WR), "CasterL": (-.196, .215, .050), "CasterR": (.196, .215, .050)}
for s in (-1, 1):
    add("Body", lathe("axle", fillet([(.034, s * .16), (.034, s * .203), (.0002, s * .205)], .004), DARK, "X", 40, at=(0, -.145, WR)))
    add("Body", lathe("axle_f", fillet([(.013, s * .14), (.013, s * .182), (.0002, s * .184)], .002), STEEL, "X", 24, at=(0, .215, .050)))
    # fender: rounded blade swept over the rear wheel
    loops = []; R0 = WR + .012
    for i in range(41):
        a = math.radians(14 + i * 152 / 40); e = min(i, 40 - i) / 4; k = min(1, math.sqrt(max(1 - (1 - min(e, 1)) ** 2, .02)))
        l = []
        for j in range(28):
            t = 2 * math.pi * j / 28; cx = math.copysign(abs(math.cos(t)) ** .45, math.cos(t)) * .044 * (.75 + .25 * k); cr = math.copysign(abs(math.sin(t)) ** .8, math.sin(t)) * .0050 * k
            rr = R0 + cr + .006 - 5.5 * cx * cx
            l.append(Vector((s * (.232 + cx), -.145 + rr * math.cos(a), WR + rr * math.sin(a))))
        loops.append(l)
    add("Body", rings("fender", loops, CREAM, sharp=50))

# ---------- spinning blades ----------
add("Blade", lathe("disc", fillet([(.0002, .010), (.03, .010), (.036, .004), (.150, .003), (.156, .0), (.150, -.003), (.0002, -.003)], .002), STEEL, "Z", 64))
TOOTH_V = [Vector(p) for p in ((.0, -.017, .0028), (.255, -.011, .0022), (.262, .004, .0), (.250, .017, -.0012), (.0, .017, -.0012), (.0, -.017, -.0012), (.255, -.011, -.0012))]
TOOTH_F = [(0, 1, 2, 3, 4), (5, 4, 3, 2, 6), (0, 5, 6, 1), (1, 6, 2), (0, 4, 5)]
for i in range(4):
    add(f"Tooth{i}", mesh(f"tooth{i}", TOOTH_V, TOOTH_F, STEEL, 10))

# ---------- join per group, bevel nothing (profiles are filleted), place ----------
final = {}
for g, objs in groups.items():
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(objs) > 1: bpy.ops.object.join()
    o = bpy.context.object; o.name = g; o.data.name = g; final[g] = o
for g, at in WHEEL_AT.items(): final[g].location = at
final["Antenna"].location = base; final["Antenna"].rotation_euler = (math.radians(14), math.radians(-6), 0)
final["Blade"].location = (0, .06, .036)
for i in range(4):
    t = final[f"Tooth{i}"]
    t.parent = final["Blade"]
    t.rotation_euler = (0, 0, i * math.pi / 2)
baked = [o for g, o in final.items() if g in ("Body", "Antenna", "Blade") or g.startswith(("Wheel", "Caster", "Tooth"))]
print("TRIS", sum(len(p.vertices) - 2 for o in final.values() for p in o.data.polygons))

scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"
MATS = [CREAM, CORAL, DARK, RUBBER, STEEL]

def bake_and_export(name, baked, everything, active):
    """Bake every worn material into one atlas, swap it in, export a GLB."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in baked: o.select_set(True)
    bpy.context.view_layer.objects.active = active
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.002, area_weight=0.3)
    bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=.002)
    bpy.ops.object.mode_set(mode="OBJECT")
    scene.cycles.samples = 6 if HQ else 2; scene.render.bake.margin = 6 if HQ else 4
    bake_res = 4096 if HQ else 2048
    imgs = {}
    for kind in ("COL", "ORM"):
        im = bpy.data.images.new(f"{name}_{kind.lower()}", bake_res, bake_res); imgs[kind] = im
        if kind == "ORM": im.colorspace_settings.name = "Non-Color"
        for m in MATS:
            nt = m.node_tree; t = nt.nodes.new("ShaderNodeTexImage"); t.image = im; nt.nodes.active = t
            nt.links.new(nt.nodes["EMIT_" + kind].outputs[0], nt.nodes["Material Output"].inputs["Surface"])
        bpy.ops.object.bake(type="EMIT")
        if bake_res != 2048: im.scale(2048, 2048)
        im.filepath_raw = os.path.join(OUT, im.name + ".png"); im.file_format = "PNG"; im.save()
    fin = bpy.data.materials.new(name + "_baked"); fin.use_nodes = True; nt = fin.node_tree; b = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexImage"); tc.image = imgs["COL"]; to = nt.nodes.new("ShaderNodeTexImage"); to.image = imgs["ORM"]
    sp = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(to.outputs[0], sp.inputs[0])
    nt.links.new(tc.outputs[0], b.inputs["Base Color"]); nt.links.new(sp.outputs[1], b.inputs["Roughness"]); nt.links.new(sp.outputs[2], b.inputs["Metallic"])
    for o in baked:
        o.data.materials.clear(); o.data.materials.append(fin)
        for p in o.data.polygons: p.material_index = 0
    root = bpy.data.objects.new(name.capitalize(), None); scene.collection.objects.link(root)
    for o in everything:
        if o.parent is None: o.parent = root
    bpy.ops.object.select_all(action="DESELECT")
    for o in [root, *everything]: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_apply=True)

# ---------- charging dock (origin = where the mower parks, tower behind it at -Y) ----------
def plate(s, z, w=.36, l=.48):
    v = []
    for j in range(96):
        t = 2 * math.pi * j / 96; c, d = math.cos(t), math.sin(t)
        v.append(Vector((w * s * math.copysign(abs(c) ** .45, c), l * s * math.copysign(abs(d) ** .45, d) - .02, z)))
    return v
def tower(k, z, y0=-.40): 
    v = []
    for j in range(80):
        t = 2 * math.pi * j / 80; c, d = math.cos(t), math.sin(t)
        v.append(Vector((.165 * k * math.copysign(abs(c) ** .5, c), y0 + .055 * k * math.copysign(abs(d) ** .6, d) - .10 * max(z - .1, 0) ** 1.2, z)))
    return v
dock = [rings("plate", [plate(1.0, .0), plate(1.0, .006), plate(.985, .014), plate(.94, .020), plate(.80, .022), plate(.4, .022)], DARK)]
dock += [tube("track", [(s * .236, y, .022) for y in (-.25, -.1, .1, .3)], .016, RUBBER, flat=2.0) for s in (-1, 1)]
tw = [(1.03, .015), (1.03, .06), (1.0, .066)]
dock.append(rings("tower_foot", [tower(k, z) for k, z in tw], DARK))
tl = [tower(1.0, .064 + i * .02) for i in range(17)]
for i in range(1, 9): a = i / 8 * math.pi / 2; tl.append(tower(.35 + .65 * math.cos(a), .384 + .055 * math.sin(a)))
dock.append(rings("tower", tl, CREAM))
dock.append(rings("tower_band", [tower(k, z) for k, z in ((1.0, .300), (1.03, .303), (1.035, .315), (1.03, .327), (1.0, .330))], CORAL))
halo = tube("Halo", [(.075 * math.cos(a), -.352 - .10 * max(.2 + .075 * math.sin(a) - .1, 0) ** 1.2, .2 + .075 * math.sin(a)) for a in [math.radians(i) for i in range(-60, 241, 6)]], .0075, EYE)
dock += [tube("contact", [(s * .03, -.350, .125), (s * .03, -.315, .125)], .009, STEEL) for s in (-1, 1)]
bpy.ops.object.select_all(action="DESELECT")
for o in dock: o.select_set(True)
bpy.context.view_layer.objects.active = dock[0]; bpy.ops.object.join(); dock = bpy.context.object; dock.name = "DockBody"

if "--no-bake" not in ARGS:
    for o in (dock, halo): o.location.x = 5       # keep the two bakes from occluding each other
    if ONLY != "dock": bake_and_export("mower", baked, list(final.values()), final["Body"])
    for o in (dock, halo): o.location.x = 0
    for o in final.values():
        if o.parent is None or o.parent.type == "EMPTY": o.location.x += 5
    if ONLY != "mower": bake_and_export("dock", [dock], [dock, halo], dock)
    for o in final.values():
        if o.parent is None or o.parent.type == "EMPTY": o.location.x -= 5
for o in (dock, halo): o.location.x += 1.0; o.location.y -= .1

if "--render" in ARGS:
    w = bpy.data.worlds.new("w"); scene.world = w; w.use_nodes = True
    hdr = os.path.join(ROOT, "assets/hdri/evening_meadow.hdr")
    if os.path.exists(hdr):
        e = w.node_tree.nodes.new("ShaderNodeTexEnvironment"); e.image = bpy.data.images.load(hdr); w.node_tree.links.new(e.outputs[0], w.node_tree.nodes["Background"].inputs[0])
    else: w.node_tree.nodes["Background"].inputs[0].default_value = (.5, .6, .8, 1)
    bpy.ops.mesh.primitive_plane_add(size=20); bpy.context.object.data.materials.append(plain("floor", (.10, .13, .06), .9))
    sun = bpy.data.lights.new("sun", "SUN"); sun.energy = 4; sun.angle = .02; sun.color = (1, .82, .6); so = bpy.data.objects.new("sun", sun); so.rotation_euler = (math.radians(50), 0, math.radians(125)); scene.collection.objects.link(so)
    cam = bpy.data.cameras.new("c"); cam.lens = 60; co = bpy.data.objects.new("c", cam); scene.collection.objects.link(co); scene.camera = co
    scene.render.resolution_x, scene.render.resolution_y = 960, 640; scene.cycles.samples = 48; scene.cycles.use_denoising = True; scene.view_settings.view_transform = "AgX"
    out = ARGS[ARGS.index("--render") + 1]
    for i, p in enumerate(((.95, 1.15, .62), (-.9, -1.15, .85), (1.6, 1.4, .8))):
        co.location = p; co.rotation_euler = (Vector((0, 0, .11)) - Vector(p)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = out.replace(".png", f"_{i}.png"); bpy.ops.render.render(write_still=True)
