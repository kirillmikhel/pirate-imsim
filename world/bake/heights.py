"""Step 1 of the world bake: terrain heights, surface weights, reef teeth, tree spots and noise textures.
Run tools/bake_world.sh. Output is raw binary in the folder given as argv[1]; bake.gd turns it into resources."""
import sys, json
import numpy as np
from scipy.ndimage import gaussian_filter, distance_transform_edt, map_coordinates

OUT = sys.argv[1]
X0, Z0, NX, NZ, CELL = -1300.0, -1000.0, 1301, 1001, 2.0
rng = np.random.default_rng(7)
xs = X0 + np.arange(NX) * CELL
zs = Z0 + np.arange(NZ) * CELL
X, Z = np.meshgrid(xs, zs)


def field(sigma_m, seed):
    """Smooth random field, roughly -1..1."""
    r = np.random.default_rng(seed).standard_normal((NZ, NX))
    f = gaussian_filter(r, sigma_m / CELL, mode="wrap")
    return np.clip(f / f.std() / 2.2, -1.3, 1.3)


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


WX = field(14, 1) * 7 + field(5, 2) * 2.6
WZ = field(14, 3) * 7 + field(5, 4) * 2.6


def sd(poly, warp=1.0):
    """Distance to a coast polygon, positive inland. The noise warp makes the outline natural."""
    px, pz = X + WX * warp, Z + WZ * warp
    P = np.array(poly, float)
    best = np.full(X.shape, 1e12)
    inside = np.zeros(X.shape, bool)
    for i in range(len(P)):
        a, b = P[i], P[(i + 1) % len(P)]
        ex, ez = b - a
        t = np.clip(((px - a[0]) * ex + (pz - a[1]) * ez) / (ex * ex + ez * ez), 0, 1)
        best = np.minimum(best, (px - a[0] - t * ex) ** 2 + (pz - a[1] - t * ez) ** 2)
        c = (a[1] > pz) != (b[1] > pz)
        with np.errstate(divide="ignore", invalid="ignore"):
            inside ^= c & (px < (b[0] - a[0]) * (pz - a[1]) / (b[1] - a[1]) + a[0])
    return np.where(inside, 1, -1) * np.sqrt(best)


def seg(poly, wx=0.0, wz=0.0):
    best = np.full(X.shape, 1e12)
    for a, b in zip(poly[:-1], poly[1:]):
        ex, ez = b[0] - a[0], b[1] - a[1]
        t = np.clip(((X + wx - a[0]) * ex + (Z + wz - a[1]) * ez) / (ex * ex + ez * ez), 0, 1)
        best = np.minimum(best, (X + wx - a[0] - t * ex) ** 2 + (Z + wz - a[1] - t * ez) ** 2)
    return np.sqrt(best)


def bump(x, z, r, p=1.0):
    return np.exp(-(((X - x) ** 2 + (Z - z) ** 2) / (r * r)) ** p)


def coast(d, cliff, cliff_h):
    """Height near the shore. cliff 0 = beach, 1 = sheer rock from deep water."""
    beach = np.where(d > 0, 0.075 * d + 0.0008 * d * d, -(0.10 * -d + 0.0021 * d * d))
    beach = np.minimum(beach, 4 + 0.03 * d)
    wall = np.where(d > 0, cliff_h * sstep(-3, 9, d), -1.35 * -d - 0.2)
    return beach * (1 - cliff) + wall * cliff


rug = field(4, 11) * 0.6 + field(9, 12)
ridge = 1 - np.abs(field(11, 13)) * 1.6
sea = -21.0 + 3.0 * field(60, 20) + 0.8 * field(12, 21)
H = np.maximum(sea, -26)
H = H - 14 * sstep(1050, 1290, np.abs(X)) - 14 * sstep(780, 990, np.abs(Z))
FLAT = np.zeros(X.shape)   # 1 where buildings stand
ISLE = np.zeros(X.shape, int)
FLOOR = 24.0


def add(idx, h, d):
    global H
    h = np.maximum(h, -FLOOR)
    ISLE[(h > -9) & (h > H)] = idx
    H = np.maximum(H, h)


# --- 1 navy base: low rocky point with a parade ground, pine hill behind it to the east
NAVY = [(486, -470), (494, -506), (530, -545), (600, -562), (672, -530), (702, -470), (682, -405), (622, -378), (560, -385), (520, -408), (498, -436)]
d = sd(NAVY, 0.8)
cl = 0.55 * sstep(560, 640, X) + 0.25
h = coast(d, cl, 7 + 3 * rug)
hill = 40 * bump(628, -482, 48) * (0.8 + 0.25 * ridge) + 17 * bump(585, -515, 34)
h += hill * sstep(4, 40, d)
f = sstep(62, 44, np.hypot((X - 532) * 1.05, (Z + 450) * 1.0)) * sstep(3, 13, d)
h = h * (1 - f) + 3.6 * f
FLAT = np.maximum(FLAT, f)
add(1, h, d)

# --- 2 main port: the largest island, two peaks, fort headland to the west, town beach in the south-west
MAIN = [(640, 62), (700, 8), (800, -22), (900, 8), (972, 90), (988, 190), (940, 292), (850, 342), (760, 334), (706, 300), (684, 255), (700, 212), (664, 180), (634, 122)]
d = sd(MAIN)
bay = sstep(80, 20, np.hypot(X - 700, (Z - 245) * 0.9))
cl = np.clip(0.85 - 0.95 * bay, 0, 1)
h = coast(d, cl, 14 + 5 * rug)
h += (88 * bump(846, 120, 78) + 58 * bump(905, 225, 58) + 26 * bump(770, 40, 55)) * (0.75 + 0.28 * ridge) * sstep(6, 90, d)
f = sstep(40, 27, np.hypot(X - 672, Z - 116)) * sstep(1, 8, d)
h = h * (1 - f) + 19.0 * f
FLAT = np.maximum(FLAT, f)
f = sstep(58, 36, np.hypot(X - 736, (Z - 248) * 0.9)) * sstep(4, 16, d)
h = h * (1 - f) + (3.0 + 5.0 * sstep(712, 790, X)) * f
FLAT = np.maximum(FLAT, f)
add(2, h, d)

# --- 3 free port: a crescent open to the east, so the usual wind leaves the harbour calm
FREE = [(-640, 232), (-690, 203), (-770, 212), (-842, 270), (-868, 350), (-838, 432), (-770, 477), (-690, 480), (-626, 452), (-616, 424),
        (-660, 412), (-684, 380), (-690, 335), (-686, 290), (-672, 264), (-640, 252)]
d = sd(FREE, 0.7)
cl = np.clip(sstep(-760, -840, X) + 0.7 * sstep(240, 215, Z) + 0.75 * sstep(440, 465, Z), 0, 1)
h = coast(d, cl, 9 + 4 * rug)
h += (50 * bump(-812, 330, 50) + 34 * bump(-775, 432, 40) + 20 * bump(-735, 232, 32)) * (0.8 + 0.25 * ridge) * sstep(8, 60, d)
t = sstep(-690, -770, X)
f = sstep(78, 52, np.hypot(X + 715, (Z - 332) * 0.85)) * sstep(3, 13, d)
h = h * (1 - f) + (1.9 + 9.0 * t) * f
FLAT = np.maximum(FLAT, f)
add(3, h, d)
# dredged berth along the quay (quay face at x = -668), and a clear approach
q = sstep(-670, -667, X) * sstep(-555, -583, X) * sstep(262, 276, Z) * sstep(376, 364, Z)
H = H * (1 - q) + np.minimum(H, -9.0) * q

# --- 4 the coves: long dark cliffs with deep inlets a ship can hide in
COVE = [(-146, 510), (-120, 474), (-72, 456), (-50, 453), (-49, 500), (-40, 524), (-20, 526), (-8, 505), (-6, 450), (30, 446), (50, 452),
        (53, 500), (70, 508), (88, 496), (86, 457), (122, 470), (152, 505), (154, 545), (112, 586), (42, 601), (12, 590), (8, 556), (-18, 554), (-26, 592), (-82, 599), (-132, 570)]
d = sd(COVE, 0.55)
h = coast(d, 1.0, 24 + 7 * rug + 5 * ridge)
h += (15 * bump(-88, 520, 34) + 21 * bump(112, 528, 38) + 9 * bump(20, 480, 25)) * sstep(3, 24, d)
gully = np.maximum(sstep(34, 0, np.hypot(X + 30, Z - 536)), 0) * sstep(0, 3, d)
h = h * (1 - 0.8 * gully) + (0.6 + 0.12 * np.maximum(d, 0)) * 0.8 * gully   # small landing beach inside the west inlet
add(4, h, d)
inlets = np.zeros(X.shape)

# --- 5 wreck island: low dunes, a sand spit pointing east, one rocky knob
WRECK = [(-764, -400), (-732, -432), (-670, -442), (-612, -418), (-590, -390), (-548, -374), (-552, -364), (-600, -360), (-650, -338), (-712, -344), (-752, -370)]
d = sd(WRECK, 0.8)
h = coast(d, 0.0, 0)
h += (3.5 + 2.5 * field(10, 31)) * sstep(8, 34, d) + 17 * bump(-722, -396, 15, 1.6) * (0.8 + 0.3 * rug) + 5 * bump(-660, -400, 25)
add(5, h, d)

# --- 6 lookout rock: a leaning tooth, seen from everywhere
r = np.hypot((X + 88 + WX * 0.35) * 1.0, (Z + 94 + WZ * 0.35) * 1.25)
ang = np.arctan2(Z + 94, X + 88)
r2 = r * (1 + 0.10 * np.sin(ang * 5 + 1) + 0.06 * np.sin(ang * 9))
h = np.where(r2 < 34, 53 * sstep(20, 7.5, r2) + 9 * sstep(30, 19, r2) - 1.2 + 2.5 * rug * sstep(30, 24, r2), -1.2 - 1.3 * (r2 - 34))
h = np.minimum(h, 49 + 3.0 * rug + 0.45 * (X + 88))
h = np.maximum(h, 21 * sstep(13, 4, np.hypot(X + 62, Z + 104)) + np.minimum(0, -0.7 * (np.hypot(X + 62, Z + 104) - 13)))
h = np.maximum(h, 11 * sstep(10, 3, np.hypot(X + 112, Z + 72)) + np.minimum(0, -0.7 * (np.hypot(X + 112, Z + 72) - 10)))
add(6, h, r)

# --- reef: a flat crest 2.5 m under, steep on both sides
RN = [(395, -395), (350, -330), (330, -240), (335, -147), (294, 76)]
RS = [(294, 200), (310, 320), (353, 417)]
w = field(16, 41) * 7
dr = np.minimum(seg(RN, w, w * 0.6), seg(RS, w, w * 0.6))
# the warp must not move the ends of the channel or close it
wide = 11 + 3 * field(20, 42)
top = -2.6 - 0.22 * field(8, 43)
h = np.where(dr < wide, top, top - 0.75 * (dr - wide) - 0.012 * (dr - wide) ** 2)
ch = sstep(100, 92, Z) + sstep(176, 184, Z)
h = np.where((Z > 85) & (Z < 191), np.minimum(h, -16 + 12.0 * np.clip(ch, 0, 1)), h)
add(7, h, dr)
H = np.where((np.abs(Z - 138) < 38) & (np.abs(X - 294) < 90), np.minimum(H, -14.5), H)

# teeth: clusters of black rock with clear gaps of 45 m or more between clusters
teeth = []


def cluster(x, z, n, spread, seed):
    g = np.random.default_rng(seed)
    for i in range(n):
        a, rr = g.uniform(0, 6.28), spread * np.sqrt(g.uniform(0.05, 1))
        teeth.append((x + rr * np.cos(a), z + rr * np.sin(a) * 1.2, g.uniform(1.3, 2.9), g.uniform(0.7, 2.6)))


def along(poly, step, first, seed):
    s = first
    for a, b in zip(poly[:-1], poly[1:]):
        L = np.hypot(b[0] - a[0], b[1] - a[1])
        while s < L:
            t = s / L
            cx, cz = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            i, j = int(round((cz - Z0) / CELL)), int(round((cx - X0) / CELL))
            cluster(cx - w[i, j], cz - w[i, j] * 0.6, 4 + (seed + int(s)) % 3, 8, seed + int(s) + int(cx))
            s += step
        s -= L


along(RN, 74, 8, 100)
along(RS, 74, 12, 300)
cluster(464, -508, 4, 8, 501)      # the Hangman's Teeth: lee shore of the prison ship
cluster(470, -470, 4, 7, 502)
cluster(-545, -392, 3, 8, 503)
for x, z, r, y in teeth:
    k = np.hypot(X - x, Z - z)
    H = np.where(k < r * 2.2, np.maximum(H, y * 0.6 + 1.0 - (y * 0.6 + 4.5) * (k / (r * 2.2)) ** 1.0), H)
# the Hangman's shoal under those teeth
s = np.maximum(bump(465, -508, 17, 2), bump(470, -470, 15, 2))
H = np.maximum(H, -2.4 - 22 * (1 - s))

# broken cliff faces: vertical buttresses and ledges, only on steep land
gz, gx = np.gradient(H, CELL)
steep = sstep(0.7, 1.8, np.hypot(gx, gz)) * (H > 0.5) * (ISLE != 7)
H = H + gaussian_filter(steep.astype(float), 1.0) * (3.4 * field(3.2, 61) + 2.6 * field(7, 62)) * sstep(0.5, 6, H)

# --- surface weights
gz, gx = np.gradient(H, CELL)
slope = np.hypot(gx, gz)
rock = sstep(0.75, 1.25, slope + 0.22 * rug)
sand = sstep(3.2, 1.6, H + 0.7 * rug) * (1 - rock)
sand = np.where(ISLE == 5, np.maximum(sand, sstep(7.5, 4.0, H + 2 * rug) * (1 - rock) * 0.9), sand)
rock = np.where((ISLE == 4) | (ISLE == 6) | (ISLE == 7), np.maximum(rock, sstep(0.25, 0.5, slope + 0.1 * rug)), rock)
sand = np.where((ISLE == 7) | (ISLE == 6), sand * 0.25, sand) * (1 - 0.0 * rock)
grass = np.clip(1 - rock - sand, 0, 1) * np.clip(0.75 + 0.4 * field(7, 51), 0.2, 1)
path = np.clip(FLAT * (0.75 + 0.5 * field(5, 52)), 0, 1) * (1 - rock)
W = np.stack([rock, sand, grass, path], -1)

# --- trees: x, y, z, scale, yaw, kind (0 palm, 1 pine, 2 bush, 3 boulder)
trees = []
lo = {1: (0, 90), 2: (120, 60), 3: (110, 0), 4: (0, 60), 5: (34, 0), 6: (0, 5)}
wood = field(18, 61)
KEEP = [(-715, 332, 60), (532, -450, 46), (672, 116, 36), (736, 248, 46)]
for isle, (npalm, npine) in lo.items():
    zi, xi = np.where((ISLE == isle) & (H > 1.6) & (slope < 0.85) & (FLAT < 0.5))
    if len(zi) == 0:
        continue
    for kind, n in ((0, npalm), (1, npine), (2, (npalm + npine) * 2 + 12)):
        got, tries = 0, 0
        while got < n and tries < n * 60:
            tries += 1
            k = rng.integers(len(zi)); i, j = zi[k], xi[k]
            y = H[i, j]
            if kind == 0 and (y > 26 or rng.random() > 0.35 + 0.65 * sstep(14, 2, y) or wood[i, j] < -0.5):
                continue
            if kind == 1 and (y < 4 or wood[i, j] < -0.15):
                continue
            x, z = xs[j] + rng.uniform(-1, 1), zs[i] + rng.uniform(-1, 1)
            if kind != 2 and any((x - t[0]) ** 2 + (z - t[2]) ** 2 < 12 for t in trees if t[5] != 2):
                continue
            trees.append((x, y - 0.15, z, rng.uniform(0.75, 1.3), rng.uniform(0, 6.28), kind)); got += 1
    # palms between the houses, off the street
    if isle in (2, 3):
        zi, xi = np.where((ISLE == isle) & (FLAT > 0.6) & (H > 1.4))
        for k in rng.integers(len(zi), size=16):
            trees.append((xs[xi[k]], H[zi[k], xi[k]] - 0.1, zs[zi[k]], rng.uniform(0.8, 1.15), rng.uniform(0, 6.28), 9))
# boulders at the foot of cliffs
zi, xi = np.where((H > -2.0) & (H < 2.5) & (rock > 0.5) & (ISLE != 7) & (ISLE > 0))
for k in rng.permutation(len(zi))[:520]:
    trees.append((xs[xi[k]], H[zi[k], xi[k]] - 0.4, zs[zi[k]], rng.uniform(0.6, 2.4) ** 1.2, rng.uniform(0, 6.28), 3))
for x, z, r, y in teeth:
    trees.append((x, y, z, r, rng.uniform(0, 6.28), 4))   # 4 = tooth: y is its top


# --- noise textures: 256 px tileable. R fbm clouds, G fine fbm, B cellular foam, A streaks
def tile(n, sig, seed):
    r = np.random.default_rng(seed).standard_normal((n, n))
    f = gaussian_filter(r, sig, mode="wrap")
    return f / f.std()


def norm(a, k=2.4):
    return np.clip(a / k * 0.5 + 0.5, 0, 1)


N = 256
fbm = sum(tile(N, s, 70 + i) * a for i, (s, a) in enumerate([(26, 1.0), (13, 0.55), (6.5, 0.32), (3.2, 0.17), (1.6, 0.08)]))
fbm = norm(fbm / fbm.std())
fine = sum(tile(N, s, 80 + i) * a for i, (s, a) in enumerate([(9, 1.0), (4.5, 0.6), (2.2, 0.35), (1.1, 0.2)]))
fine = norm(fine / fine.std())
g = np.random.default_rng(90)
pts = g.uniform(0, N, (260, 2))
P = np.concatenate([pts + np.array([a, b]) * N for a in (-1, 0, 1) for b in (-1, 0, 1)])
from scipy.spatial import cKDTree
yy, xx = np.mgrid[0:N, 0:N]
wob = np.stack([xx + 5 * tile(N, 6, 91), yy + 5 * tile(N, 6, 92)], -1)
dd, _ = cKDTree(P).query(wob, k=2)
cell = np.clip(1 - (dd[..., 1] - dd[..., 0]) / 6.0, 0, 1) ** 1.5      # bright net between bubbles
rr = np.random.default_rng(95).standard_normal((N, N))
streak = norm((lambda a: a / a.std())(gaussian_filter(rr, (1.6, 22), mode="wrap") + 0.5 * gaussian_filter(rr, (3.5, 40), mode="wrap")))
noise = (np.stack([fbm, fine, cell, streak], -1) * 255).astype(np.uint8)
# ripple heights -> normal map (xy) + height
rip = tile(N, 5.5, 101) + 0.62 * tile(N, 2.6, 102) + 0.3 * tile(N, 1.3, 103)
dx = (np.roll(rip, -1, 1) - np.roll(rip, 1, 1)); dz = (np.roll(rip, -1, 0) - np.roll(rip, 1, 0))
sc = 2.6 * dx.std()
ripn = (np.stack([np.clip(dx / sc * 0.5 + 0.5, 0, 1), np.clip(dz / sc * 0.5 + 0.5, 0, 1), norm(rip / rip.std()), np.ones_like(rip)], -1) * 255).astype(np.uint8)

H.astype("<f4").tofile(OUT + "/height.f32")
(np.clip(W, 0, 1) * 255).astype(np.uint8).tofile(OUT + "/weights.u8")
ISLE.astype(np.uint8).tofile(OUT + "/isle.u8")
noise.tofile(OUT + "/noise.u8"); ripn.tofile(OUT + "/ripple.u8")
json.dump({"x0": X0, "z0": Z0, "nx": NX, "nz": NZ, "cell": CELL, "trees": [[float(v) for v in t] for t in trees],
           "teeth": [[float(v) for v in t] for t in teeth]}, open(OUT + "/meta.json", "w"))


def at(x, z):
    return float(map_coordinates(H, [[(z - Z0) / CELL], [(x - X0) / CELL]], order=1)[0])


for n, x, z in [("prison", 420, -500), ("frigate", 500, -330), ("start", 250, -640), ("harbour", -610, 300), ("silver", 485, 144), ("fog", 676, 553), ("channel", 294, 138), ("berth", -664.8, 325)]:
    print(n, round(at(x, z), 1))
print("trees", len(trees), "teeth", len(teeth), "peaks", [round(float(H[ISLE == i].max()), 1) for i in range(1, 8)])
if len(sys.argv) > 2:
    from PIL import Image
    L = np.clip(0.55 + (-gx - gz) * 0.35, 0.15, 1)[..., None]
    c = np.where((H > 0)[..., None], W[..., :3] @ np.array([[120, 110, 105], [225, 205, 150], [80, 140, 60]]) * L, np.stack([30 + 0 * H, 60 + 6 * np.maximum(H, -25) + 60, 150 + 3 * np.maximum(H, -25)], -1))
    Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).save(sys.argv[2])
