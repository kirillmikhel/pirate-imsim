"""Bodies and clothes. A body is described by numbers; every garment is drawn from the same torso profile, so they fit."""
from meshkit import *

Y =  [.84, .90, .96, 1.02, 1.08, 1.16, 1.24, 1.32, 1.38, 1.42, 1.45, 1.475, 1.50]
RX = [.125, .160, .168, .158, .146, .155, .168, .176, .174, .163, .126, .076, .058]
ZF = [.070, .098, .104, .101, .098, .108, .118, .116, .101, .083, .068, .058, .052]
ZB = [.085, .118, .120, .103, .091, .096, .108, .114, .110, .098, .082, .066, .058]

class Body:
    def __init__(s, wide=1.0, girth=1.0, belly=0.0, fem=0.0, arm=1.0, leg=1.0, dx=0.0):
        s.wide, s.girth, s.belly, s.fem, s.arm, s.leg, s.dx = wide, girth, belly, fem, arm, leg, dx
        s.m = Mesh()
    def tor(s, y, o=0.0):
        """Half width, front depth, back depth of the torso at height y, grown by o."""
        g = lambda t: float(np.interp(y, Y, t))
        neck = ss(1.40, 1.47, y)
        k = s.wide * (1 - neck) + neck; q = s.girth * (1 - neck) + neck
        b = np.exp(-((y - 1.08) / .11) ** 2) * s.belly
        rx = g(RX) * k + b * .5 - s.fem * (.016 * np.exp(-((y - 1.09) / .07) ** 2) - .008 * np.exp(-((y - .94) / .06) ** 2) + .010 * np.exp(-((y - 1.36) / .06) ** 2))
        zf = g(ZF) * q + b + s.fem * .024 * np.exp(-((y - 1.265) / .05) ** 2)
        return rx + o, zf + o, g(ZB) * q + b * .15 + o
    def ring(s, y, o=0.0, n=16, **k):
        r = s.tor(y, o); return oval(y, *r, n=n, cz=.01, **k)
    def add(s, *ms):
        for m in ms: s.m.join(m)
    def both(s, m): s.m.join(m.mirrored()); s.m.join(m)

# --- weights --------------------------------------------------------------------
def w_torso(p):
    y = p[1]; w = {}
    a = ss(.98, 1.12, y); b = ss(1.15, 1.30, y); c = ss(1.44, 1.50, y); d = ss(1.525, 1.575, y)
    w["hips"] = 1 - a; w["spine"] = a * (1 - b); w["chest"] = a * b * (1 - c); w["neck"] = c * (1 - d); w["head"] = c * d
    ar = ss(.135, .215, abs(p[0])) * ss(1.27, 1.37, y) * .55
    if ar > 0:
        w = {k: v * (1 - ar) for k, v in w.items()}; w["arm_R" if p[0] > 0 else "arm_L"] = ar
    lg = ss(.97, .86, y) * .5
    if lg > 0:
        t = ss(-.06, .06, p[0]); w = {k: v * (1 - lg) for k, v in w.items()}; w["leg_R"] = lg * t; w["leg_L"] = lg * (1 - t)
    return w
def w_skirt(p):
    """Hangs from the hips, then follows the four coat bones."""
    t = ss(1.02, .84, p[1]); r = ss(-.05, .05, p[0]); f = ss(.06, -.08, p[2])
    w = {"hips": 1 - t, "skirt_FR": t * r * f, "skirt_FL": t * (1 - r) * f, "skirt_BR": t * r * (1 - f), "skirt_BL": t * (1 - r) * (1 - f)}
    if p[1] > 1.02: return w_torso(p)
    return w
def w_leg(p):
    y = p[1]; h = ss(.84, .98, y); k = ss(.555, .455, y); a = ss(.125, .07, y)
    return {"hips": h, "leg_R": (1 - h) * (1 - k), "shin_R": k * (1 - a), "foot_R": k * a}
S0, E0, H0 = BP["arm_R"], BP["fore_R"], BP["hand_R"]
AD = (E0 - S0) / np.linalg.norm(E0 - S0); LU = np.linalg.norm(E0 - S0); FD = (H0 - E0) / np.linalg.norm(H0 - E0); LF = np.linalg.norm(H0 - E0)
def w_arm(p):
    a = (p - S0) @ AD; e = (p - E0) @ FD; h = (p - H0) @ FD
    c = ss(.05, -.07, a); el = ss(-.05, .05, e); ha = ss(-.015, .025, h)
    return {"chest": c, "arm_R": (1 - c) * (1 - el), "fore_R": el * (1 - ha), "hand_R": ha * el}
def only(b): return lambda p: {b: 1.0}
def arm_at(s):
    """Point at distance s along the arm from the shoulder."""
    return S0 + AD * s if s <= LU else E0 + FD * (s - LU)

# --- arms, hands -----------------------------------------------------------------
def hand(k=1.0, slot="skin"):
    """Right hand in rest pose. Frame: d along the fingers, f toward the thumb side (forward), q out of the palm (toward the body)."""
    d = FD; f = np.array([0, 0, -1.]); f -= d * f.dot(d); f /= np.linalg.norm(f); q = np.cross(f, d); q = q if q[0] < 0 else -q
    o = H0; m = Mesh()
    P = lambda a, b, c: o + (d * a + f * b + q * c) * k
    def ell(a, bw, cw, b0=0, c0=0, n=8):
        t = np.linspace(0, 2 * np.pi, n, endpoint=False)
        return np.array([P(a, b0 + bw * np.sign(np.cos(x)) * abs(np.cos(x)) ** .8, c0 + cw * np.sin(x)) for x in t])
    wh = lambda p: {"fore_R": ss(.01, -.03, (p - H0) @ FD), "hand_R": 1 - ss(.01, -.03, (p - H0) @ FD)}
    m.join(loft([ell(-.03, .026, .022), ell(.005, .028, .020), ell(.035, .041, .020, .002), ell(.07, .045, .0185, 0, .002), ell(.093, .041, .015, -.002, .003)], slot, wh, cap1=True, bump=.15, sharp=70))
    kn = .078
    def wf(p):
        t = ss(kn - .015, kn + .018, ((p - o) @ d) / k); return {"hand_R": 1 - t, "fing_R": t}
    for i, (b, L, r) in enumerate([(.031, .080, .0112), (.0105, .088, .0118), (-.0105, .083, .0112), (-.031, .066, .0100)]):
        pts = [P(.074, b, .002), P(.094 + L * .28, b * 1.03, .004), P(.094 + L * .66, b * 1.0, .014), P(.094 + L * .86, b * .98, .026)]
        m.join(loft(tube(pts, [r * k, r * k, r * .93 * k, r * .6 * k], n=5, ref=f), slot, wf, cap1=True, bump=.1, sharp=75))
    pts = [P(.012, .024, .008), P(.040, .046, .018), P(.068, .056, .027), P(.090, .057, .033)]
    m.join(loft(tube(pts, [.0155 * k, .0145 * k, .0125 * k, .007 * k], n=6, ref=d), slot, only("hand_R"), cap1=True, bump=.1, sharp=75))
    return m

def sleeve(B, slot, o=0.0, end=.50, cuff=None, blouse=0.0, start_o=.006, n=10):
    """Arm covering from the shoulder to distance `end`. cuff: (slot, from, to, flare) turned-back cuff."""
    A = B.arm; m = Mesh()
    S = [-.075, -.02, .05, .13, .21, .265, .305, .37, .44, .50, .535]
    r = [.046, .053, .056, .055, .050, .047, .0475, .046, .040, .034, .030]
    S1 = [s for s in S if s < end - .01] + [end]
    drop = {-.075: (.010, -.088, 0), -.02: (-.004, -.036, 0), .05: (-.004, -.010, 0)}      # shoulders slope down when the arm hangs
    rings_p = [arm_at(s) + np.array(drop.get(s, (0, 0, 0))) for s in S1]; rad = []
    for s in S1:
        q = float(np.interp(s, S, r)) * A + (o + blouse * .3) * (.35 + .65 * ss(-.05, .10, s)) + blouse * np.exp(-((s - .40) / .10) ** 2) + blouse * .5 * np.exp(-((s - .1) / .12) ** 2)
        rad.append((q * .95, q * 1.02, q * 1.04))
    m.join(loft(tube(rings_p, rad, n=n), slot, w_arm, cap1="dark" if cuff or o > .004 else slot, sharp=60))
    if cuff:
        cs, a, b, fl = cuff
        q0 = float(np.interp(a, S, r)) * A + o; q1 = float(np.interp(b, S, r)) * A + o
        pts = [arm_at(a), arm_at(a), arm_at((a + b) / 2), arm_at(b), arm_at(b)]
        pts[0] = pts[0] + FD * .001; pts[4] = pts[4] - FD * .004
        rr = [q0 + .001, q0 + fl * 1.15, q0 + fl * .95, q1 + fl * .8, q1 - .006]
        m.join(loft(tube(pts, rr, n=n), cs, w_arm, sharp=40, shade=1.0))
    return m
def ruffle(B, slot="linen"):
    a = np.arange(10); pts = [arm_at(.495), arm_at(.53), arm_at(.555)]
    R = tube(pts, [.032 * B.arm, .046, .056], n=10)
    for j in range(10):
        if j % 2: R[2][j] = R[2][j] * .75 + pts[2] * .25
    return loft(R, slot, only("hand_R"), sharp=30)
def bare_arm(B, start=.2, end=.52):
    S = [start, .265, .30, .36, .42, .48, .53]; r = [.046, .042, .043, .045, .039, .032, .028]
    S1 = [s for s in S if start <= s < end] + [end]
    return loft(tube([arm_at(s) for s in S1], [(np.interp(s, S, r) * B.arm * .92, np.interp(s, S, r) * B.arm * 1.03) for s in S1], n=9), "skin", w_arm, bump=.12, sharp=80)

# --- legs --------------------------------------------------------------------------
def leg_tube(B, ys, rad, slot, n=10, o=0.0, cap1=False, folds=0.0, **k):
    pts = []
    for y in ys:
        x = np.interp(y, [.085, .5, .92], [.108, .102, .096]); z = np.interp(y, [.085, .30, .5, .7, .92], [.022, .016, .002, .0, .01]); pts.append((x * (1 + (B.wide - 1) * .6), y, z))
    R = tube(pts, [(r[0] * B.leg + o, r[1] * B.leg + o, r[2] * B.leg + o) if not np.isscalar(r) else r * B.leg + o for r in rad], n=n)
    if folds:
        for i in range(len(R)):
            for j in range(n):
                R[i][j] += (R[i][j] - np.array(pts[i])) * folds * (i / (len(R) - 1)) * (1 if j % 2 else -1)
    return loft(R, slot, w_leg, cap1=cap1, **k)
def pelvis(B, slot, o=0.0, top=1.05):
    ys = [.845, .875, .92, .97, 1.01, top]
    R = [B.ring(y, o) for y in ys]; R[0] = R[0] * [.8, 1, .55] + [0, 0, .005]
    return loft(R, slot, w_torso, cap0=True, sharp=70)
def breeches(B, slot="breeches", o=.004, band=True):
    B.add(pelvis(B, slot, o))
    B.both(leg_tube(B, [.905, .84, .74, .62, .55, .50, .455], [(.080, .088, .098), (.080, .088, .094), (.074, .080, .084), (.064, .068, .066), (.060, .066, .060), (.057, .064, .056), (.050, .055, .054)], slot, o=o, sharp=60))
    if band: B.both(leg_tube(B, [.475, .47, .445, .44], [.050, .0615, .0605, .050], slot, sharp=35, shade=.8, bump=.2))
def slops(B, slot="breeches", y1=.40, r=.105, ragged=0.0):
    B.add(pelvis(B, slot, .008))
    m = leg_tube(B, [.92, .84, .70, .55, y1], [(.080, .092, .105), (.086, .098, .110), (.092, .104, .108), (.098, .110, .108), (r, r * 1.08, r * 1.05)], slot, n=12, folds=.05, sharp=60)
    if ragged:
        for i, p in enumerate(m.p):
            if p[1] < y1 + .01: p[1] += ragged * (.5 + .5 * np.sin(37 * p[0] + 91 * p[2]))
    B.both(m)
def stockings(B, slot="stocking", y0=.47):
    B.both(leg_tube(B, [y0, .40, .33, .25, .16, .09], [(.047, .054, .050), (.046, .050, .058), (.045, .046, .058), (.040, .041, .047), (.032, .034, .035), (.032, .036, .038)], slot, n=9, sharp=80, bump=.15 if slot == "skin" else .4))
def foot(B, slot, o=0.0, sole=True, tall=.10, buckle=None, bare=False):
    zc = [.082, .072, .045, .010, -.035, -.080, -.125, -.155, -.170]; wd = [.018, .032, .037, .037, .040, .047, .046, .034, .012]
    hi = [.050, .072, tall, tall, .088, .066, .050, .040, .028]
    R = []
    for z, w_, h in zip(zc, wd, hi):
        a = np.linspace(0, 2 * np.pi, 10, endpoint=False); y0 = .012 if sole else .002
        x = (w_ + o) * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .8; c = np.cos(a)
        y = np.where(c > 0, y0 + (h + o - y0) * (.25 + .75 * c ** 1.0), y0 + (h - y0) * .25 * (1 + c))
        inner = .008 * ss(-.02, -.16, z)
        R.append(np.stack([.110 + x - inner, y, np.full(10, z * 1.04)], 1))
    wf = lambda p: {"foot_R": 1.0} if p[1] < .085 else {"foot_R": .7, "shin_R": .3}
    m = loft(R, slot, wf, cap0=True, cap1=True, sharp=75, bump=.2)
    if sole:
        a = np.linspace(0, 2 * np.pi, 12, endpoint=False); q = []
        for k in a:
            z = -.045 - .132 * np.cos(k); w_ = np.interp(z, [-.177, -.15, -.10, -.04, .02, .06, .087], [.012, .036, .050, .043, .038, .036, .02])
            q.append([.110 + w_ * np.sign(np.sin(k)) - .006 * ss(-.02, -.16, z), 0, z])
        q = np.array(q); m.join(loft([q + [0, .018, 0], q], "dark", wf, cap1=True, sharp=40, bump=0))
        m.join(box((.110, .014, .055), (.062, .028, .058), "dark", {"foot_R": 1.0}))
    if buckle: m.join(box((.106, .092, -.045), (.040, .008, .034), buckle, {"foot_R": 1.0}, rot=rotm((1, 0, 0), -24)))
    B.both(m)
def boots(B, top=.44, slot="boots", bucket=True):
    B.both(leg_tube(B, [top, .36, .28, .18, .10, .06], [(.062, .066, .068), (.058, .060, .066), (.053, .055, .061), (.045, .049, .050), (.043, .050, .050), (.040, .046, .046)], slot, sharp=75, bump=.35))
    if bucket: B.both(leg_tube(B, [top - .085, top - .09, top - .02, top + .035, top + .03, top - .04], [(.058, .060, .064), (.066, .070, .074), (.076, .080, .084), (.086, .092, .092), (.080, .086, .086), (.058, .062, .062)], "leather", sharp=45, bump=.3))
    foot(B, slot, tall=.115)

# --- upper garments -------------------------------------------------------------------
def shirt(B, slot="linen", o=.006, y0=1.0, open_neck=False, puff=.012, under=.0):
    ys = [y0, 1.05, 1.12, 1.20, 1.28, 1.35, 1.40, 1.435, 1.462]
    def ofs(y): return o + puff * np.exp(-((y - 1.06) / .05) ** 2) - under * ss(1.36, 1.43, y)
    B.add(loft([B.ring(y, ofs(y)) for y in ys], slot, w_torso, sharp=80))
    if open_neck:   # a V of skin on the breastbone
        angs = np.radians([-20, -10, 0, 10, 20]); R = []
        for y, k in ((1.27, .05), (1.32, .45), (1.38, .8), (1.45, 1.0)): R.append(B.ring(y, ofs(y) + .003, angs=angs * k))
        B.add(loft(R, "skin", w_torso, closed=False, bump=.1, sharp=80))
def neck(B, collar=None):
    ys = [1.43, 1.465, 1.50, 1.53, 1.56, 1.585]; r = [(.075, .070, .078), (.062, .058, .066), (.054, .052, .058), (.052, .050, .058), (.053, .046, .062), (.050, .035, .065)]
    k = 1 + (B.wide - 1) * .7
    B.add(loft([oval(y, a * k, f * k, b * k, n=12, cz=c, pw=2) for y, (a, f, b), c in zip(ys, r, [.012, .014, .016, .014, .012, .012])], "skin", w_torso, bump=.12, sharp=90))
def cravat(B, slot="linen", tail=True):
    B.add(loft([oval(y, r, r * .95, r * 1.05, n=12, cz=.012, pw=2) for y, r in ((1.452, .066), (1.462, .076), (1.490, .072), (1.516, .067), (1.520, .058))], slot, w_torso, sharp=50))
    if tail: 
        B.add(loft(tube([(0, 1.487, -.062), (.004, 1.45, -.092), (0, 1.39, -.121 * B.girth - B.fem * .008), (0, 1.33, -.134 * B.girth - B.fem * .016)], [(.014, .010), (.026, .012), (.032, .010), (.040, .006)], n=6, ref=(0, 0, -1)), slot, w_torso, cap1=True, sharp=40))
def neckerchief(B, slot="accent"):
    B.add(loft([oval(y, r, r * f, r * 1.05, n=12, cz=.012, pw=2) for y, r, f in ((1.425, .105, .95), (1.445, .100, .98), (1.475, .080, 1.0), (1.498, .066, 1.0), (1.50, .056, 1))], slot, w_torso, sharp=50))
    B.add(loft(tube([(0, 1.462, -.080), (.01, 1.43, -.108), (.014, 1.37, -.122 * B.girth - B.fem * .01)], [(.018, .014), (.026, .012), (.012, .005)], n=6), slot, w_torso, cap1=True, sharp=50))
    B.add(blob((0, 1.462, -.085), (.018, .016, .014), slot, w_torso, 6, 4))
def vest(B, slot="vest", y0=.93, gap=0.0, o=.013, buttons="brass", collar=False):
    """Waistcoat with skirts. gap: half angle of the opening in degrees (0 = buttoned)."""
    ys = [y0, .98, 1.03, 1.09, 1.17, 1.25, 1.32, 1.375, 1.415, 1.44]
    R = []
    for y in ys:
        g = np.radians(max(gap, 1.5 + 16 * ss(1.02, y0, y)) + 11 * ss(1.24, 1.44, y))
        a = np.concatenate([[g, g + .22], np.linspace(g + .5, 2 * np.pi - g - .5, 13), [2 * np.pi - g - .22, 2 * np.pi - g]])
        R.append(B.ring(y, o + .012 * ss(1.0, y0, y), angs=a))
    B.add(loft(R, slot, lambda p: w_skirt(p) if p[1] < .99 else w_torso(p), closed=False, sharp=70))
    if buttons and gap < 6:
        for y in (1.02, 1.07, 1.12, 1.17, 1.22, 1.27): button(B, y, 3.5, o + .002, buttons, .0075)
def button(B, y, deg, o, slot, r=.010):
    p = B.ring(y, o, angs=[np.radians(deg)])[0]; q = B.ring(y, o + .01, angs=[np.radians(deg)])[0]; d = (q - p) / np.linalg.norm(q - p)
    f = np.cross(d, (0, 1, 0)); u = np.cross(f, d); a = np.linspace(0, 2 * np.pi, 5, endpoint=False)
    ring = np.array([p + (np.cos(k) * f + np.sin(k) * u) * r for k in a]); m = Mesh(); w = (w_skirt if y < .99 else w_torso)(p)
    ids = [m.add(k, (0, 0), slot, w, 1, 0) for k in ring]; c = m.add(p + d * r * .55, (0, 0), slot, w, 1, 0)
    for i in range(5):
        a_, b_ = ids[i], ids[(i + 1) % 5]
        if np.cross(m.p[a_] - m.p[c], m.p[b_] - m.p[c]) @ d < 0: a_, b_ = b_, a_
        m.tri(c, a_, b_, 80)
    B.add(m)
def coat(B, slot="coat", hem=.50, o=.024, flare=1.0, gap=(7, 17, 30), facing=None, facing_w=13, trim=None, buttons="brass", collar=None, cape=False, pleats=1.0, ragged=0.0):
    """Long coat or short jacket. gap: half opening in degrees at waist, chest top, hem."""
    ys = [y for y in (hem, .58, .68, .78, .87, .94) if y >= hem - 1e-6 and (y == hem or y > hem + .04)] + [1.00, 1.06, 1.14, 1.22, 1.30, 1.365, 1.41, 1.44]
    ys = sorted(set(ys)); R = []; long = hem < .85
    for y in ys:
        t = max(0., (1.0 - y) / .5)
        g = np.radians(gap[0] + (gap[1] - gap[0]) * ss(1.06, 1.38, y) + (gap[2] - gap[0]) * ss(1.02, hem, y) * (1 if long else .5))
        fw = np.radians(facing_w * (1 if y > 1.0 else 1 - .3 * t))
        a = np.concatenate([[g, g + fw], np.linspace(g + fw + .22, np.pi - .10, 8), [np.pi], np.linspace(np.pi + .10, 2 * np.pi - g - fw - .22, 8), [2 * np.pi - g - fw, 2 * np.pi - g]])
        rx, zf, zb = B.tor(max(y, .96), o)
        k = t * flare
        rx += .135 * k; zf += .070 * k; zb += .155 * k
        q = oval(y, rx, zf, zb, cz=.01 + .012 * k, angs=a, pw=2.3 - .25 * min(t, 1))
        if pleats and y < .97:      # pleats fan out behind the hips, one deep fold down the back
            for j, an in enumerate(a):
                side = np.exp(-((abs(an - np.pi) - 1.25) / .75) ** 2)
                amp = .085 * pleats * min(t * 1.6, 1) * side * (1 if j % 2 else -1) - (.16 * pleats * min(t * 1.5, 1) if j == 10 else 0)
                q[j] = q[j] + (q[j] - [0, y, .01]) * [1, 0, 1] * amp
        if ragged and y == ys[0]: q[:, 1] += ragged * np.abs(np.sin(np.arange(len(a)) * 2.3))
        R.append(q)
    fs = facing or slot
    B.add(loft(R, lambda i, j: fs if (j in (0, 19) and ys[i] >= .999) else slot, w_skirt, closed=False, sharp=75))
    if trim:            # braid along the opening and the hem
        for side in (0, 20):
            L = [r[side] for r in R]; L2 = [r[1 if side == 0 else 19] for r in R]
            strip = [np.array([p, p + (q - p) * (.35 if facing_w > 9 else .7)]) for p, q in zip(L, L2)]
            out = [s + ((s - [0, 0, .01]) * [1, 0, 1]) * .022 for s in strip]
            B.add(loft(out, trim, w_skirt, closed=False, sharp=80, bump=.2))
    if buttons:
        for y in np.arange(1.03, 1.36, .055):
            g = gap[0] + (gap[1] - gap[0]) * ss(1.06, 1.38, y) + facing_w * .55
            for sg in (1, -1): button(B, y, sg * g, o + .003, buttons, .0105)
    if long and buttons:   # two at the back waist mark the pleats
        for sg in (1, -1): button(B, 1.0, 180 + sg * 26, o + .004, buttons, .013)
    if collar:
        cs, h = collar; a = np.radians(np.linspace(26, 334, 15)); R = []
        for y, r, lean in ((1.425, .118, 0), (1.45, .092, 0), (1.45 + h * .55, .084, .004), (1.45 + h, .094, .012), (1.45 + h * .94, .101, .014), (1.455, .106, .004)):
            R.append(oval(y, r * (1 + (B.wide - 1) * .6), r * .80, r * 1.02, cz=.012 + lean, angs=a, pw=2.0))
        B.add(loft(R, cs, lambda p: w_torso(np.array([p[0] * .5, min(p[1], 1.475), p[2]])), closed=False, sharp=45))

def band(B, y0, y1, o, slot, over_belly=0.0, tilt=0.0, shade=1.0, n=18, bump=.3, w=w_torso):
    """A belt or sash round the body."""
    R = [B.ring(y, q, n=n) for y, q in ((y0, o - .012), (y0 + .002, o), ((y0 + y1) / 2, o + .005), (y1 - .002, o), (y1, o - .012))]
    for r in R: r[:, 1] += tilt * r[:, 0]
    return loft(R, slot, w, sharp=50, shade=shade, bump=bump)
def sash(B, o=.030, slot="accent", y=1.035, tails=True, side=-1, length=.46, back=False):
    B.add(band(B, y - .042, y + .042, o, slot, tilt=.10 * side, bump=1.0))
    ang = np.radians(side * (142 if back else 82)); p = B.ring(y, o + .012, angs=[ang])[0] + [0, -.01, 0]
    d = (p - [0, p[1], .01]); d /= np.linalg.norm(d); f = np.cross((0, 1, 0), d)
    B.add(blob(p + d * .006, (.030, .032, .026), slot, w_torso, 7, 5, bump=.6))
    if tails:
        for k, (L, sp) in enumerate(((length, -.035), (length * .78, .035))):
            pts = [p + d * .012, p + d * .030 + f * sp * .6 + [0, -.08, 0], p + d * .075 + f * sp + [0, -L * .55, 0], p + d * .115 + f * sp * 1.4 + [0, -L, 0]]
            B.add(loft(tube(pts, [(.016, .012), (.030, .010), (.040, .008), (.052, .006)], n=6, ref=d), slot, w_skirt, cap1=True, sharp=45))
def strap(B, slot, side=1, o=.030, width=.042, y_hip=1.0, brass=None, front=True):
    """Diagonal belt from one shoulder to the other hip, round the front and back."""
    R = []
    A = np.linspace(0, 2 * np.pi, 21)
    for a in A:
        # goes over the shoulder `side` at angle 0, crosses the front, under the other hip, up the back
        t = (1 + np.cos(a)) / 2; y = y_hip + (1.445 - y_hip) * t ** .80
        x = side * (.105 * np.cos(a) - .055 * (1 - t) * 1.2) * B.wide; fr = np.sin(a)
        rx, zf, zb = B.tor(min(y, 1.40), o)
        zz = max(0., 1 - min(1, abs(x) / rx) ** 2.3) ** (1 / 2.3)
        z = .01 - zf * zz * fr / max(abs(fr), .35) if fr > 0 else .01 - zb * zz * fr / max(abs(fr), .35)
        if t < .10: x = -side * (rx * (1 - t * 1.2))
        R.append(np.array([x, y, z]))
    R = np.array(R); out = []
    for i in range(len(R)):
        tg = R[(i + 1) % 20 if i < 20 else 1] - R[i - 1 if i > 0 else 19]; tg /= np.linalg.norm(tg)
        n = R[i] - [0, R[i][1] - (.25 if R[i][1] > 1.38 else 0), .01]; n -= tg * (n @ tg); n /= np.linalg.norm(n); s = np.cross(tg, n) * width / 2
        out.append(np.array([R[i] - s - n * .006, R[i] - s + n * .003, R[i] + s + n * .003, R[i] + s - n * .006]))
    m = loft(out, slot, w_torso, closed=False, sharp=40, bump=.2)
    # orientation is ambiguous for a closed loop: face away from the body axis
    tot = sum(np.cross(m.p[b] - m.p[a], m.p[c] - m.p[a]) @ (m.p[a] - [0, m.p[a][1], .01]) for a, b, c in m.f)
    if tot < 0: m.f = [(a, c, b) for a, b, c in m.f]
    B.add(m)
    if brass:
        p = R[4]; B.add(box(p + [0, 0, -.010], (.045, .055, .01), brass, w_torso, rot=rotm((0, 0, 1), side * 38)))
def scabbard(B, o=.05, side=-1, slot="leather", hilt="brass", L=.72):
    p = B.ring(.99, o, angs=[np.radians(side * 88)])[0]; d = np.array([side * .10, -.80, .60]); d /= np.linalg.norm(d); w = lambda q: {"hips": 1.0}
    B.add(loft(tube([p - d * .10, p + d * L * .3, p + d * L * .7, p + d * (L - .1)], [(.012, .022), (.012, .021), (.010, .018), (.006, .009)], n=6, ref=(0, -.6, -.8)), slot, w, cap0=True, cap1=True, sharp=50, bump=.1))
    if hilt:
        B.add(loft(tube([p - d * .10, p - d * .125, p - d * .13], [(.03, .045), (.034, .05), (.01, .015)], n=8, ref=(0, -.6, -.8)), hilt, w, cap0=True, cap1=True, sharp=50, bump=0))
        B.add(loft(tube([p - d * .12, p - d * .22, p - d * .24, p - d * .26], [.012, .012, .019, .012], n=6, ref=(0, -.6, -.8)), "dark", w, cap1=True, sharp=60, bump=0))
def apron(B, slot="linen", y1=.56, bib=True, o=.034):
    R = []
    for y in ([1.30, 1.20] if bib else []) + [1.08, 1.02, .90, .75, y1]:
        g = 24 if y > 1.15 else (52 if y > .95 else 60); a = np.radians(np.linspace(-g, g, 7)); t = max(0, 1.0 - y)
        rx, zf, zb = B.tor(max(y, .96), o); q = oval(y, rx + .03 * t, zf + .12 * t, zb, cz=.01, angs=a)
        q += (q - [0, y, 0]) * [1, 0, 1] * np.where(np.arange(7) % 2, 1, -1)[:, None] * .05 * min(1, t * 3); R.append(q)
    B.add(loft(R, slot, w_skirt, closed=False, sharp=80))
    B.add(band(B, 1.03, 1.065, o + .002, slot, shade=.8))
    if bib:
        for sg in (1, -1):
            pts = [B.ring(1.285, o + .002, angs=[np.radians(sg * 20)])[0]] + [B.ring(y, .020, angs=[np.radians(sg * d)])[0] for y, d in ((1.36, 24), (1.41, 38), (1.445, 62), (1.44, 120), (1.38, 150))]
            B.add(loft(tube(pts, [(.012, .005)] * 6, n=4, ref=(0, .7, -1)), slot, w_torso, sharp=40))
def toolbelt(B, o=.022):
    B.add(band(B, .985, 1.035, o, "leather", shade=.9)); w = lambda q: {"hips": 1.0}
    p = B.ring(1.01, o + .012, angs=[0.])[0]; B.add(box(p, (.055, .05, .012), "brass", w))
    for deg, s, sz in ((62, "leather", (.05, .12, .085)), (-60, "leather", (.05, .10, .10)), (118, "leather", (.045, .11, .075))):
        a = np.radians(deg); p = B.ring(.97, o + .024, angs=[a])[0]; B.add(box(p, sz, s, w, rot=rotm((0, 1, 0), 90 - deg if deg > 0 else -90 - deg), shade=.85))
    q = B.ring(.96, o + .035, angs=[np.radians(-98)])[0]       # hammer
    B.add(loft(tube([q + [0, .10, 0], q + [0, -.20, .02]], [.011, .012], n=6), "cloth2", w, cap0=True, cap1=True, bump=0)); B.add(box(q + [0, .105, 0], (.034, .036, .115), "steel", w))
    q = B.ring(.97, o + .05, angs=[np.radians(64)])[0]          # chisels
    for i, k in enumerate((-.022, .008, .03)): B.add(loft(tube([q + [0, .05, k], q + [0, .125 - .02 * i, k]], [.008, .010], n=5), "cloth2" if i % 2 else "dark", w, cap1=True, bump=0))
