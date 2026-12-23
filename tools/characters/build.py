"""Builds assets/characters/people.glb.  Run: python3 tools/characters/build.py   (needs numpy and bpy's mathutils)
Parts: body_<outfit>[_n], head_<name>, hat_<name>, each with a far version ending in _lo. people/model/person_look.gd combines and colours them."""
import os, sys
import bpy                                   # brings in mathutils
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from body import *
import heads as H

def captain():
    b = Body(wide=1.02); breeches(b); boots(b, .45); shirt(b, under=.026); vest(b, y0=.88); neck(b); cravat(b)
    coat(b, hem=.40, o=.026, flare=1.12, gap=(9, 26, 44), facing="trim", facing_w=15, trim="trim", collar=("trim", .058), pleats=1.1)
    b.both(sleeve(b, "coat", .016, .50, cuff=("trim", .375, .492, .034))); b.both(ruffle(b)); b.both(hand(1.12))
    sash(b, .044, side=-1, y=1.05, length=.52, back=True); strap(b, "leather", side=1, o=.036, width=.05, brass="brass"); return b
def pirate(n):
    b = Body(wide=[1.02, .98, 1.08][n], fem=[0, 1, 0][n], belly=[0, 0, .03][n], girth=[1, .96, 1.08][n], arm=[1.05, .95, 1.15][n], leg=[1, .95, 1.05][n], dx=[0, -.008, .012][n]); shirt(b, open_neck=True, slot="linen"); neck(b)
    if n == 0: breeches(b); boots(b, .40); vest(b, gap=24, y0=.95); b.both(sleeve(b, "linen", .012, .40, blouse=.012, cuff=("linen", .365, .41, .014))); b.both(bare_arm(b, .37))
    if n == 1: breeches(b); stockings(b); foot(b, "boots", buckle="brass"); coat(b, hem=.84, o=.026, gap=(16, 30, 26), facing="coat", collar=("coat", .035)); b.both(sleeve(b, "coat", .010, .49, cuff=("trim", .43, .482, .016)))
    if n == 2: slops(b, ragged=.05); stockings(b, "skin"); foot(b, "skin", sole=False, tall=.092); b.both(sleeve(b, "linen", .012, .26, blouse=.010)); b.both(bare_arm(b, .22)); strap(b, "leather", side=1, o=.018, brass="brass")
    b.both(hand(1.12)); sash(b, [.022, .036, .020][n], side=[1, -1, 1][n], length=.34); return b
def pilot():
    b = Body(wide=.95, girth=.90, arm=.90, leg=.88, fem=.5, dx=-.008); breeches(b); stockings(b); foot(b, "boots", buckle="steel"); shirt(b, under=.026); vest(b, y0=.86); neck(b); neckerchief(b, "accent")
    coat(b, hem=.44, o=.024, flare=.85, gap=(10, 24, 30), facing="coat", collar=("trim", .070), buttons="steel", pleats=.9)
    b.both(sleeve(b, "coat", .012, .50, cuff=("trim", .40, .488, .024))); b.both(hand(1.08)); return b
def gunner():
    b = Body(wide=1.20, girth=1.22, belly=.045, arm=1.36, leg=1.16, dx=.032); breeches(b, o=.006); stockings(b); foot(b, "boots", .004); shirt(b, open_neck=True); neck(b)
    b.both(sleeve(b, "linen", .010, .25, blouse=.010, cuff=("linen", .21, .255, .014))); b.both(bare_arm(b, .22)); b.both(hand(1.26)); apron(b, "leather", y1=.50); b.both(cuffband(b)); return b
def cuffband(b, slot="leather"):
    return loft(tube([arm_at(s) for s in (.455, .457, .505, .507)], [.03 * b.arm, .0405 * b.arm, .0365 * b.arm, .028 * b.arm], n=9), slot, w_arm, sharp=45, bump=.2)
def carpenter():
    b = Body(wide=1.10, girth=1.10, fem=.9, belly=.012, arm=1.16, leg=1.10, dx=.014); breeches(b); stockings(b); boots(b, .34, bucket=False); shirt(b, open_neck=True); neck(b); vest(b, gap=15, y0=.97, buttons=None)
    b.both(sleeve(b, "linen", .013, .275, blouse=.010, cuff=("linen", .225, .285, .020))); b.both(bare_arm(b, .24)); b.both(hand(1.18)); toolbelt(b, .030); return b
def lookout():
    b = Body(wide=.90, girth=.86, arm=.82, leg=.84, dx=-.014); slops(b, y1=.42, r=.088, ragged=.03); stockings(b, "skin"); foot(b, "skin", sole=False, tall=.088, ); shirt(b, open_neck=True, puff=.018); neck(b)
    b.both(sleeve(b, "linen", .012, .36, blouse=.014)); b.both(bare_arm(b, .33)); b.both(hand(1.02)); band_sash(b); return b
def band_sash(b): b.add(band(b, 1.0, 1.05, .022, "cloth2", tilt=.08)); neckerchief(b, "accent")
def navy(n):
    b = Body(wide=[1, 1.06, .95][n], fem=[0, 0, 1][n], belly=[0, .03, 0][n], girth=[1, 1.08, .96][n], arm=[1, 1.08, .92][n], leg=[1, 1.05, .95][n], dx=[0, .01, -.008][n]); slops(b, y1=.44, r=.112); stockings(b); foot(b, "boots", buckle="steel"); shirt(b, under=.026); vest(b, y0=.96, buttons=None); neck(b); neckerchief(b)
    coat(b, hem=.86, o=.026, gap=(8, 22, 16), facing="trim", facing_w=16, collar=("trim", .036)); b.both(sleeve(b, "coat", .012, .50, cuff=("trim", .42, .492, .016))); b.both(hand(1.10)); return b
def marine(n):
    b = Body(wide=[1.06, 1.0][n], fem=[0, .9][n], arm=[1.08, 1][n], dx=[.008, 0][n]); breeches(b); stockings(b, "stocking", y0=.56); foot(b, "boots", buckle="brass"); shirt(b, under=.026); vest(b, y0=.90); neck(b); cravat(b, tail=False)
    coat(b, hem=.55, o=.026, flare=.95, gap=(8, 20, 40), facing="trim", facing_w=17, trim="trim", collar=("trim", .046)); b.both(sleeve(b, "coat", .013, .50, cuff=("trim", .395, .492, .026))); b.both(hand(1.10))
    strap(b, "linen", 1, .040, .052, brass="brass"); strap(b, "linen", -1, .045, .052); b.add(band(b, 1.01, 1.055, .042, "linen")); b.add(box((-.12 * b.wide, .93, .21), (.15, .11, .05), "dark", w_skirt, rot=rotm((0, 1, 0), 24))); return b
def officer(rank):
    b = Body(wide=1.02 + .04 * rank, belly=.045 * rank, girth=1 + .06 * rank, dx=.008 * rank); breeches(b); stockings(b, y0=.50); foot(b, "boots", buckle="brass"); shirt(b, under=.026); vest(b, y0=.86); neck(b); cravat(b)
    coat(b, hem=.46, o=.026, flare=1.05 + .1 * rank, gap=(11, 26, 42), facing="trim", facing_w=16, trim="brass", collar=("trim", .046)); b.both(sleeve(b, "coat", .014, .50, cuff=("trim", .385, .492, .030)))
    b.both(ruffle(b)); b.both(hand(1.08)); scabbard(b, .055)
    if rank: strap(b, "accent", 1, .040, .075); b.both(loft(tube([arm_at(.362), arm_at(.364), arm_at(.376), arm_at(.378)], [.05, .088, .087, .05], n=10), "brass", w_arm, sharp=45, bump=.1))
    return b
def cook():
    b = Body(wide=1.08, girth=1.20, belly=.075, arm=1.14, leg=1.06, dx=.014); breeches(b); stockings(b); foot(b, "boots"); shirt(b, "cloth2"); neck(b); neckerchief(b)
    b.both(sleeve(b, "cloth2", .012, .28, blouse=.010, cuff=("cloth2", .235, .29, .018))); b.both(bare_arm(b, .24)); b.both(hand(1.14)); apron(b, "linen", y1=.48); return b
def prisoner():
    b = Body(wide=.96, girth=.88, arm=.86, leg=.86, dx=-.006); slops(b, y1=.36, r=.078, ragged=.08); stockings(b, "skin", y0=.5); foot(b, "skin", sole=False, tall=.088); shirt(b, open_neck=True, y0=.90, o=.012, puff=.004); neck(b)
    b.add(loft([b.ring(.93, .014), b.ring(.87, .032), b.ring(.79, .046)], "linen", w_skirt, sharp=80).moved(lambda p: p + [0, .035 * np.sin(p[0] * 60 + p[2] * 40), 0] if p[1] < .83 else p))
    b.both(sleeve(b, "linen", .013, .40, blouse=.012)); b.both(bare_arm(b, .37)); b.both(hand(1.08)); return b

def head(hair, stubble=0., brow=(1., 0.), open_=1., lash=0., **k):
    h = H.Head(**k); h.skin(stubble); h.eyes(open_, lash); h.brows(*brow); hair(h); return h.m
def heads():
    o = {}
    def f(h): H.cap_hair(h, .013, front=.188, side=.085); H.queue(h, L=.27, r=.023, ribbon="accent")
    o["captain"] = head(f, stubble=0., brow=(1.15, .4), jaw=1.02, nose=1.02, cheek=1.35, fem=.5, open_=.9, lash=.5)
    def f(h): H.cap_hair(h, .012, front=.194, side=.07); H.curtain(h, 1.33, spread=.035)
    o["pilot"] = head(f, brow=(.85, .3), jaw=.92, nose=1.15, hook=1.0, cheek=1.7, old=2.0, open_=.72, nose_w=.9, long=1.03)
    def f(h): H.beard(h, .016, .9)
    o["gunner"] = head(f, brow=(1.3, .8), jaw=1.25, nose=1.0, nose_w=1.4, lips=1.3, open_=.85)
    def f(h): H.cap_hair(h, .016, front=.192, side=.085, back=.05); hbun(h)
    o["carpenter"] = head(f, brow=(1.05, 0), jaw=1.12, nose=.88, nose_w=1.1, cheek=1.2, open_=.95, lash=.4)
    def f(h): H.cap_hair(h, .010, front=.186, side=.080, back=.04); H.bandana(h)
    o["lookout"] = head(f, brow=(.85, -.6), jaw=.90, nose=.84, chin=.8, open_=1.15, eye=1.08, lash=.3)
    def f(h): H.cap_hair(h, .009, front=.186)
    o["short"] = head(f, stubble=1, jaw=1.06, nose=1.05, broken=1.)
    def f(h): H.cap_hair(h, .011, front=.190, side=.09); H.queue(h, .16, .017); 
    o["queue"] = head(f, jaw=.98, nose=.95, brow=(.9, 0), chin=1.2)
    def f(h): H.cap_hair(h, .011, front=.190); H.beard(h, .013, .35)
    o["beard"] = head(f, jaw=1.08, nose=1.08, brow=(1.2, .5), nose_w=1.15)
    def f(h): H.cap_hair(h, .012, front=.188, side=.08); H.queue(h, .30, .021)
    o["woman_a"] = head(f, jaw=.90, nose=.84, brow=(.75, -.3), lips=1.35, cheek=1.3, lash=.8, open_=1.05, chin=.85)
    def f(h): H.cap_hair(h, .013, front=.186, side=.085, back=.06); hbun(h)
    o["woman_b"] = head(f, jaw=.97, nose=.92, brow=(.85, .1), nose_w=1.25, lips=1.5, cheek=1.2, lash=.7)
    def f(h): H.cap_hair(h, .010, front=.196, side=.10, recede=1.); H.moustache(h, .042, .0105, .018); H.queue(h, .12, .015)
    o["moustache"] = head(f, stubble=1, jaw=1.03, nose=1.2, hook=.8, brow=(1.2, .2))
    def f(h): H.wig(h)
    o["wig"] = head(f, jaw=.98, nose=1.12, hook=.6, brow=(.9, .5), chin=1.2, open_=.8)
    def f(h): H.wig(h, .26, curls=3)
    o["wig_old"] = head(f, jaw=1.18, nose=1.18, hook=.4, brow=(1.4, .8), old=1.5, open_=.72, nose_w=1.15)
    def f(h): H.moustache(h, .038, .010, .010)
    o["cook"] = head(f, stubble=1, jaw=1.24, nose=1.0, nose_w=1.35, brow=(1.2, -.4), cheek=1.6, open_=.85)
    def f(h): H.cap_hair(h, .014, front=.190, side=.07); H.curtain(h, 1.44, spread=-.005, wave=.03); H.beard(h, .009, .15)
    o["prisoner"] = head(f, jaw=.92, nose=1.0, cheek=1.8, old=1.6, brow=(1., -.8), open_=1.05)
    return o
def hbun(h):
    c = H.CHIN + np.array([0, .165, .125]) * H.K; h.m.join(blob(c, (.040, .038, .034), "hair", H.W_H, 8, 5, bump=1.0))
def hats():
    return {"captain": H.tricorn(1.16, 1.04, trim="brass", feather=True, cockade="brass"), "tricorn": H.tricorn(1.0, 1.0), "tricorn_white": H.tricorn(1.0, 1.05, trim="linen", cockade="dark"),
            "tricorn_gold": H.tricorn(1.08, 1.06, trim="brass", cockade="dark"), "round": H.round_hat(), "knit": H.knit_cap(), "cook": H.mob_cap()}
def bandana_hat():
    h = H.Head(); h.m = Mesh(); H.bandana(h); return h.m

if __name__ == "__main__":
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../..")
    bodies = {"captain": captain(), "pilot": pilot(), "gunner": gunner(), "carpenter": carpenter(), "lookout": lookout(), "cook": cook(), "prisoner": prisoner(), "officer": officer(0), "navy_captain": officer(1)}
    for i in range(3): bodies["pirate_%d" % i] = pirate(i); bodies["navy_%d" % i] = navy(i)
    for i in range(2): bodies["marine_%d" % i] = marine(i)
    for b in bodies.values():      # broad bodies carry their arms further out; the game moves the shoulder bone by the same dx
        for i, w in enumerate(b.m.w):
            k = sum(v for q, v in w.items() if q[:4] in ("arm_", "fore", "hand", "fing")); b.m.p[i] = b.m.p[i] + np.array([b.dx * k * np.sign(b.m.p[i][0]), 0, 0])
    hd = heads(); ht = hats(); ht["bandana"] = bandana_hat()
    fin = {}
    for n, b in bodies.items(): fin["body_" + n] = finish(b.m)
    for n, m in hd.items(): fin["head_" + n] = finish(m)
    for n, m in ht.items(): fin["hat_" + n] = finish(m)
    for n, a in fin.items():
        k = n.split("_")[0]
        other = [fin["head_short"]] if k == "body" else ([fin["body_navy_0"]] if k == "head" else [fin["head_short"]])
        bake_ao(a, [a] + other, 40 if "--fast" not in sys.argv else 10)
    lo = {}
    for n, a in fin.items(): lo[n + "_lo"] = thin(a, {"body": .36, "head": .26, "hat": .45}[n.split("_")[0]])
    fin.update(lo)
    os.makedirs(root + "/assets/characters", exist_ok=True); write_glb(root + "/assets/characters/people.glb", fin)
    for n, a in fin.items(): print("%-20s %5d tris %5d verts" % (n, len(a["f"]), len(a["p"])))
    print({n: b.dx for n, b in bodies.items() if b.dx})
