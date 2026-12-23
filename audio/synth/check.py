"""Listens by numbers: peak, loudness, onset, spectral centre, loop seam, clipping. Run: python3 audio/synth/check.py"""
import subprocess, sys, glob, os, numpy as np
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
def load(p):
    r = subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', p, '-ac', '1', '-ar', '44100', '-f', 'f32le', '-'], capture_output=True).stdout
    return np.frombuffer(r, 'f4')
bad = 0
for d in sys.argv[1:] or ['sfx', 'loops', 'music']:
    print(f'-- {d}\n{"name":18} sec  peak  rmsDB  95%dB onset centroid <200Hz >4kHz')
    for p in sorted(glob.glob(f'{R}/{d}/*.ogg')):
        x = load(p); n = os.path.basename(p)[:-4]; S = np.abs(np.fft.rfft(x)) ** 2; f = np.fft.rfftfreq(len(x), 1 / 44100); T = S.sum() + 1e-12
        w = 1024; e = np.sqrt(np.convolve(x ** 2, np.ones(w) / w, 'same')); db = lambda v: 20 * np.log10(v + 1e-9)
        on = np.argmax(np.abs(x) > .1 * np.abs(x).max()) / 44100; clip = int((np.abs(x) > .999).sum()); seam = ''
        if d == 'loops': seam = f'seam {db(np.sqrt((x[-2000:]**2).mean())) - db(np.sqrt((x[:2000]**2).mean())):+.1f}dB jump {abs(x[0]-x[-1]):.3f}'
        flag = ' CLIP%d' % clip if clip > 20 else ''; flag += ' DC' if abs(x.mean()) > .01 else ''; bad += bool(flag)
        print(f'{n:18} {len(x)/44100:4.1f} {np.abs(x).max():5.2f} {db(np.sqrt((x**2).mean())):6.1f} {db(np.percentile(e,95)):6.1f} {on:5.2f} {(S*f).sum()/T:7.0f} {S[f<200].sum()/T:6.2f} {S[f>4000].sum()/T:6.2f}{flag} {seam}')
print('problems:', bad)
