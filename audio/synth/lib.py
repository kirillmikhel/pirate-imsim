"""Small synthesis toolkit. Everything is mono float64 at SR unless said otherwise."""
import numpy as np
from scipy.signal import lfilter, butter, sosfilt, fftconvolve, resample_poly
SR = 44100
rng = np.random.default_rng(1720)

def t(d): return np.arange(int(d * SR)) / SR
def noise(d): return rng.standard_normal(int(d * SR))
def bp(x, lo, hi, order=2): return sosfilt(butter(order, [lo, min(hi, SR * .49)], 'band', fs=SR, output='sos'), x)
def lp(x, f, order=2): return sosfilt(butter(order, f, 'low', fs=SR, output='sos'), x)
def hp(x, f, order=2): return sosfilt(butter(order, f, 'high', fs=SR, output='sos'), x)
def exp(d, tau, attack=.002):
    a = t(d); return np.minimum(1, a / max(attack, 1e-5)) * np.exp(-a / tau)
def norm(x, peak=.9): return x / (np.abs(x).max() + 1e-9) * peak
def fade(x, a=.003, b=.02):
    x = x.copy(); n = int(a * SR); m = int(b * SR)
    if n: x[:n] *= np.linspace(0, 1, n)
    if m: x[-m:] *= np.linspace(1, 0, m)
    return x
def mix(d, *parts):
    """parts: (signal, start_seconds, gain)"""
    out = np.zeros(int(d * SR))
    for s, at, g in parts:
        i = int(at * SR); n = min(len(s), len(out) - i)
        if n > 0: out[i:i + n] += s[:n] * g
    return out
def reson(x, freqs, qs, gains):
    y = np.zeros_like(x)
    for f, q, g in zip(freqs, qs, gains):
        w = 2 * np.pi * f / SR; r = np.exp(-w / (2 * q))
        y += g * lfilter([1 - r], [1, -2 * r * np.cos(w), r * r], x)
    return y
def smooth_noise(d, rate, lo=0., hi=1.):
    n = max(4, int(d * rate) + 3); p = rng.random(n)
    x = np.linspace(0, n - 1.001, int(d * SR)); i = x.astype(int); f = x - i; f = f * f * (3 - 2 * f)
    return lo + (hi - lo) * (p[i] * (1 - f) + p[np.minimum(i + 1, n - 1)] * f)
def loopify(x, cross=1.5):
    """Equal power crossfade of the tail into the head, so it loops without a seam."""
    n = int(cross * SR); h = x[:-n].copy(); a = np.linspace(0, np.pi / 2, n)
    a = a if x.ndim == 1 else a[:, None]
    h[:n] = h[:n] * np.sin(a) + x[-n:] * np.cos(a); return h
def soft(x, k=1.5): return np.tanh(x * k) / np.tanh(k)
def tail(x, secs, wet=.25, bright=4000, extra=None):
    """Room or outdoor tail."""
    ir = noise(secs) * np.exp(-t(secs) / (secs / 5)); ir = lp(ir, bright); ir /= np.sqrt((ir ** 2).sum())
    y = np.concatenate([x, np.zeros(len(ir) - 1)]); y = y + wet * fftconvolve(x, ir); return y
def pluck(f, d, bright=.5, decay=.996, pos=.18):
    n = SR / f; N = int(n - .5 - 1e-6); fr = n - .5 - N
    ex = rng.uniform(-1, 1, N); ex = lp(np.tile(ex, 3), 1500 + 9000 * bright)[N:2 * N]
    k = max(1, int(N * pos)); ex = ex - np.roll(ex, k)
    x = np.zeros(int(d * SR)); x[:min(N, len(x))] = ex[:len(x)]
    b = np.convolve([.5, .5], [1 - fr, fr]) * decay
    a = np.zeros(N + 3); a[0] = 1; a[N:N + 3] -= b
    y = lfilter([1], a, x); return fade(y / (np.abs(y).max() + 1e-9), .001, .05)
def bowed(f, d, attack=.12, vib=5.2, depth=.006, bright=.6, release=.12):
    a = t(d); ph = 2 * np.pi * np.cumsum(f * (1 + depth * np.sin(2 * np.pi * vib * a + rng.random() * 6) * np.minimum(1, a / .5) + .0015 * smooth_noise(d, 6, -1, 1))) / SR
    y = np.zeros(len(a))
    for h in range(1, 40):
        if f * h > 9000: break
        y += np.sin(ph * h + h * .7) / h ** (1.9 - .8 * bright)
    y += .05 * bp(noise(d), 1500, 5500) * (.6 + .4 * np.sin(ph))
    y = .35 * y + reson(y, [290, 470, 720, 1250, 2700], [6, 7, 6, 5, 4], [1.3, 1.1, .8, .7, .5])
    e = np.minimum(1, a / attack) * np.minimum(1, np.maximum(0, (d - a)) / release)
    y = y * e * (.9 + .1 * smooth_noise(d, 4)); return y / (np.abs(y).max() + 1e-9)
