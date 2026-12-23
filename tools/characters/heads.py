"""Heads, hair and hats. A head is a face grid with sculpted offsets; hair and beards are the same grid pushed outward."""
from meshkit import *
CHIN = np.array([0, 1.512, .002]); K = 1.06      # chin height in model space, stylised head scale
HY = [.0, .010, .026, .044, .054, .060, .070, .082, .095, .110, .121, .131, .143, .157, .176, .200, .220, .234]
HA = np.radians([0, 5, 11, 17, 24, 33, 44, 58, 76, 98, 122, 150, 180])
HA = np.concatenate([HA, 2 * np.pi - HA[-2:0:-1]])
g = lambda x, s: np.exp(-(x / s) ** 2)
class Head:
    def __init__(s, jaw=1.0, nose=1.0, nose_w=1.0, brow=1.0, lips=1.0, cheek=1.0, chin=1.0, long=1.0, fem=0.0, old=0.0, eye=1.0, hook=0.0, broken=0.0):
        s.__dict__.update({k: v for k, v in locals().items() if k != "s"})
        s.m = Mesh(); s.P = np.array([[s.at(y, a) for a in HA] for y in HY]); s.N = s.normals()
    def at(s, y, a):
        hw = np.interp(y, [0, .010, .026, .045, .07, .10, .13, .16, .19, .213, .228, .237], [.030, .043, .053, .059, .064, .069, .0735, .0755, .074, .063, .044, .020])
        hw *= 1 + (s.jaw - 1) * ss(.10, .02, y)
        zf = np.interp(y, [0, .010, .026, .045, .07, .10, .13, .157, .18, .205, .222, .237], [.070, .080, .084, .083, .085, .0855, .085, .089, .088, .074, .052, .02])
        zb = np.interp(y, [0, .010, .03, .06, .09, .12, .15, .18, .205, .225, .237], [-.015, .005, .035, .066, .086, .097, .101, .098, .083, .055, .02])
        sa, ca = np.sin(a), np.cos(a); e = 2 / 2.25
        x = hw * np.sign(sa) * abs(sa) ** e; f = ca > 0; z = (-zf if f else -zb) * np.sign(ca) * abs(ca) ** (e if f else 2 / 2.0) if f else zb * abs(ca)
        if ca > 0:
            ax = abs(x); d = 0.0
            r = np.interp(y, [.070, .080, .090, .097, .110, .125, .140, .152], [.0, .010, .031, .0345, .0255, .0165, .0085, 0]) * s.nose
            r += s.hook * .006 * g(y - .118, .012)
            d += r * g(x - s.broken * .004 * g(y - .115, .02), np.interp(y, [.075, .09, .105, .14], [.0165, .0150, .0105, .0085]) * s.nose_w)
            d -= .0135 * g(ax - .031, .0165) * g(y - .130, .0125)                                        # eye sockets
            d += (.0065 * s.brow) * g(ax - .026, .026) * g(y - .151, .008) + .002 * g(ax, .01) * g(y - .15, .01)
            d += .0050 * s.lips * g(x, .021) * (g(y - .0655, .0050) + 1.1 * g(y - .0510, .0060)) - .0045 * g(x, .026) * g(y - .0585, .0035)
            d += .0060 * s.cheek * g(ax - .046, .017) * g(y - .108, .016) - .003 * s.old * g(ax - .040, .012) * g(y - .080, .014)
            d += .0085 * s.chin * g(x, .023) * g(y - .020, .013) - .003 * g(x, .02) * g(y - .037, .005)
            z -= d
        y2 = y * s.long if y > .0 else y
        return CHIN + np.array([x, y2, z + .004]) * K
    def normals(s):
        P = s.P; N = np.zeros_like(P); n = len(HA)
        for i in range(len(HY)):
            for j in range(n):
                du = P[i, (j + 1) % n] - P[i, j - 1]; dv = P[min(i + 1, len(HY) - 1), j] - P[max(i - 1, 0), j]
                q = np.cross(dv, du); q *= np.sign(q @ (P[i, j] - CHIN - [0, .13, .01])) or 1; N[i, j] = q / max(np.linalg.norm(q), 1e-9)
        return N
    def surf(s, x, y):
        """Point on the face in front, given x and height above the chin (head units)."""
        lo, hi = 0., 1.4
        for _ in range(30):
            m = (lo + hi) / 2; q = s.at(y, m)
            if (q[0] - CHIN[0]) / K < x: lo = m
            else: hi = m
        return s.at(y, lo)
    def skin(s, stubble=0.0):
        m = Mesh(); n = len(HA); wf = lambda p: {"head": ss(1.505, 1.55, p[1] + .0 - p[2] * .25), "neck": 1 - ss(1.505, 1.55, p[1] - p[2] * .25)}
        idx = np.zeros((len(HY), n + 1), int)
        for i, y in enumerate(HY):
            for j in range(n + 1):
                a = HA[j % n]; p = s.P[i, j % n]; x = abs(p[0]) / K; fr = np.cos(a) > 0; sl = "skin"
                if fr and x < .019 and .050 < y < .066: sl = "lip"
                elif stubble and fr and (y < .046 or (y < .082 and x < .035)) and x < .06: sl = "stubble"
                sh = 1 - .42 * g(x, .017) * g(y - .0795, .006) * fr - .16 * g(x - .017, .006) * g(y - .098, .018) * fr - .16 * g(x - .031, .015) * g(y - .131, .012) * fr - .30 * g(x, .021) * g(y - .0585, .003) * fr
                idx[i, j] = m.add(p, (j * .12, y * 3), sl, wf(p), sh, .1)
        def quad(a, b, c, d): m.tri(a, b, c, 85); m.tri(a, c, d, 85)
        for i in range(len(HY) - 1):
            for j in range(n):
                if HA[j] > 1.9 and HA[j] < 4.3 and HY[i] < .02: pass
                quad(idx[i, j], idx[i + 1, j], idx[i + 1, j + 1], idx[i, j + 1])
        for i, flip in ((0, 0), (len(HY) - 1, 1)):
            c = m.add(s.P[i].mean(0) + [0, .002 if flip else 0, 0], (0, 0), "skin", {"head": 1.}, 1, .1)
            for j in range(n):
                a, b = idx[i, j], idx[i, j + 1]; m.tri(c, a, b, 85) if not flip else m.tri(c, b, a, 85)
        q = m.p[idx[6, 0]]; a, b, c = m.f[idx[6, 0] % 1]; out = 0
        for t in m.f[:200]: out += np.cross(m.p[t[1]] - m.p[t[0]], m.p[t[2]] - m.p[t[0]]) @ (m.p[t[0]] - CHIN - [0, .1, 0])
        if out < 0: m.f = [(a, c, b) for a, b, c in m.f]
        s.m.join(m)
        for sg in (1, -1):              # ears
            c = CHIN + np.array([sg * .0745, .118 * s.long, .012]) * K
            e = blob((0, 0, 0), (.009, .030, .018), "skin", {"head": 1.}, 7, 5, bump=.1); R = rotm((0, 1, 0), sg * 24) @ rotm((1, 0, 0), -12)
            e.moved(lambda p: c + R @ (p * [1, 1 - .25 * (p[1] < 0), 1] + [sg * .004, 0, .006])); s.m.join(e)
    def eyes(s, open_=1.0, lash=0.0):
        for sg in (1, -1):
            f = s.surf(.0305, .131 * s.long / s.long); c = np.array([sg * f[0], CHIN[1] + .131 * K * s.long, f[2] + .0075]); r = .0150 * s.eye
            a = np.linspace(0, 2 * np.pi, 8, endpoint=False); rings = []; w = lambda p: {"head": 1.}
            look = rotm((0, 1, 0), 3 * sg)
            for th in (0.02, .28, .54, 1.0, 1.45):
                rings.append(c + np.stack([np.sin(th) * np.sin(a) * r * 1.12, np.sin(th) * np.cos(a) * r, np.full(8, -np.cos(th) * r)], 1) @ look.T)
            s.m.join(loft(rings, lambda i, j: ["dark", "dark", "eye", "eye"][i], w, sharp=85, bump=0))
            for top in (1, 0):          # lids: shells turned about the eye's corner-to-corner axis
                R = []; rr = r * 1.13
                lim = (24 * open_ if top else -30) if top else -27
                for el in ((lim, lim + 22, lim + 48, lim + 80) if top else (lim, lim - 25, lim - 55)):
                    t = np.radians(np.linspace(-82, 82, 7)); e_ = np.radians(el)
                    bow = np.cos(t) * .10 if top else 0
                    q = np.stack([np.sin(t) * rr * 1.22, np.cos(t) * np.sin(e_) * rr + (0 if top else 0), -np.cos(t) * np.cos(e_) * rr], 1)
                    q[:, 1] += (np.sin(t) * (-.0012)) * 1
                    R.append(c + q * [sg, 1, 1])
                L = loft(R, "skin", w, closed=False, sharp=85, bump=0, shade=(lambda i, j: .62 - .35 * lash if i == 0 else .92) if top else .92)
                tot = sum(np.cross(L.p[b] - L.p[a_], L.p[d] - L.p[a_]) @ (L.p[a_] - c) for a_, b, d in L.f)
                if tot < 0: L.f = [(a_, d, b) for a_, b, d in L.f]
                s.m.join(L)
    def brows(s, thick=1.0, slant=0.0, slot="hair"):
        for sg in (1, -1):
            pts = []; 
            for x, y in ((.011, .1445 - .003 * slant), (.022, .1505), (.036, .1525), (.049, .1455 + .002 * slant)):
                p = s.surf(x, y); pts.append(np.array([sg * p[0], p[1], p[2] - .0015]))
            t = thick * .0052
            s.m.join(loft(tube(pts, [(t * .8, .003), (t, .0035), (t * .9, .003), (t * .35, .0015)], n=5, ref=(0, .2, -1)), slot, lambda p: {"head": 1.}, cap0=True, cap1=True, sharp=60, bump=.5))
    def shell(s, mask, thick, slot="hair", w=None, shade=1.0, bump=1.0, m=None):
        """Grid pushed outward where mask(y, |angle| in degrees) > 0; dives under the skin at the edge."""
        w = w or (lambda p: {"head": 1.}); m = Mesh(); n = len(HA); deg = np.degrees(np.minimum(HA, 2 * np.pi - HA))
        M = np.array([[mask(y, d) for d in deg] for y in HY]); T = thick if callable(thick) else (lambda y, d: thick)
        ids = {}
        def v(i, j):
            if (i, j) not in ids:
                jj = j % n; o = -.005 + (T(HY[i], deg[jj]) + .005) * min(1, max(0, M[i, jj]))
                ids[(i, j)] = m.add(s.P[i, jj] + s.N[i, jj] * o * K, (HA[jj] * .28 if j < n else 1.76, HY[i] * 3), slot, w(s.P[i, jj]), shade, bump)
            return ids[(i, j)]
        for i in range(len(HY) - 1):
            for j in range(n):
                if max(M[i, j], M[i + 1, j], M[i, (j + 1) % n], M[i + 1, (j + 1) % n]) <= 0: continue
                a, b, c, d = v(i, j), v(i + 1, j), v(i + 1, j + 1), v(i, j + 1); m.tri(a, b, c, 80); m.tri(a, c, d, 80)
        i = len(HY) - 1
        if max(M[i]) > 0:
            c = m.add(s.P[i].mean(0) + [0, T(.24, 0) * K * 1.25, 0], (0, 0), slot, {"head": 1.}, shade, bump)
            for j in range(n): m.tri(c, v(i, j + 1), v(i, j), 80)
        tot = sum(np.cross(m.p[b] - m.p[a], m.p[c] - m.p[a]) @ (m.p[a] - CHIN - [0, .12, .01]) for a, b, c in m.f)
        if tot < 0: m.f = [(a, c, b) for a, b, c in m.f]
        s.m.join(m); return m

def hairline(front=.190, side=.105, back=.03, temple=48, recede=0.0):
    """Mask for scalp hair: above `front` on the forehead, down to `side` before the ear, to `back` at the nape."""
    def f(y, d):
        lim = np.interp(d, [0, 17, 28, temple, temple + 14, 84, 100, 125, 180], [front - .004, front + .008 + recede * .012, front + .012 + recede * .014, front - .004, .150, side, .10, back + .02, back])
        return (y - lim) / .016 + .5
    return f
def cap_hair(h, thick=.010, **k): h.shell(hairline(**k), thick)
W_H = lambda p: {"head": 1.}
def w_long(p):      # long hair: head, then the free hair bone, resting on the shoulders
    t = ss(1.60, 1.48, p[1]); c = ss(1.44, 1.36, p[1]) * .55; return {"head": 1 - t, "hair": t * (1 - c), "chest": t * c}
def curtain(h, y1=1.36, slot="hair", a0=68, spread=.03, wave=.010, thick=1.0, n=13):
    """Loose long hair hanging behind and beside the face."""
    A = np.radians(np.linspace(a0, 360 - a0, n)); R = []; ys = np.linspace(1.70, y1, 7)
    for i, y in enumerate(ys):
        t = i / 6; rx = np.interp(t, [0, .3, .6, 1], [.086, .097, .100, .100 + spread]); zb = np.interp(t, [0, .3, .6, 1], [.112, .118, .118, .128 + spread * .5]); q = oval(y, rx * thick, .06, zb * thick, angs=A, cz=.006, pw=2.1)
        q += (q - [0, y, 0]) * [1, 0, 1] * (np.sin(np.arange(n) * 2.1 + i * .9) * wave * t * 9)[:, None]
        if i == 6: q[:, 1] += .022 * np.sin(np.arange(n) * 1.9)
        R.append(q)
    h.m.join(loft(R, slot, w_long, closed=False, sharp=80))
def queue(h, L=.24, r=.020, ribbon="dark", y=1.575, slot="hair"):
    z = .118; pts = [(0, y + .03, z - .02), (0, y, z + .012), (0, y - L * .35, z + .022), (0, y - L * .75, z + .020), (0, y - L, z + .012)]
    w = lambda p: {"head": ss(y - .04, y + .02, p[1]), "hair": 1 - ss(y - .04, y + .02, p[1])}
    h.m.join(loft(tube(pts, [r * .7, r, r * 1.15, r * .9, r * .2], n=7, ref=(0, 0, 1)), slot, w, cap1=True, sharp=70))
    if ribbon:
        h.m.join(loft(tube([(0, y + .010, z + .006), (0, y - .012, z + .014)], [r * 1.22, r * 1.25], n=7, ref=(0, 0, 1)), ribbon, w, cap0=True, cap1=True, bump=.1))
        for sg in (1, -1): h.m.join(loft(tube([(0, y, z + .03), (sg * .035, y + .012, z + .034), (sg * .05, y - .006, z + .03)], [(.006, .004), (.016, .005), (.004, .003)], n=5, ref=(0, 1, 0)), ribbon, w, cap1=True, bump=.1))
def beard(h, thick=.014, length=0.0, mous=True, slot="hair", width=60, jaw_only=False):
    def f(y, d):
        x = np.interp(d, [0, 90], [0, .075]); top = np.interp(d, [0, 14, 24, 36, 50, 64, 84], [.046, .047, .062, .066, .078, .095, .118])
        if d > width + 25: return 0
        if .046 < y < .072 and d < 15: return 0
        return min((top - y) / .010 + .3, (width + 25 - d) / 10)
    T = lambda y, d: thick * (1 + 1.2 * length * ss(.05, 0, y) * g(d, 45)) 
    m = h.shell(f, T, slot, shade=.95)
    if length:
        for p in m.p:
            t = ss(1.565, 1.515, p[1]) * g(p[0], .06); p[1] -= t * length * .10; p[2] -= t * length * .012
    if mous: moustache(h, slot=slot)
def moustache(h, L=.034, t=.0085, droop=.010, slot="hair"):
    for sg in (1, -1):
        pts = []
        for x, y in ((.001, .0745), (.014, .0745), (.026, .068), (L, .068 - droop)):
            p = h.surf(x, y); pts.append(np.array([sg * p[0], p[1], p[2] - .003]))
        h.m.join(loft(tube(pts, [(t, .006), (t, .007), (t * .8, .006), (t * .2, .002)], n=6, ref=(0, 0, -1)), slot, W_H, cap0=True, cap1=True, sharp=80))
def wig(h, L=.22, slot="linen", curls=2):
    h.shell(hairline(front=.186, side=.10, back=.02), lambda y, d: .015 + .008 * g(y - .2, .03) * g(d, 60), slot)
    for sg in (1, -1):
        for k in range(curls):
            c = CHIN + np.array([sg * .090, .112 - .034 * k, .018]) * K
            h.m.join(loft(tube([c + [0, 0, -.030], c + [0, 0, -.026], c + [0, 0, .030], c + [0, 0, .034]], [.007, .0165, .0165, .007], n=7, ref=(0, 1, 0)), slot, W_H, cap0="hair", cap1=True, bump=.4))
    queue(h, L=L, slot=slot)
def bandana(h, slot="accent", tails=True, low=.0):
    f = lambda y, d: (y - np.interp(d, [0, 60, 100, 180], [.172, .160, .120, .095]) + low) / .008 + .5
    h.shell(f, lambda y, d: .012 + .003 * g(y - .175, .012), slot, bump=.9)
    c = CHIN + np.array([0, .108, .112]) * K; h.m.join(blob(c, (.020, .016, .014), slot, W_H, 6, 4))
    if tails:
        for sx, L in ((-.024, .15), (.022, .115)):
            h.m.join(loft(tube([c, c + [sx * .7, -.03, .018], c + [sx, -L * .6, .024], c + [sx * 1.7, -L, .020]], [(.008, .006), (.018, .004), (.024, .004), (.028, .003)], n=5, ref=(0, 0, 1)), slot, lambda p: {"head": 1 - ss(1.62, 1.55, p[1]), "hair": ss(1.62, 1.55, p[1])}, cap1=True, sharp=50))
def earring(h):
    c = CHIN + np.array([-.080, .092, .016]) * K; a = np.linspace(0, 2 * np.pi, 9)
    h.m.join(loft(tube([c + [0, np.cos(k) * .011 - .009, np.sin(k) * .011] for k in a], [.0022] * 9, n=4, ref=(1, 0, 0)), "brass", W_H, bump=0))

# --- hats (own meshes, so a disguise can swap them) --------------------------------------
HC = CHIN + np.array([0, .178, .006]) * K
def tricorn(size=1.0, up=1.0, trim=None, feather=False, tilt=-5, cockade=None, crown=.085, slot="hat"):
    m = Mesh(); n = 24; a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    def ring(rx, rz, y): return np.stack([rx * np.sin(a), np.full(n, y) if np.isscalar(y) else y, -rz * np.cos(a)], 1)
    B0, C0 = .0965, .1165
    m.join(loft([ring(B0 * .98, C0 * .98, -.012), ring(B0, C0, .006), ring(B0 * .97, C0 * .97, crown * .55), ring(B0 * .86, C0 * .87, crown * .9), ring(B0 * .55, C0 * .55, crown * 1.06)], slot, W_H, cap1=True, sharp=60, bump=.35))
    c3 = np.cos(3 * a); fold = ((1 - c3) / 2) ** .85; bk = .5 - .5 * np.cos(a)       # 0 at the front corner, 1 at the back
    def brim(t, s=1.0, dy=0.0):
        ext = (np.interp(t, [0, .45, 1], [0, .080, .150]) * (1 - fold) + np.interp(t, [0, .35, 1], [0, .036, .030]) * fold) * size * s
        y = np.interp(t, [0, .45, 1], [0, -.004, .016]) * (1 - fold) * up + np.interp(t, [0, .35, 1], [0, .022, .105]) * fold * up * size
        return np.stack([(B0 + ext) * np.sin(a), y + dy, -(C0 + ext) * np.cos(a)], 1)
    m.join(loft([brim(0), brim(.35), brim(.68), brim(1.0)], slot, W_H, sharp=70, bump=.35))
    if trim: m.join(loft([brim(.90) , brim(.90) + 0, brim(1.02), brim(1.02, dy=.006)], trim, W_H, sharp=70, bump=.1).moved(lambda p: p + np.array([p[0], 0, p[2]]) * .022))
    if trim: m.join(loft([brim(.89), brim(1.02)], trim, W_H, sharp=70, bump=.1).moved(lambda p: p - np.array([p[0], 0, p[2]]) * .022))
    if cockade:
        for k, (r, s) in enumerate(((.026, "dark" if cockade != "dark" else "accent"), (.013, cockade))):
            m.join(blob((-(B0 + .030) * np.sin(np.pi / 3) * .99, .062, -(C0 + .032) * np.cos(np.pi / 3)), (.008 + k * .004, r, r), s, W_H, 8, 4, bump=0, rot=rotm((0, 1, 0), -30)))
    if feather:
        for dz, dy, L in ((0, 0, 1.0), (.014, -.018, .82)):
            pts = [np.array([-(B0 + .010), .045 + dy, -.050 + dz]), np.array([-(B0 + .030), .100 + dy, .02 + dz]), np.array([-(B0 + .020), .125 + dy, .115 * L]), np.array([-(B0 + .0), .095 + dy, .205 * L]), np.array([-(B0 - .015), .045 + dy, .265 * L])]
            m.join(loft(tube(pts, [(.008, .004), (.024, .006), (.032, .007), (.028, .006), (.006, .002)], n=6, ref=(1, 0, 0)), "accent", W_H, cap0=True, cap1=True, sharp=60, bump=1.0))
    R = rotm((1, 0, 0), tilt)
    return m.moved(lambda p: HC + R @ (p * K * .97))
def round_hat(slot="hat", brim=.055):       # sailor's tarred hat
    m = Mesh(); L = lambda r, y: oval(y, .0965 + r, .1165 + r, .1165 + r, n=16, pw=2)
    m.join(loft([L(0, -.012), L(0, .01), L(-.006, .065), L(-.016, .084), L(-.05, .090)], slot, W_H, cap1=True, sharp=50, bump=.3)); m.join(loft([L(0, 0), L(brim * .6, -.004), L(brim, .008)], slot, W_H, sharp=70, bump=.3))
    m.join(loft([L(.002, .004), L(.004, .006), L(.002, .028), L(0, .029)], "accent", W_H, sharp=50, bump=.2))
    R = rotm((1, 0, 0), -7); return m.moved(lambda p: HC + R @ (p * K * .97))
def knit_cap(slot="accent"):
    m = Mesh(); L = lambda r, y, z=0: oval(y, .095 + r, .115 + r, .115 + r, n=14, pw=2, cz=z)
    m.join(loft([L(.0, -.026), L(.010, -.024), L(.012, -.004), L(.004, .0)], slot, W_H, sharp=60)); m.join(loft([L(.002, -.004), L(.002, .03, .004), L(-.022, .065, .014), L(-.06, .088, .030)], slot, W_H, cap1=True, sharp=80))
    R = rotm((1, 0, 0), -10); return m.moved(lambda p: HC + R @ (p * K * .97))
def flat_cap(slot="hat"):
    m = knit_cap(slot); return m
def mob_cap(slot="linen"):       # the cook's cloth cap
    m = Mesh(); L = lambda r, y, z=0: oval(y, .095 + r, .115 + r, .115 + r, n=14, pw=2, cz=z)
    m.join(loft([L(.0, -.02), L(.007, -.018), L(.007, .012), L(.018, .02), L(.022, .05), L(.0, .085), L(-.05, .098)], slot, W_H, cap1=True, sharp=50)); R = rotm((1, 0, 0), -8); return m.moved(lambda p: HC + R @ (p * K * .97))
