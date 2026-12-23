"""Small mesh kit for the character builder: lofted parts, skin weights, baked occlusion, GLB writer.
Everything is authored in Godot axes: +Y up, -Z forward, +X the character's right."""
import json, struct
import numpy as np

BONES = [  # name, parent, rest position in model space. All rest rotations are identity.
    ("hips", -1, (0, .95, .01)), ("spine", 0, (0, 1.06, .01)), ("chest", 1, (0, 1.24, .015)),
    ("neck", 2, (0, 1.465, .02)), ("head", 3, (0, 1.555, .01)), ("hair", 4, (0, 1.60, .10)),
    ("arm_R", 2, (.185, 1.405, .015)), ("fore_R", 6, (.365, 1.1905, .015)), ("hand_R", 7, (.529, .995, .005)), ("fing_R", 8, (.583, .930, .0)),
    ("arm_L", 2, (-.185, 1.405, .015)), ("fore_L", 10, (-.365, 1.1905, .015)), ("hand_L", 11, (-.529, .995, .005)), ("fing_L", 12, (-.583, .930, .0)),
    ("leg_R", 0, (.095, .92, .01)), ("shin_R", 14, (.102, .50, .0)), ("foot_R", 15, (.108, .085, .02)),
    ("leg_L", 0, (-.095, .92, .01)), ("shin_L", 17, (-.102, .50, .0)), ("foot_L", 18, (-.108, .085, .02)),
    ("skirt_FR", 0, (.12, 1.0, -.07)), ("skirt_FL", 0, (-.12, 1.0, -.07)),
    ("skirt_BR", 0, (.09, 1.0, .10)), ("skirt_BL", 0, (-.09, 1.0, .10)),
]
BI = {b[0]: i for i, b in enumerate(BONES)}
BP = {b[0]: np.array(b[2], float) for b in BONES}
SLOTS = ["skin", "hair", "coat", "trim", "linen", "breeches", "boots", "leather", "brass", "hat", "accent", "vest", "steel", "stocking", "eye", "dark", "stubble", "lip", "cloth2"]
SI = {s: i for i, s in enumerate(SLOTS)}

def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

class Mesh:
    """Triangle soup with shared vertices; corner data split by (vertex, slot)."""
    def __init__(self):
        self.p, self.uv, self.slot, self.w, self.shade, self.rough, self.f, self.sharp = [], [], [], [], [], [], [], []
    def add(self, p, uv, slot, w, shade=1.0, bump=1.0):
        self.p.append(np.asarray(p, float)); self.uv.append(uv); self.slot.append(SI[slot]); self.w.append(w)
        self.shade.append(shade); self.rough.append(bump)
        return len(self.p) - 1
    def tri(self, a, b, c, sharp=50):
        P = self.p
        if np.linalg.norm(np.cross(P[b] - P[a], P[c] - P[a])) < 1e-9: return
        self.f.append((a, b, c)); self.sharp.append(sharp)
    def join(self, o):
        n = len(self.p)
        for k in ("p", "uv", "slot", "w", "shade", "rough", "sharp"): getattr(self, k).extend(getattr(o, k))
        self.f.extend([(a + n, b + n, c + n) for a, b, c in o.f])
        return self
    def moved(self, fn):
        self.p = [np.asarray(fn(q), float) for q in self.p]; return self
    def mirrored(self):
        m = Mesh()
        m.p = [q * [-1, 1, 1] for q in self.p]; m.uv = list(self.uv); m.slot = list(self.slot)
        sw = lambda b: b[:-1] + ("L" if b[-1] == "R" else "R") if b[-2:] in ("_R", "_L", "FR", "FL", "BR", "BL") else b
        m.w = [{sw(b): v for b, v in w.items()} for w in self.w]
        m.shade = list(self.shade); m.rough = list(self.rough); m.f = [(a, c, b) for a, b, c in self.f]; m.sharp = list(self.sharp)
        return m

def loft(rings, slot, wfn, closed=True, cap0=False, cap1=False, sharp=50, shade=1.0, bump=1.0, flip=False, uvs=.35):
    """rings: list of (n,3) arrays. slot: name or fn(i, j) per face. wfn(p) -> {bone: weight}."""
    m = Mesh()
    R = [np.asarray(r, float) for r in rings]
    n = len(R[0]); cols = n + 1 if closed else n
    ids = {}
    vlen = 0.0; V = [0.0]
    for i in range(1, len(R)):
        vlen += float(np.mean(np.linalg.norm(R[i] - R[i - 1], axis=1))); V.append(vlen)
    U = np.zeros((len(R), cols))
    big = max(range(len(R)), key=lambda i: np.sum(np.linalg.norm(np.diff(R[i], axis=0), axis=1)))
    for j in range(1, cols): U[:, j] = U[:, j - 1] + np.linalg.norm(R[big][j % n] - R[big][j - 1])
    sfn = slot if callable(slot) else (lambda i, j: slot)
    shf = shade if callable(shade) else (lambda i, j: shade)
    def vid(i, j, s):
        k = (i, j, s)
        if k not in ids:
            p = R[i][j % n]
            ids[k] = m.add(p, (U[i, j] / uvs, V[i] / uvs), s, wfn(p), shf(i, j), bump)
        return ids[k]
    for i in range(len(R) - 1):
        for j in range(cols - 1):
            s = sfn(i, j)
            if s is None: continue
            a, b, c, d = vid(i, j, s), vid(i, j + 1, s), vid(i + 1, j + 1, s), vid(i + 1, j, s)
            m.tri(a, b, c, sharp); m.tri(a, c, d, sharp)
    # Face outward from the ring centres (or inward when flipped).
    mid = np.mean([r.mean(0) for r in R], 0); tot = 0.0
    axis = R[-1].mean(0) - R[0].mean(0); axis /= max(np.linalg.norm(axis), 1e-9)
    for a, b, c in m.f:
        q = (m.p[a] + m.p[b] + m.p[c]) / 3 - mid
        tot += np.cross(m.p[b] - m.p[a], m.p[c] - m.p[a]) @ (q - axis * (q @ axis))
    if (tot < 0) != flip: m.f = [(a, c, b) for a, b, c in m.f]
    for cap, i in ((cap0, 0), (cap1, len(R) - 1)):
        if not cap: continue
        s = cap if isinstance(cap, str) else sfn(min(i, len(R) - 2), 0)
        c0 = R[i].mean(0); c = m.add(c0, (0, 0), s, wfn(c0), shf(i, 0), 0)
        rim = [m.add(R[i][j], (.1 * j, 0), s, wfn(R[i][j]), shf(i, j), 0) for j in range(n)]
        for j in range(n):
            a, b = rim[j], rim[(j + 1) % n]
            nrm = np.cross(m.p[a] - m.p[c], m.p[b] - m.p[c])
            out = R[i].mean(0) - R[1 if i == 0 else len(R) - 2].mean(0)
            if nrm @ out < 0: a, b = b, a
            m.tri(c, a, b, sharp)
    return m

def oval(y, rx, zf, zb, n=16, cx=0., cz=0., pw=2.3, a0=0., a1=None, angs=None):
    """Horizontal ring. Angle 0 is the front (-Z) and grows toward +X."""
    if angs is None:
        angs = np.linspace(0, 2 * np.pi, n, endpoint=False) if a1 is None else np.linspace(a0, a1, n)
    s, c = np.sin(angs), np.cos(angs)
    e = 2 / pw
    x = cx + rx * np.sign(s) * np.abs(s) ** e
    z = cz - np.where(c > 0, zf, zb) * np.sign(c) * np.abs(c) ** e
    return np.stack([x, np.full_like(x, y) if np.ndim(y) == 0 else y, z], 1)

def tube(path, radii, n=8, ref=(0, 0, -1), pw=2.0):
    """Rings around a path. radii: r or (r_side, r_ref, [r_ref_back]). Column 0 points along ref."""
    P = np.asarray(path, float); out = []
    ref = np.asarray(ref, float)
    a = np.linspace(0, 2 * np.pi, n, endpoint=False); e = 2 / pw
    for i, p in enumerate(P):
        t = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]; t /= np.linalg.norm(t)
        f = ref - t * ref.dot(t); f /= np.linalg.norm(f); s = np.cross(f, t)
        r = radii[i]; r = (r, r, r) if np.isscalar(r) else (r[0], r[1], r[-1])
        sa, ca = np.sin(a), np.cos(a)
        sa, ca = np.sign(sa) * np.abs(sa) ** e, np.sign(ca) * np.abs(ca) ** e
        out.append(p + np.outer(sa * r[0], s) + np.outer(np.where(ca > 0, r[1], r[2]) * ca, f))
    return out

def box(c, size, slot, w, rot=None, shade=1.0, bump=0.3):
    m = Mesh(); h = np.array(size) / 2; rot = np.eye(3) if rot is None else rot
    for ax in range(3):
        for sg in (-1, 1):
            u, v = [(1, 2), (2, 0), (0, 1)][ax]; q = []
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = np.zeros(3); p[ax] = sg; p[u] = a; p[v] = b
                pp = np.asarray(c) + rot @ (p * h)
                q.append(m.add(pp, (a * h[u] / .35, b * h[v] / .35), slot, w(pp) if callable(w) else w, shade, bump))
            if sg < 0: q = q[::-1]
            m.tri(q[0], q[2], q[1]); m.tri(q[0], q[3], q[2])
    return m

def blob(c, r, slot, w, nu=8, nv=5, shade=1.0, bump=.3, rot=None):
    r = np.array([r] * 3 if np.isscalar(r) else r, float); rot = np.eye(3) if rot is None else rot
    rings = []
    for t in np.linspace(.02, np.pi - .02, nv):
        a = np.linspace(0, 2 * np.pi, nu, endpoint=False)
        q = np.stack([np.sin(t) * np.sin(a), np.full(nu, np.cos(t)), -np.sin(t) * np.cos(a)], 1) * r
        rings.append(np.asarray(c) + q @ rot.T)
    wf = w if callable(w) else (lambda p: w)
    return loft(rings, slot, wf, shade=shade, bump=bump, sharp=80)

def rotm(axis, deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a); x, y, z = np.asarray(axis, float) / np.linalg.norm(axis)
    return np.array([[c + x*x*(1-c), x*y*(1-c) - z*s, x*z*(1-c) + y*s], [y*x*(1-c) + z*s, c + y*y*(1-c), y*z*(1-c) - x*s], [z*x*(1-c) - y*s, z*y*(1-c) + x*s, c + z*z*(1-c)]])

# --- finishing ------------------------------------------------------------------
def finish(m):
    """Splits vertices at sharp edges, computes normals and tangents. Returns arrays."""
    P = np.array(m.p); F = np.array(m.f)
    fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    area = np.linalg.norm(fn, axis=1); fu = fn / area[:, None]
    key = {}; weld = np.array([key.setdefault(tuple(np.round(p, 5)), len(key)) for p in P])
    around = {}
    for i, f in enumerate(F):
        for k in range(3): around.setdefault(weld[f[k]], []).append((i, k))
    out = {}; verts = []; tris = []
    for i, f in enumerate(F):
        t = []; lim = np.cos(np.radians(m.sharp[i]))
        for k in range(3):
            nn = np.zeros(3)
            for g, _ in around[weld[f[k]]]:
                if fu[g] @ fu[i] >= lim: nn += fn[g]
            L = np.linalg.norm(nn); nn = nn / L if L > 1e-12 else fu[i]
            kk = (f[k],) + tuple(np.round(nn, 2))
            if kk not in out: out[kk] = len(verts); verts.append((f[k], nn))
            t.append(out[kk])
        tris.append(t)
    src = np.array([v[0] for v in verts]); N = np.array([v[1] for v in verts]); T = np.array(tris); pos = P[src]
    uv = np.array(m.uv)[src]
    tan = np.zeros((len(src), 3)); bit = np.zeros((len(src), 3))
    e1, e2 = pos[T[:, 1]] - pos[T[:, 0]], pos[T[:, 2]] - pos[T[:, 0]]
    d1, d2 = uv[T[:, 1]] - uv[T[:, 0]], uv[T[:, 2]] - uv[T[:, 0]]
    det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]; det = np.where(np.abs(det) < 1e-9, 1e9, det)
    ft = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) / det[:, None]; fb = (e2 * d1[:, :1] - e1 * d2[:, :1]) / det[:, None]
    for k in range(3): np.add.at(tan, T[:, k], ft); np.add.at(bit, T[:, k], fb)
    tan -= N * np.sum(tan * N, 1, keepdims=True)
    L = np.linalg.norm(tan, axis=1, keepdims=True); alt = np.cross(N, [0.3, .9, .2])
    tan = np.where(L > 1e-6, tan / np.maximum(L, 1e-9), alt / np.linalg.norm(alt, axis=1, keepdims=True))
    hand = np.where(np.sum(np.cross(N, tan) * bit, 1) < 0, -1., 1.)
    J = np.zeros((len(src), 4), np.uint16); W = np.zeros((len(src), 4), np.float32)
    for i, s in enumerate(src):
        w = sorted(((v, BI[b]) for b, v in m.w[s].items() if v > .004), reverse=True)[:4]
        tot = sum(v for v, _ in w)
        for k, (v, b) in enumerate(w): J[i, k] = b; W[i, k] = v / tot
    return dict(p=pos, n=N, t=np.concatenate([tan, hand[:, None]], 1), uv=uv, slot=np.array(m.slot)[src], shade=np.array(m.shade, float)[src],
                rough=np.array(m.rough, float)[src], j=J, w=W, f=T)

def bake_ao(a, occluders, rays=48, dist=.35, ground=True):
    """Occlusion against all given finished meshes (rest pose), into a['ao']."""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    V = []; F = []; o = 0
    for q in occluders: V += [Vector(p) for p in q["p"]]; F += [tuple(int(x) for x in f + o) for f in q["f"]]; o += len(q["p"])
    tree = BVHTree.FromPolygons(V, F)
    k = np.arange(rays) + .5; ph = np.arccos(1 - k / rays); th = np.pi * (1 + 5 ** .5) * k   # upper hemisphere
    H = np.stack([np.cos(th) * np.sin(ph), np.cos(ph), np.sin(th) * np.sin(ph)], 1)
    cache = {}; ao = np.zeros(len(a["p"]))
    for i, (p, n) in enumerate(zip(a["p"], a["n"])):
        key = tuple(np.round(p, 4)) + tuple(np.round(n, 1))
        if key not in cache:
            up = np.array([0, 1, 0]); s = n[1]
            x = np.cross(up, n); L = np.linalg.norm(x); x = x / L if L > 1e-4 else np.array([1., 0, 0])
            D = H[:, 1:2] * n + H[:, 0:1] * x + H[:, 2:3] * np.cross(x, n)
            hit = 0.; tot = 0.; org = p + n * .004
            for d in D:
                wgt = float(d @ n) + .15; tot += wgt
                r = tree.ray_cast(Vector(org), Vector(d), dist)
                if r[0] is not None: hit += wgt * (1 - (r[3] / dist) ** 1.5 * .6)
            cache[key] = 1 - hit / tot
        ao[i] = cache[key]
    a["ao"] = ao

def thin(a, ratio):
    """Far version: Blender's edge collapse on the welded surface, then every corner takes its data from the nearest original vertex of the same slot."""
    import bpy
    key = {}; weld = np.array([key.setdefault(tuple(np.round(p, 4)), len(key)) for p in a["p"]]); P = np.array(list(key))
    F = weld[a["f"]]; ok = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2]); F = F[ok]; S = a["slot"][a["f"][ok][:, 0]].astype(int)
    group = np.arange(len(P))                                            # drop loose bits too small to see from afar: buttons, laces
    for _ in range(60):
        m = group[F].min(1); before = group.copy()
        for k in range(3): np.minimum.at(group, F[:, k], m)
        if (group == before).all(): break
    big = np.zeros(len(P), bool)
    for g in np.unique(group[F[:, 0]]):
        q = np.where(group == g)[0]; big[q] = np.linalg.norm(np.ptp(P[q], axis=0)) > .045
    keep = big[F[:, 0]]; F, S = F[keep], S[keep]
    me = bpy.data.meshes.new("lo"); me.from_pydata([tuple(p) for p in P], [], [tuple(int(i) for i in f) for f in F])
    for s in range(len(SLOTS)): me.materials.append(bpy.data.materials.get(SLOTS[s]) or bpy.data.materials.new(SLOTS[s]))
    me.polygons.foreach_set("material_index", S[:len(me.polygons)]) if len(me.polygons) == len(S) else None
    ob = bpy.data.objects.new("lo", me); bpy.context.scene.collection.objects.link(ob)
    mod = ob.modifiers.new("d", "DECIMATE"); mod.ratio = ratio; mod.use_collapse_triangulate = True
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    V = np.array([v.co[:] for v in ev.vertices]); src = []; out = {}; f = []; pos = []
    by = {s: np.where(a["slot"] == s)[0] for s in np.unique(a["slot"])}
    for poly in ev.polygons:
        n = np.array(poly.normal); t = []; c = by[poly.material_index]
        for i in poly.vertices:
            d = np.sum((a["p"][c] - V[i]) ** 2, 1) + .0004 * (1 - a["n"][c] @ n); j = int(c[np.argmin(d)])
            if (i, j) not in out: out[(i, j)] = len(src); src.append(j); pos.append(V[i])
            t.append(out[(i, j)])
        f.append(t)
    bpy.data.objects.remove(ob); src = np.array(src)
    return {**{k: v[src] for k, v in a.items() if k not in ("f", "p")}, "p": np.array(pos), "f": np.array(f)}

def write_glb(path, parts):
    """parts: {name: finished arrays}. One skinned mesh node per part, all on one skeleton.
    COLOR_0 = (occlusion, shade, bump strength, 10 * palette slot), all in 8 bits."""
    buf = bytearray(); views = []; acc = []
    def put(arr, typ, comp, target=None, mm=False, joints=False):
        while len(buf) % 4: buf.append(0)
        views.append({"buffer": 0, "byteOffset": len(buf), "byteLength": arr.nbytes, **({"target": target} if target else {})})
        buf.extend(arr.tobytes()); a = {"bufferView": len(views) - 1, "componentType": comp, "count": len(arr), "type": typ}
        if mm: a["min"] = [float(x) for x in np.atleast_1d(arr.min(0))]; a["max"] = [float(x) for x in np.atleast_1d(arr.max(0))]
        if comp == 5121 and not joints: a["normalized"] = True
        acc.append(a); return len(acc) - 1
    f32 = lambda x: np.asarray(x, np.float32)
    nodes = []; meshes = []
    for name, par, pos in BONES:
        q = np.array(pos) - (np.array(BONES[par][2]) if par >= 0 else 0)
        nodes.append({"name": name, "translation": [round(float(x), 5) for x in q]})
    for i, b in enumerate(BONES):
        ch = [k for k, c in enumerate(BONES) if c[1] == i]
        if ch: nodes[i]["children"] = ch
    ib = np.tile(np.eye(4), (len(BONES), 1, 1))
    for i, b in enumerate(BONES): ib[i][3, :3] = -np.array(b[2])      # column-major rows
    ibm = put(f32(ib).reshape(-1, 16), "MAT4", 5126)
    tops = [0]
    for name, a in parts.items():
        col = np.concatenate([np.round(np.clip(np.stack([a["ao"], a["shade"], a["rough"]], 1), 0, 1) * 255), a["slot"][:, None] * 10], 1).astype(np.uint8)
        w8 = np.floor(a["w"] * 255).astype(int); w8[:, 0] += 255 - w8.sum(1)
        prim = {"attributes": {"POSITION": put(f32(a["p"]), "VEC3", 5126, 34962, True), "NORMAL": put(f32(a["n"]), "VEC3", 5126, 34962),
                "TANGENT": put(f32(a["t"]), "VEC4", 5126, 34962), "TEXCOORD_0": put(f32(a["uv"]), "VEC2", 5126, 34962),
                "COLOR_0": put(col, "VEC4", 5121, 34962),
                "JOINTS_0": put(a["j"].astype(np.uint8), "VEC4", 5121, 34962, joints=True), "WEIGHTS_0": put(w8.astype(np.uint8), "VEC4", 5121, 34962)},
                "indices": put(a["f"].astype(np.uint32).reshape(-1), "SCALAR", 5125, 34963)}
        meshes.append({"name": name, "primitives": [prim]}); nodes.append({"name": name, "mesh": len(meshes) - 1, "skin": 0}); tops.append(len(nodes) - 1)
    g = {"asset": {"version": "2.0", "generator": "under-dark-sail characters"}, "scene": 0, "scenes": [{"nodes": tops}], "nodes": nodes, "meshes": meshes,
         "skins": [{"joints": list(range(len(BONES))), "inverseBindMatrices": ibm, "skeleton": 0}], "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(buf)}]}
    while len(buf) % 4: buf.append(0)
    j = json.dumps(g, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    with open(path, "wb") as fh:
        fh.write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(buf))); fh.write(struct.pack("<II", len(j), 0x4E4F534A)); fh.write(j)
        fh.write(struct.pack("<II", len(buf), 0x004E4942)); fh.write(buf)
