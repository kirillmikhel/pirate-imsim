"""Tileable cloth texture: RG = normal of folds and weave, B = tone. Run: python3 tools/characters/textures.py"""
import os, zlib, struct
import numpy as np
N = 256; rng = np.random.default_rng(4)
def noise(fu, fv, su, sv):      # band-passed periodic noise; fu, fv: cycles per tile, su, sv: spread
    F = np.fft.fft2(rng.standard_normal((N, N))); v, u = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N, indexing="ij")
    x = np.real(np.fft.ifft2(F * np.exp(-((np.abs(u) - fu) / su) ** 2 - ((np.abs(v) - fv) / sv) ** 2))); return x / x.std()
folds = 1 - np.abs(noise(3.0, .6, 1.4, .9)) * .8; wr = 1 - np.abs(noise(4, 5, 2.5, 2.5)) * .7
u = np.arange(N); weave = np.sin(2 * np.pi * u * 64 / N)[None, :] * .5 + np.sin(2 * np.pi * u * 64 / N)[:, None] * .5
h = folds * 1.0 + wr * .42 + noise(20, 20, 10, 10) * .035 + weave * .02
gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)); gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)); k = 2.2
nx, ny, nz = -gx * k, -gy * k, np.ones_like(h); L = np.sqrt(nx**2 + ny**2 + 1)
tone = np.clip(.5 + .10 * (h - h.mean()) / h.std() + .05 * noise(2, 2, 2, 2) + .03 * noise(40, 40, 20, 20), 0, 1)
img = np.stack([nx / L * .5 + .5, ny / L * .5 + .5, tone], 2)
raw = b"".join(b"\0" + r.tobytes() for r in (np.clip(img, 0, 1) * 255).astype(np.uint8))
def ch(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/characters/cloth.png")
open(out, "wb").write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 2, 0, 0, 0)) + ch(b"IDAT", zlib.compress(raw, 9)) + ch(b"IEND", b""))
