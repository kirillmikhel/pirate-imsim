"""Synthesises every sound effect. Run: python3 audio/synth/make_sfx.py   Output goes to audio/sfx and audio/loops."""
import os, subprocess, sys, wave
from lib import *
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
def save(name, x, peak=.85, folder='sfx', q=3, sr=SR, muffle=True):
    x = sosfilt(butter(1, 30, 'high', fs=SR, output='sos'), x, axis=0)
    x = norm(x, peak); ch = 1 if x.ndim == 1 else 2
    def write(path, y, rate):
        tmp = path + '.wav'
        with wave.open(tmp, 'wb') as w:
            w.setnchannels(ch); w.setsampwidth(2); w.setframerate(rate); w.writeframes((np.clip(y, -1, 1) * 32767).astype('<i2').tobytes())
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', tmp, '-map_metadata', '-1', '-c:a', 'libvorbis', '-q:a', str(q), path + '.ogg'], check=True); os.remove(tmp)
    if sr != SR: write(f'{ROOT}/{folder}/{name}', resample_poly(x, sr // 100, SR // 100, axis=0), sr)
    else: write(f'{ROOT}/{folder}/{name}', x, SR)
    if muffle and folder == 'sfx':       # what it sounds like through a deck: the web build cannot filter live
        os.makedirs(f'{ROOT}/sfx/muffled', exist_ok=True)
        write(f'{ROOT}/sfx/muffled/{name}', resample_poly(norm(lp(x, 480, 3), peak * .9), 1, 4), SR // 4)

# ---------- wood, feet ----------
def knock(f, d=.18, hard=.5):
    x = noise(d) * exp(d, .004 + .004 * (1 - hard), .0008)
    y = reson(x, [f, f * 1.62, f * 2.7, f * 4.3], [9, 8, 7, 5], [1, .7, .45 * hard, .3 * hard])
    return y / np.abs(y).max()
def step(f, heel, scuff, d=.26):
    s = bp(noise(.09), 900, 4200) * exp(.09, .025, .01)
    th = np.sin(2 * np.pi * np.cumsum(f * .55 * (1 + .6 * np.exp(-t(.12) / .015))) / SR) * exp(.12, .03)
    return fade(mix(d, (knock(f, .2, heel), 0, .8), (knock(f * 3.4, .08, .9), .002, .28 + .25 * heel), (th, 0, .45), (knock(f * 1.18, .15, heel * .7), .055, .35), (s, .03, scuff)))
def feet():
    for i in range(5):
        f = [172, 188, 160, 199, 179][i]
        save(f'step_{i+1}', step(f, .45, .05 + .02 * i), .7)
        save(f'run_{i+1}', step(f * 1.12, .95, .12, .22), .85)
    for i in range(4):
        s = bp(noise(.22), 500, 2600) * np.sin(np.pi * t(.22) / .22) ** 2
        save(f'sneak_{i+1}', mix(.26, (s, 0, .5), (lp(knock(140 + 13 * i, .15, .1), 600), .05, .5)), .5)
        q = bp(noise(.2), 700, 3800) * exp(.2, .035, .012) * (1 + .8 * np.sin(2 * np.pi * (38 + 6 * i) * t(.2)))
        save(f'wet_{i+1}', mix(.28, (q, .01, .8), (bubble(.12, 420 + 90 * i, 900), .07, .4), (step(170 + 9 * i, .3, .02), 0, .5)), .7)
        g = noise(.2) * exp(.2, .05, .012) * smooth_noise(.2, 220, .1, 1)
        save(f'sand_{i+1}', bp(g, 700, 5200), .55)
    save('land', mix(.5, (step(118, .9, .15, .4), 0, 1), (knock(92, .3, .5), .01, .8), (creak(.25, 210, 1.2), .1, .15)))
    save('thud', mix(.5, (step(88, .3, .2, .45), 0, 1), (lp(noise(.3), 260) * exp(.3, .06), 0, 1.2)))
def bubble(d, f0, f1):
    f = np.linspace(f0, f1, int(d * SR)); return np.sin(2 * np.pi * np.cumsum(f) / SR) * exp(d, d / 3, .004)
def creak(d, f, bend=1.3, rate=1.0):
    """Stick-slip: a pulse train whose rate wanders, ringing through wood."""
    a = t(d); r = f * .22 * rate * (1 + (bend - 1) * np.sin(np.pi * a / d)) * smooth_noise(d, 9, .8, 1.2)
    ph = np.cumsum(r) / SR; p = np.diff(np.floor(ph), prepend=0) * smooth_noise(d, 40, .3, 1)
    x = lfilter([1], [1, -.6], p) + .02 * noise(d)
    y = reson(x, [f * 1.0, f * 2.1, f * 3.4, f * 5.3, f * 8.1], [14, 16, 14, 10, 8], [.8, 1, .8, .5, .25])
    return norm(y * np.sin(np.pi * np.clip(a / d, 0, 1)) ** .6, 1)
def wood():
    for i, (f, d, b) in enumerate([(210, 1.3, 1.5), (165, 1.9, .7), (260, .9, 1.8), (140, 2.3, 1.3), (190, 1.6, .6)]):
        c = creak(d, f, b); save(f'creak_{i+1}', tail(fade(c, .05, .15), .7, .18, 1800), .6)
    latch = mix(.2, (knock(900, .08, 1), 0, .5), (knock(620, .1, 1), .06, .7))
    save('door', tail(mix(1.15, (latch, 0, .6), (creak(.75, 300, 1.7, 1.1), .16, .5), (knock(120, .3, .4), .86, .8)), .4, .15), .8)
    save('door_close', tail(mix(.75, (creak(.3, 280, .7), 0, .3), (knock(105, .35, .7), .3, 1), (knock(640, .1, 1), .36, .5)), .4, .2), .85)
    r = mix(.6, *[(knock(520 + 60 * (i % 3), .09, 1), .01 + .085 * i, .5 + .3 * (i % 2)) for i in range(5)], *[(knock(130, .2, .3), .02 + .17 * i, .5) for i in range(3)])
    save('door_locked', r, .75)
    save('hatch', tail(mix(1.2, (creak(.55, 190, 1.4), 0, .5), (knock(84, .4, .7), .6, 1), (knock(97, .3, .5), .68, .6), (lp(noise(.3), 300) * exp(.3, .05), .6, .9)), .5, .2), .9)
    cr = noise(.5) * exp(.5, .05, .001)
    parts = [(knock(rng.uniform(300, 1500), .15, 1), rng.exponential(.09), rng.uniform(.2, .7)) for _ in range(26)]
    save('break', mix(.9, (bp(cr, 400, 6000), 0, .5), (knock(130, .3, .9), 0, 1), *parts), .9)
    save('chop', mix(.4, (knock(230, .3, 1), 0, 1), (bp(noise(.05), 1500, 7000) * exp(.05, .008), 0, .4), (knock(95, .3, .5), .004, .7)), .85)
    save('hammer', mix(.8, (knock(410, .2, 1), 0, .9), (iron(1480, .3, .05), 0, .12), (knock(430, .2, 1), .38, 1), (iron(1510, .3, .05), .38, .12)), .8)
# ---------- metal ----------
def iron(f, d, tau, ratios=(1, 1.51, 2.32, 2.76, 3.93, 5.41, 6.8)):
    y = np.zeros(int(d * SR))
    for i, r in enumerate(ratios):
        if f * r < SR * .45: y += np.sin(2 * np.pi * f * r * (1 + rng.uniform(-.004, .004)) * t(d) + rng.random() * 6) * np.exp(-t(d) / (tau / (1 + .55 * i))) / (1 + .45 * i)
    return y * np.minimum(1, t(d) / .0008)
def metal():
    b = np.zeros(int(3.6 * SR))
    for r, g, tau in [(.5, .55, 2.2), (1, 1, 1.5), (1.003, .5, 1.4), (1.19, .7, 1.1), (1.5, .4, .8), (2, .75, .7), (2.51, .35, .4), (2.66, .3, .35), (3.01, .3, .28), (4.17, .22, .16), (5.43, .15, .1)]:
        b += g * np.sin(2 * np.pi * 620 * r * t(3.6) + rng.random() * 6) * np.exp(-t(3.6) / tau)
    b += np.pad(bp(noise(.03), 2000, 9000) * exp(.03, .006), (0, len(b) - int(.03 * SR))) * .5
    save('bell', fade(b * np.minimum(1, t(3.6) / .001), 0, .5), .9)
    save('clang', tail(mix(1.1, (iron(410, 1.0, .3), 0, 1), (iron(1130, .6, .12), .002, .4), (knock(260, .1, 1), 0, .5)), .4, .1), .85)
    for i in range(4):
        f = [1850, 2150, 1640, 2380][i]
        sc = bp(noise(.22), 3000, 9500) * exp(.22, .05, .01) * smooth_noise(.22, 90, .2, 1)
        save(f'clash_{i+1}', mix(.8, (iron(f, .7, .13), 0, .7), (iron(f * 1.37, .6, .09), .003, .5), (bp(noise(.02), 2000, 9000) * exp(.02, .004), 0, .7), (sc, .015, .35)), .8)
    def sw(d, lo, hi):
        a = t(d); e = np.exp(-((a - d * .45) / (d * .17)) ** 2); n = noise(d); out = np.zeros(len(a))
        for k in range(6):
            c = lo * (hi / lo) ** (k / 5); out += bp(n, c * .75, c * 1.3) * np.exp(-((np.linspace(0, 1, len(a)) * 1.0 - (k / 5 if k < 3 else (5 - k) / 5 * .9 + .1)) / .4) ** 2)
        return fade(out * e, .01, .03)
    for i in range(3): save(f'swing_{i+1}', sw(.3 + .03 * i, 420 + 60 * i, 2600), .6)
    save('draw', mix(.6, (bp(noise(.4), 2500, 9000) * np.linspace(0, 1, int(.4 * SR)) ** 1.5 * smooth_noise(.4, 150, .5, 1), 0, .4), (iron(2700, .3, .1), .36, .5)), .55)
    k = lambda j: iron(3100 + 420 * j, .16, .035)
    save('keys', mix(.5, *[(k(j % 5), .03 + .055 * j + .01 * rng.random(), rng.uniform(.3, .8)) for j in range(7)]), .5)
    save('unlock', mix(.7, (k(1), 0, .25), (k(3), .08, .25), (knock(700, .1, 1), .22, .6), (knock(420, .14, 1), .38, 1), (iron(900, .2, .04), .38, .3)), .75)
    save('coin', mix(.6, *[(iron(4200 + 500 * j, .3, .08), .05 * j, .6 / (1 + j * .3)) for j in range(4)]), .5)
    pawl = mix(.3, (knock(760, .1, 1), 0, .7), (iron(1250, .18, .035), 0, .3), (knock(240, .15, .8), .012, .8))
    save('winch', mix(1.5, *[(pawl, .02 + .235 * i + .02 * rng.random(), .8 + .2 * rng.random()) for i in range(6)], (creak(1.4, 150, 1.2), .03, .35)), .8)
    save('reload', mix(1.6, (knock(1100, .06, 1), 0, .4), (bp(noise(.35), 1800, 6000) * np.sin(np.pi * t(.35) / .35) * smooth_noise(.35, 60, .2, 1), .2, .2), (bp(noise(.25), 1200, 4800) * np.sin(np.pi * t(.25) / .25), .7, .3), (knock(520, .1, 1), .93, .4), (knock(1500, .05, 1), 1.35, .5), (iron(2300, .1, .02), 1.35, .3)), .55)
    save('dry_fire', mix(.2, (knock(1500, .06, 1), 0, .8), (iron(2500, .12, .02), 0, .4)), .55)
# ---------- powder ----------
def boom(d, f0, f1, tau, crack, body=300):
    a = t(d); f = f1 + (f0 - f1) * np.exp(-a / .06)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-a / tau) * np.minimum(1, a / .002)
    n = lp(noise(d), body) * np.exp(-a / (tau * .8)) * 3
    c = noise(d) * np.exp(-a / .018) * crack
    return soft(s + n + c, 1.8)
def rumble(d, f, tau): return lp(noise(d), f, 3) * exp(d, tau, .05) * smooth_noise(d, 5, .4, 1)
def powder():
    save('pistol', tail(mix(.7, (boom(.6, 190, 70, .05, 1.3, 1400), 0, 1), (bp(noise(.05), 2000, 9000) * exp(.05, .01), 0, .6)), 1.4, .28, 3500), .92)
    save('musket', tail(mix(.8, (bp(noise(.06), 2500, 8000) * exp(.06, .012), 0, .3), (boom(.7, 170, 55, .08, 1.3, 1000), .045, 1)), 2.0, .33, 3000), .88)
    save('cannon', tail(mix(1.8, (boom(1.7, 170, 46, .26, 1.6, 900), 0, 1), (norm(rumble(1.7, 160, .5), 1), .05, .5)), 2.6, .5, 1600), .9, q=4)
    save('cannon_far', tail(fade(mix(2.2, (norm(rumble(2.1, 260, .5), 1), 0, .7), (norm(hp(lp(boom(1.5, 150, 58, .3, .5, 420), 520), 45), 1), 0, 1.3)), .02, .3), 2.6, .6, 600), .85, muffle=False)
    deb = [(knock(rng.uniform(180, 900), .2, .8), .15 + rng.exponential(.45), rng.uniform(.05, .28)) for _ in range(30)]
    save('blast', tail(mix(2.8, (boom(2.2, 150, 40, .42, 1.7, 850), 0, 1.1), (norm(rumble(2.7, 190, .8), 1), .02, .7), *deb), 2.6, .5, 1700), .9, q=4)
    save('blast_far', tail(fade(mix(3, (norm(rumble(2.9, 240, .9), 1), 0, 1), (norm(hp(lp(boom(2, 120, 48, .5, .4, 380), 460), 40), 1), 0, 1.3)), .03, .4), 2.8, .6, 520), .85, muffle=False)
    save('ball_pass', bp(noise(.9), 300, 1400) * np.exp(-((t(.9) - .4) / .16) ** 2) * .8, .7)
    f = noise(1.4) * smooth_noise(1.4, 60, .3, 1); save('fizz', fade(hp(f, 2500) * np.exp(-((t(1.4) - .3) / .6) ** 2), .05, .2), .45)
# ---------- water ----------
def drops(d, n, lo=500, hi=2200, at=None):
    return mix(d, *[(bubble(.05 + .05 * rng.random(), (f := rng.uniform(lo, hi)), f * rng.uniform(1.1, 1.7)), (at or (lambda: rng.uniform(0, d - .1)))(), rng.uniform(.1, .6)) for _ in range(n)])
def splash(d, size):
    a = t(d); n = noise(d); b = bp(n, 250, 900 + 900 / size) * exp(d, .12 * size, .008) + .5 * bp(n, 1500, 6500) * exp(d, .22 * size, .03) * smooth_noise(d, 60, .3, 1)
    lowt = np.sin(2 * np.pi * np.cumsum(90 + 80 * np.exp(-a / .05)) / SR) * exp(d, .07 * size)
    return norm(b, 1) + .5 * lowt + .35 * drops(d, int(26 * size), at=lambda: min(d - .11, .08 + rng.exponential(.18 * size)))
def water():
    save('splash', splash(1.5, 1.3), .9); save('splash_small', splash(.8, .6), .6)
    save('splash_big', tail(mix(2.4, (splash(2.3, 2.4), 0, 1), (rumble(1.5, 200, .3) * 2, 0, 1)), .8, .15), .95)
    for i in range(3):
        a = t(.95); s = bp(noise(.95), 350, 2200 + 300 * i) * np.sin(np.pi * np.clip(a / .95, 0, 1)) ** 1.6 * smooth_noise(.95, 14, .5, 1)
        save(f'swim_{i+1}', mix(1, (norm(s, 1), 0, .7), (drops(.9, 14, 400, 1500), .05, .5)), .6)
        o = bp(noise(.7), 300, 1700) * np.exp(-((t(.7) - .3) / .15) ** 2)
        save(f'oar_{i+1}', mix(1.1, (knock(300 + 20 * i, .12, .5), 0, .3), (norm(o, 1), .12, .8), (drops(.6, 9, 700, 2000), .45, .4)), .65)
    p = mix(1.6, (creak(.5, 330, 1.4), 0, .35), (knock(180, .2, .5), .5, .6), (norm(bp(noise(.7), 400, 2600) * exp(.7, .22, .08), 1), .55, .6), (drops(.7, 12, 300, 900), .6, .4), (creak(.35, 270, .7), 1.1, .25))
    save('pump', p, .75)
    save('drink', mix(1.1, *[(bubble(.11, 260 + 30 * i, 470 + 30 * i), .05 + .24 * i, .8) for i in range(4)], *[(bp(noise(.08), 300, 900) * exp(.08, .02), .04 + .24 * i, .4) for i in range(4)]), .6)
    save('pour', fade(mix(1.6, (drops(1.6, 60, 350, 1300), 0, .5), (norm(bp(noise(1.6), 600, 4000), 1), 0, .2)), .1, .3), .6)
# ---------- ropes, cloth, hands ----------
def cloth():
    r = bp(noise(.7), 500, 3000) * smooth_noise(.7, 30, .1, 1) * np.sin(np.pi * t(.7) / .7)
    save('rope', mix(.8, (norm(r, 1), 0, .5), (creak(.5, 420, 1.3), .15, .4)), .55)
    save('climb', mix(.6, (norm(r, 1)[:int(.4 * SR)], 0, .4), (knock(190, .2, .3), .2, .7)), .55)
    th = lp(bp(noise(.3), 90, 1200) * exp(.3, .05, .004), 900); save('hook_throw', mix(.8, (norm(bp(noise(.5), 500, 1800) * np.exp(-((t(.5) - .22) / .1) ** 2), 1), 0, .7), (norm(r, 1), .1, .3)), .5)
    save('hook_catch', mix(.6, (iron(980, .4, .09), 0, .5), (knock(260, .2, 1), 0, 1), (creak(.35, 400, 1.2), .15, .4)), .75)
    for i in range(2): save(f'sail_crack_{i+1}', mix(.7, (norm(th, 1), 0, 1), (norm(bp(noise(.5), 300, 2500) * exp(.5, .1, .02) * smooth_noise(.5, 25, .1, 1), 1), .02, .4)), .75)
    save('sail_drop', fade(mix(1.7, (norm(bp(noise(1.6), 200, 1800) * smooth_noise(1.6, 11, .05, 1) ** 1.6, 1), 0, .8), (norm(th, 1), 1.2, .8), (creak(.9, 240, 1.4), .2, .2)), .05, .2), .75)
    save('pickup', mix(.3, (norm(bp(noise(.18), 700, 3500) * np.sin(np.pi * t(.18) / .18) ** 2, 1), 0, .4), (knock(480, .1, .5), .13, .6)), .5)
    save('throw', norm(bp(noise(.35), 400, 1700) * np.exp(-((t(.35) - .16) / .07) ** 2), 1), .45)
    for i in range(3): save(f'hit_{i+1}', mix(.35, (lp(noise(.2), 500 + 120 * i) * exp(.2, .025, .001), 0, 2.4), (np.sin(2 * np.pi * np.cumsum(75 + 90 * np.exp(-t(.25) / .02)) / SR) * exp(.25, .05), 0, 1), (bp(noise(.06), 900, 3500) * exp(.06, .012), 0, .4)), .85)
    save('stab', mix(.4, (bp(noise(.12), 1200, 5200) * exp(.12, .03, .012), 0, .5), (lp(noise(.2), 420) * exp(.2, .03), .02, 2)), .7)
    save('choke', mix(.9, (norm(r, 1), 0, .4), (norm(bp(noise(.5), 350, 1100) * exp(.5, .2, .1), 1), .1, .25), (lp(noise(.2), 300) * exp(.2, .05), .65, 1.2)), .6)
# ---------- whistle ----------
def pipes():
    def pipe(f):       # f: frequency track
        ph = 2 * np.pi * np.cumsum(f * (1 + .012 * np.sin(2 * np.pi * 27 * np.arange(len(f)) / SR))) / SR
        return np.sin(ph) + .12 * np.sin(2 * ph) + .05 * bp(rng.standard_normal(len(f)), 1800, 5000)
    a = t(1.25); f = np.interp(a, [0, .12, .22, .75, .95, 1.25], [1500, 1520, 2250, 2300, 1900, 1480])
    e = np.minimum(1, a / .03) * np.minimum(1, (1.25 - a) / .15); save('whistle', tail(pipe(f) * e, .9, .15, 4500), .7)
    a = t(.7); f = np.interp(a, [0, .2, .35, .7], [1700, 1720, 2350, 2300]); save('whistle_navy', tail(np.concatenate([pipe(f), pipe(f * 1.0)[:int(.45 * SR)]]) * np.concatenate([np.minimum(1, a / .02) * np.minimum(1, (.7 - a) / .08), np.interp(t(.45), [0, .02, .3, .45], [0, 1, 1, 0])]), .9, .15, 4500), .7)
# ---------- voices ----------
VOW = {'a': (730, 1090, 2440), 'o': (570, 840, 2410), 'u': (330, 870, 2240), 'e': (530, 1840, 2480), 'i': (300, 2200, 2900), '@': (500, 1450, 2450), 'r': (420, 1250, 1650)}
def speak(syl, f0, contour, rate=5.0, effort=.5, breath=.05, shake=0., vows='a@oeru@', nasal=.12):
    """Mumbling through closed lips: source, three moving formants, soft consonant dips. No words."""
    d = syl / rate + .25; n = int(d * SR); a = np.arange(n) / SR
    pts = np.array([[*VOW[rng.choice(list(vows))]] for _ in range(syl + 2)], float); x = np.clip(a * rate, 0, syl + .99); i = x.astype(int); fr = np.clip((x - i) * 2.2 - .6, 0, 1); fr = fr * fr * (3 - 2 * fr)
    F = pts[i] * (1 - fr)[:, None] + pts[i + 1] * fr[:, None]
    stress = np.repeat(rng.uniform(.65, 1, syl + 2), SR)[(np.minimum(x, syl + 1)).astype(int) * SR]; stress = lp(np.pad(stress, (2000, 0), 'edge'), 14)[2000:]
    pitch = f0 * np.interp(a / d, np.linspace(0, 1, len(contour)), contour) * (1 + .07 * (stress - .8) / .2) * (1 + .012 * smooth_noise(d, 14, -1, 1) + shake * np.sin(2 * np.pi * 7.5 * a))
    ph = np.cumsum(pitch) / SR; saw = ph % 1.0; oq = .62 - .2 * effort
    g = np.where(saw < oq, np.sin(np.pi * saw / oq) ** 2 * (1 + effort * saw / oq), 0); src = np.diff(g, prepend=0) * SR / 3000 + breath * noise(d)[:n] * (.4 + g)
    out = np.zeros(n); B = 512; zs = [np.zeros(2) for _ in range(4)]
    for s in range(0, n, B):               # block-wise formant filters
        seg = src[s:s + B]; fs = list(F[s]) + [3400]
        for k, (fc, bw, gn) in enumerate(zip(fs, [80, 110, 170, 250], [1, 1.1 + .5 * effort, .9 + .7 * effort, .5 + .6 * effort])):
            r = np.exp(-np.pi * bw / SR); g0 = (1 - r) * np.sqrt(1 - 2 * r * np.cos(4 * np.pi * fc / SR) + r * r); y, zs[k] = lfilter([g0], [1, -2 * r * np.cos(2 * np.pi * fc / SR), r * r], seg, zi=zs[k]); out[s:s + B] += gn * y * (1 if k % 2 == 0 else -1)
    out += nasal * lp(src, 300)
    dip = .5 - .5 * np.cos(2 * np.pi * (x - .0)); env = (.1 + .9 * dip ** .6) * stress
    env *= np.minimum(1, a / .04) * np.minimum(1, np.maximum(0, d - a) / .16)
    cons = np.zeros(n)
    for k in range(1, syl):
        if rng.random() < .45:
            c = bp(noise(.05), *[(2500, 7000), (1500, 4000), (400, 1200)][rng.integers(3)]) * exp(.05, .015, .006); p = int(k / rate * SR) - 1100; cons[p:p + len(c)] += c
    y = out * env; return fade(norm(y, 1) + .022 * cons, .01, .06)
def voices():
    for i in range(4):
        v = lambda *a, **k: speak(*a, **k)
        save(f'voice_calm_{i+1}', v([4, 6, 5, 7][i], 112, [1.08, 1.12, .98, 1.02, .82], 4.4, .4, .05), .6)
        save(f'voice_curious_{i+1}', v([2, 3, 4, 3][i], 122, [1.0, .95, 1.05, 1.42], 4.6, .4, .05, vows='ue@ao'), .7)
        save(f'voice_angry_{i+1}', v([3, 4, 3, 5][i], 158, [1.1, 1.3, 1.2, .9], 5.2, .95, .07, vows='aoe@a'), .85)
        save(f'voice_scared_{i+1}', v([4, 3, 5, 4][i], 205, [1.0, 1.25, 1.12, 1.3], 6.4, .45, .16, .035, vows='eia@'), .7)
    for i in range(3):
        s = speak([2, 1, 2][i], 215, [.95, 1.25, 1.2, .95], 2.4, 1, .06, vows='aoa'); save(f'shout_{i+1}', tail(soft(s, 1.6), 1.0, .2, 2500), .9)
        g = speak(1, [150, 135, 170][i], [1.35, 1.0, .7], 3.4, .8, .2, vows='@a'); save(f'grunt_{i+1}', g, .75)
        save(f'whisper_{i+1}', hp(speak(4 + i, 120, [1, 1, .9], 5, .1, 2.2, nasal=0) * 1.0, 900), .4)
    save('die', fade(speak(2, 160, [1.4, 1.1, .6], 1.8, .7, .3, .03, vows='a@'), .01, .3), .75)
    save('snore', mix(2.6, (fade(bp(noise(1.1), 180, 900) * (.35 + .65 * (np.sin(2 * np.pi * 26 * t(1.1)) > .1)) * np.sin(np.pi * t(1.1) / 1.1), .05, .1), 0, 1), (bp(noise(.9), 400, 1500) * np.sin(np.pi * t(.9) / .9), 1.4, .25)), .5)
    save('laugh', mix(1.4, *[(speak(1, 150 - 6 * i, [1.2, .9], 6, .5, .15, vows='a'), .05 + .2 * i, 1 - .13 * i) for i in range(5)]), .65)
    c = np.zeros(int(13.5 * SR))
    for k in range(34):
        s = speak(int(rng.integers(3, 9)), rng.uniform(88, 150), [1, 1.1, .95, .9], rng.uniform(4, 5.5), .3, .05); at = rng.uniform(0, 12) ; c += mix(13.5, (s, at, rng.uniform(.25, .8)))
    save('crowd', loopify(lp(c, 1500), 1.5), .6, 'loops', q=1)
# ---------- gulls ----------
def gulls():
    def cry(f, d):
        a = t(d); fr = f * np.interp(a / d, [0, .15, .5, 1], [.72, 1.12, 1, .7]); ph = 2 * np.pi * np.cumsum(fr) / SR
        y = sum(np.sin(ph * h) / h ** .8 for h in range(1, 7)); return bp(y, 900, 6500) * np.sin(np.pi * a / d) ** .7
    for i, pat in enumerate([[(0, .5, 1150), (.6, .32, 1200), (1.0, .28, 1180), (1.34, .26, 1150), (1.66, .24, 1100)], [(0, .7, 980), (.95, .6, 1020)], [(0, .26, 1320), (.32, .26, 1330), (.64, .24, 1290), (.95, .4, 1180)]]):
        save(f'gull_{i+1}', tail(mix(2.2, *[(cry(f, d), at, .8) for at, d, f in pat]), 1.6, .3, 3500), .55, muffle=False)
# ---------- loops ----------
def st(f):            # two decorrelated takes
    return np.stack([f(), f()], 1)
def loops():
    def sea(d, slow, lo, hi, hiss):
        def one():
            n = noise(d); sw = smooth_noise(d, slow) ** 1.5; sw2 = smooth_noise(d, slow * 1.7) ** 2
            return norm(bp(n, lo, hi, 1), 1) * (.25 + .75 * sw) + hiss * norm(bp(noise(d), 1800, 6500, 1), 1) * (.08 + sw2) + .5 * norm(lp(noise(d), 130), 1) * (.3 + .7 * sw)
        return loopify(st(one), 2.5)
    save('sea_calm', sea(16, .33, 160, 900, .22), .6, 'loops', 1); save('sea_rough', sea(16, .5, 110, 1500, .6), .75, 'loops', 1)
    def lap():
        x = np.zeros(int(13.5 * SR))
        for _ in range(16): x += mix(13.5, (norm(bp(noise(.8), 250, 1300) * exp(.8, .2, .09), 1), rng.uniform(0, 12.4), rng.uniform(.2, .7)), (drops(.6, 8, 350, 1100), rng.uniform(0, 12.8), .3))
        return x + .06 * norm(lp(noise(13.5), 500), 1)
    save('lapping', loopify(st(lap), 1.5), .6, 'loops', 1)
    def rush(): return norm(bp(noise(9.5), 200, 2600, 1), 1) * smooth_noise(9.5, 2.2, .5, 1) + .35 * norm(hp(noise(9.5), 3000), 1) * smooth_noise(9.5, 3, .1, 1)
    save('bow_wash', loopify(st(rush), 1.5), .65, 'loops', 1)
    def wind(lo, hi, q):
        d = 15.5; n = noise(d); f = smooth_noise(d, .55, lo, hi); out = np.zeros(len(n)); B = 256; z = np.zeros(2)
        for s in range(0, len(n), B):
            fc = f[s]; r = np.exp(-np.pi * fc / q / SR); out[s:s + B], z = lfilter([1 - r], [1, -2 * r * np.cos(2 * np.pi * fc / SR), r * r], n[s:s + B], zi=z)
        return norm(out, 1) * smooth_noise(d, .7, .35, 1)
    save('wind_low', loopify(st(lambda: wind(170, 420, 1.6) + .4 * wind(90, 200, 1.5)), 2), .65, 'loops', 1)
    save('rigging', loopify(st(lambda: .8 * wind(620, 1050, 14) + .5 * wind(1300, 1900, 18)), 2), .5, 'loops', 1)
    def below():
        d = 17.5; x = .7 * norm(bp(noise(d), 60, 260, 2), 1) * smooth_noise(d, .4, .4, 1) + .3 * norm(lp(noise(d), 420), 1) * smooth_noise(d, .5) ** 2
        for _ in range(7): c = creak(rng.uniform(.8, 2), rng.uniform(110, 230), rng.uniform(.6, 1.6)); x += mix(d, (lp(c, 1400), rng.uniform(0, 15), rng.uniform(.08, .28)))
        return x
    save('below_deck', loopify(st(below), 2), .6, 'loops', 1)
    d = 8; fl = np.zeros(int(d * SR))
    for _ in range(230): e = noise(.03) * exp(.03, rng.uniform(.001, .006), .0004); fl += mix(d, (bp(e, *sorted(rng.uniform(600, 7000, 2) + [0, 900])), rng.uniform(0, d - .05), rng.exponential(.5)))
    save('fire', loopify(norm(fl, 1) * 1.0 + .5 * norm(bp(noise(d), 90, 700, 1), 1) * smooth_noise(d, 6, .35, 1), 1), .75, 'loops', 1)
    save('flood', loopify(norm(bp(noise(7), 250, 3000, 1), 1) * smooth_noise(7, 5, .6, 1) + .5 * drops(7, 160, 250, 1100), 1), .7, 'loops', 1)
    x = np.zeros(int(6.8 * SR))
    for k in range(24): x += mix(6.8, (norm(lp(bp(noise(.35), 80, 1600) * exp(.35, .045, .005), 1100), 1), max(0, k * .27 + rng.uniform(-.05, .05)), rng.uniform(.4, 1)))
    save('sail_flap', loopify(x + .3 * norm(bp(noise(6.8), 300, 2200), 1) * smooth_noise(6.8, 9, .1, 1), .5), .7, 'loops', 1)
# ---------- interface ----------
def ui():
    save('ui_tick', mix(.09, (knock(1250, .07, .6), 0, .8)), .35, muffle=False)
    save('ui_select', mix(.3, (knock(720, .12, .8), 0, .8), (pluck(587, .25, .3, .985), .0, .25)), .45, muffle=False)
    pg = bp(noise(.5), 900, 6500) * np.exp(-((t(.5) - .2) / .1) ** 2) * smooth_noise(.5, 70, .3, 1)
    save('ui_page', fade(pg, .02, .1), .4, muffle=False); save('ui_page_close', fade(pg[::-1][:int(.35 * SR)], .02, .08), .35, muffle=False)
    save('ui_quill', fade(hp(noise(.7), 2500) * smooth_noise(.7, 22, 0, 1) ** 3, .02, .1), .22, muffle=False)
    save('ui_stamp', mix(.5, (knock(140, .35, .3), 0, 1), (lp(noise(.2), 350) * exp(.2, .03), 0, 1.5)), .7, muffle=False)
    def bowl(f, d, **k): return bowed(f, d, **k)
    save('notice_curious', tail(mix(1.0, (pluck(293.7, .9, .35), 0, .7), (pluck(311.1, .9, .35), .11, .5)), 1.2, .3, 3000), .5, muffle=False)
    save('notice_searching', tail(mix(1.5, (bowl(146.8, 1.1, attack=.05, release=.6), 0, .7), (bowl(155.6, 1.1, attack=.1, release=.6), .08, .5), (pluck(73.4, 1.2, .3), 0, .8)), 1.2, .3, 2500), .6, muffle=False)
    save('notice_hostile', tail(mix(1.7, (bowl(146.8, 1.0, attack=.015, release=.6), 0, .8), (bowl(207.7, 1.0, attack=.015, release=.6), 0, .6), (lp(noise(.5), 160) * exp(.5, .13), 0, 3), (pluck(73.4, 1.3, .6), 0, .9)), 1.4, .3, 3000), .8, muffle=False)
    save('notice_calm', tail(mix(1.6, (pluck(440, 1.2, .25), 0, .5), (pluck(293.7, 1.3, .25), .2, .6)), 1.4, .3, 2500), .4, muffle=False)
    save('goal', tail(mix(2.0, (pluck(293.7, 1.6, .3), 0, .6), (pluck(349.2, 1.6, .3), .17, .5), (pluck(440, 1.7, .3), .34, .6)), 1.6, .35, 3000), .45, muffle=False)
    hb = lambda f, g: lp(np.sin(2 * np.pi * f * t(.16)) * exp(.16, .035, .006), 200) * g
    save('heartbeat', mix(.9, (hb(58, 1), 0, 1), (hb(50, .7), .2, 1)), .8, muffle=False)
if __name__ == '__main__':
    want = sys.argv[1:]
    for f in [feet, wood, metal, powder, water, cloth, pipes, voices, gulls, loops, ui]:
        if not want or f.__name__ in want: rng = np.random.default_rng(1720); import lib; lib.rng = np.random.default_rng(1720); f(); print(f.__name__, flush=True)
