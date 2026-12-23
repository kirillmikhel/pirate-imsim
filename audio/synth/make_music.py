"""The score: one original minor-key tune in 6/8 (D), rendered as layers that share length and key.
Run: python3 audio/synth/make_music.py"""
import os, subprocess, wave, sys
import lib
from lib import *
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'music')
E8 = 60 / 66 / 3            # an eighth at dotted-crotchet = 66
BAR = 6 * E8; BARS = 32; LEN = BAR * BARS
N = {'C': 0, 'C#': 1, 'D': 2, 'Eb': 3, 'E': 4, 'F': 5, 'F#': 6, 'G': 7, 'G#': 8, 'A': 9, 'Bb': 10, 'B': 11}
def hz(n): return 440 * 2 ** ((N[n[:-1]] + 12 * int(n[-1]) - 57) / 12)
A1 = 'D4 2 E4 1 F4 2 G4 1 | A4 3 A4 2 G4 1 | G4 2 E4 1 C4 2 E4 1 | G4 5 r 1'
TUNE = f'''{A1} | F4 2 E4 1 D4 2 F4 1 | E4 2 C4 1 A3 3 | D4 2 E4 1 F4 1 E4 2 | D4 5 r 1 |
{A1} | Bb4 2 A4 1 G4 2 F4 1 | E4 2 F4 1 G4 2 E4 1 | D4 6 | D4 4 r 2 |
C5 2 A4 1 F4 2 A4 1 | C5 3 C5 2 D5 1 | C5 2 G4 1 E4 2 G4 1 | C5 5 r 1 | Bb4 2 A4 1 G4 2 A4 1 | Bb4 2 C5 1 D5 3 | C#5 2 A4 1 E5 2 C#5 1 | A4 5 r 1 |
{A1} | Bb4 2 A4 1 G4 2 D4 1 | C#4 2 E4 1 A4 2 G4 1 | F4 2 E4 1 D4 3 | D4 5 r 1'''
CH = 'Dm Dm C C Dm Am Dm Dm Dm Dm C C Bb C Dm Dm F F C C Gm Gm A A Dm Dm C C Bb A Dm Dm'.split()
NOTES = {'Dm': 'D3 A3 D4 F4 A4', 'C': 'C3 G3 C4 E4 G4', 'Am': 'A2 E3 A3 C4 E4', 'Bb': 'Bb2 F3 Bb3 D4 F4', 'F': 'F2 C3 A3 C4 F4', 'Gm': 'G2 D3 Bb3 D4 G4', 'A': 'A2 E3 A3 C#4 E4', 'D': 'D3 A3 D4 F#4 A4'}
NOTES = {k: v.split() for k, v in NOTES.items()}
def melody():
    at = 0; out = []
    tk = TUNE.replace('|', ' ').split()
    for n, l in zip(tk[::2], tk[1::2]): out.append((n, at, int(l))) if n != 'r' else None; at += int(l)
    assert at == BARS * 6, at
    return out
class Track:
    def __init__(s, length=LEN): s.b = np.zeros((int(length * SR), 2)); s.wrap = True
    def add(s, x, at, g=1., pan=0.):
        i = int(at * SR); idx = i + np.arange(len(x)); L = len(s.b)
        if not s.wrap: keep = idx < L; idx = idx[keep]; x = x[keep]
        idx %= L; s.b[idx, 0] += x * g * np.cos((pan + 1) * np.pi / 4); s.b[idx, 1] += x * g * np.sin((pan + 1) * np.pi / 4)
    def room(s, secs=2.2, wet=.3, bright=3200):
        L = len(s.b); m = int(secs * SR)
        for c in range(2):
            ir = lp(lib.rng.standard_normal(m), bright) * np.exp(-np.arange(m) / SR / (secs / 6)); ir /= np.sqrt((ir ** 2).sum()); ir = np.pad(ir, (0, max(0, L - m)))[:L]
            s.b[:, c] += wet * np.fft.irfft(np.fft.rfft(s.b[:, c]) * np.fft.rfft(ir), L)      # circular: loops without a seam
def course(f, d, bright=.4):           # paired strings, a hair apart, like a cittern
    return pluck(f, d, bright, .9965) + .7 * pluck(f * 1.0022, d, bright * .8, .996)
def viol(f, d, **k): return bowed(f, d, **k)
def drum(f=78, tau=.13, slap=.25, d=.5):
    a = t(d); return np.sin(2 * np.pi * np.cumsum(f * (1 + .5 * np.exp(-a / .02))) / SR) * np.exp(-a / tau) + slap * bp(noise(d), 400, 2500) * np.exp(-a / .02)
def hum(): return lib.rng.uniform(-.012, .012)
def calm():
    k = Track(); m = melody()
    for b, c in enumerate(CH):
        ns = NOTES[c]; pat = [0, 2, 3, 1, 3, 2] if b % 4 != 3 else [0, 2, 4, 3, None, None]
        for e, i in enumerate(pat):
            if i is not None: k.add(course(hz(ns[i]), 2.4, .28), b * BAR + e * E8 + hum(), (.42 if e == 0 else .24) * lib.rng.uniform(.8, 1.1), -.35)
    for n, at, l in m:                 # first half: the tune alone on strings. Second half: a distant fiddle takes it
        if at < 96: k.add(course(hz(n), 2.6, .5), at * E8 + hum(), .42, .25)
        else: k.add(viol(hz(n), l * E8 * 1.02, attack=.14, bright=.25, release=.16), at * E8, .2, .3)
    for b in range(0, BARS, 4): k.add(viol(hz('D2'), BAR * 4.1, attack=1.2, vib=3, depth=.002, bright=.1, release=1.2), b * BAR, .13, 0)
    k.room(2.6, .42, 2800); return k
def suspicion():
    k = Track()
    for b in range(BARS):
        up = b % 8 in (4, 5); root = 'Eb2' if up else 'D2'
        for e in (0, 3): k.add(drum(58, .16, .04), b * BAR + e * E8, .55 if e == 0 else .28)
        k.add(viol(hz(root), BAR * .55, attack=.05, vib=4, depth=.003, bright=.25, release=.4), b * BAR, .34, -.2)
        k.add(viol(hz(root), BAR * .35, attack=.05, vib=4, depth=.003, bright=.2, release=.3), b * BAR + 3 * E8, .2, -.2)
        if b % 2 == 0:
            for j, n in enumerate(['A3', 'Bb3'] if b % 4 == 0 else ['F3', 'E3']):
                x = viol(hz(n), BAR * 1.0, attack=.5, vib=6.5, depth=.009, bright=.3, release=.6); x = x * (.7 + .3 * np.sin(2 * np.pi * 9 * t(len(x) / SR)[:len(x)]))
                k.add(x, (b + j) * BAR, .13, .4)
        if b % 4 == 2:
            for j, n in enumerate(['D4', 'Eb4', 'D4']): k.add(course(hz(n), 1.8, .3), b * BAR + (1 + j) * E8 + hum(), .26, .1)
        if b % 8 == 7: k.add(course(hz('A2'), 3, .4), b * BAR + 3 * E8, .5, -.1)
    k.room(3.0, .5, 2200); return k
def chase():
    k = Track(); h = E8 / 2; B = BAR / 2; m = melody()
    for r in range(2):                 # double time: the tune passes twice
        off = r * LEN / 2
        for n, at, l in m:
            d = l * h; x = viol(hz(n) * (1 if r == 0 else 1), max(.14, d * .92), attack=.025, vib=6, depth=.006, bright=.75, release=.05); k.add(x, off + at * h, .3 * (1.15 if at % 3 == 0 else .9), .25)
            if r == 1: k.add(viol(hz(n) / 2, max(.14, d * .92), attack=.03, vib=5, bright=.5, release=.05), off + at * h, .2, -.3)
        for b, c in enumerate(CH):
            ns = NOTES[c]
            for e in range(6):
                k.add(drum(72 if e % 3 == 0 else 104, .11 if e % 3 == 0 else .05, .3, .4), off + b * B + e * h, [.8, .16, .28, .6, .16, .34][e])
                k.add(viol(hz(ns[0]) , h * .8, attack=.012, vib=0, bright=.55, release=.03), off + b * B + e * h, [.4, .16, .2, .32, .16, .2][e], -.15)
            for e in (0, 2, 3, 5):
                for j, n in enumerate(ns[1:]): k.add(course(hz(n), .6, .55), off + b * B + e * h + j * .008, .13 if e % 3 == 0 else .08, .45)
    k.room(1.4, .22, 3500); return k
def ending():
    k = Track(LEN + 5); k.wrap = False; ch = CH[:]; ch[30] = 'D'; ch[31] = 'D'
    for b, c in enumerate(ch):
        ns = NOTES[c]
        for e, i in enumerate([0, 2, 3, 4, 3, 2]): k.add(course(hz(ns[i]), 3, .4), b * BAR + e * E8 + hum(), .3 if e == 0 else .2, -.35)
        k.add(viol(hz(ns[0]), BAR * 1.05, attack=.2, vib=4, depth=.003, bright=.25, release=.3), b * BAR, .2, -.1)
        if b >= 16: k.add(viol(hz(ns[2]), BAR * 1.05, attack=.3, vib=5, bright=.25, release=.3), b * BAR, .13, .5); k.add(viol(hz(ns[3]), BAR * 1.05, attack=.3, vib=5, bright=.25, release=.3), b * BAR, .11, -.5)
        if b >= 8: k.add(drum(62, .2, .03), b * BAR, .3)
    for n, at, l in melody():
        if at >= 180: continue
        k.add(viol(hz(n), l * E8 * 1.03, attack=.09, bright=.45, release=.14), at * E8, .32, .2)
        if at >= 144: k.add(viol(hz(n) * 2, l * E8 * 1.03, attack=.1, bright=.3, release=.14), at * E8, .13, .35)
    k.add(viol(hz('F#4'), BAR, attack=.1, bright=.4, release=.2), 30 * BAR, .28, .2); k.add(viol(hz('D4'), BAR * 1.9, attack=.2, bright=.35, release=1.6), 31 * BAR, .32, .2)
    for j, n in enumerate(NOTES['D']): k.add(course(hz(n), 5, .4), LEN - .1 + j * .09, .3, -.2)
    k.b[-int(1.5 * SR):] *= np.linspace(1, 0, int(1.5 * SR))[:, None]; k.room(2.8, .4, 3000); return k
os.makedirs(OUT, exist_ok=True)
for f in [calm, suspicion, chase, ending]:
    if sys.argv[1:] and f.__name__ not in sys.argv[1:]: continue
    lib.rng = np.random.default_rng(7); x = f().b; x = hp(x.T, 32).T if f is not calm else x
    rms = np.sqrt((x ** 2).mean()); x = x * (.115 / rms); x = np.tanh(x * 1.1) / 1.1; pk = np.abs(x).max(); print(f.__name__, 'sec', len(x) / SR, 'peak', round(pk, 3))
    p = f'{OUT}/{f.__name__}.wav'
    with wave.open(p, 'wb') as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', p, '-map_metadata', '-1', '-ar', '32000', '-c:a', 'libvorbis', '-q:a', '1', p[:-3] + 'ogg'], check=True); os.remove(p)
