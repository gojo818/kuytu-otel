"""KUYTU OTEL ses üreticisi: bütün sesler sıfırdan sentezlenir (örnek/sample yok).
Kullanım: python3 tools/gen_audio.py   (numpy, scipy, ffmpeg gerekir)"""
import os, subprocess, sys
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, fftconvolve
SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
R = np.random.default_rng(1313)
t_ = lambda d: np.arange(int(d * SR)) / SR
noise = lambda d: R.uniform(-1, 1, int(d * SR))
def filt(x, lo=None, hi=None, o=2):
    if lo and hi: s = butter(o, [lo, hi], "band", fs=SR, output="sos")
    elif lo: s = butter(o, lo, "high", fs=SR, output="sos")
    else: s = butter(o, hi, "low", fs=SR, output="sos")
    return sosfilt(s, x)
def env(n, a, d, c=4.0):
    t = np.arange(n) / SR
    return np.clip(t / max(a, 1e-4), 0, 1) * np.exp(-np.clip(t - a, 0, None) * c / d)
def osc(f, d=None, kind="sin"):
    if np.isscalar(f): f = np.full(int(d * SR), float(f))
    p = np.cumsum(f) / SR
    if kind == "saw": return 2 * (p % 1) - 1
    if kind == "sq": return np.sign(np.sin(2 * np.pi * p))
    return np.sin(2 * np.pi * p)
def reverb(x, d=1.4, mix=.3, tail=True):
    ir = filt(noise(d), hi=2600) * np.exp(-t_(d) * 5 / d); ir /= np.sqrt(np.sum(ir**2))
    w = fftconvolve(x, ir)
    y = np.zeros(len(w)); y[:len(x)] = x * (1 - mix); y += w * mix
    return y if tail else y[:len(x)]
def crush(x, bits=7, hold=2):
    x = x / (np.max(np.abs(x)) + 1e-9)
    y = np.repeat(x[::hold], hold)[:len(x)]
    return np.round(y * 2**(bits - 1)) / 2**(bits - 1)
def loop(x, f=1.0):
    n = int(f * SR); k = np.linspace(0, 1, n); y = x[:-n].copy()
    y[:n] = x[:n] * np.sqrt(k) + x[-n:] * np.sqrt(1 - k); return y
def wob(d, rate, lo, hi):
    n = int(d * rate) + 3; pts = R.uniform(lo, hi, n)
    return np.interp(np.linspace(0, n - 1, int(d * SR)), np.arange(n), pts)
def lay(d, parts):
    y = np.zeros(int(d * SR))
    for at, x in parts:
        i = int(at * SR); m = min(len(x), len(y) - i)
        if m > 0: y[i:i+m] += x[:m]
    return y
def voice(f, d, formants, rough=.4):
    """Glottal kaynak + formant: canavar sesi"""
    src = osc(f, kind="saw") + rough * filt(noise(d), hi=3000)[:len(f)] * (1 + osc(f * .5))
    return np.tanh(3 * sum(filt(src, a * .8, a * 1.25) * g for a, g in formants))
S = {}
for i in range(4):
    d = .22; x = filt(noise(d), 200, 1100 + 250 * i) * env(int(d*SR), .004, .09) + .8 * osc(np.linspace(110, 55, int(d*SR))) * env(int(d*SR), .003, .07)
    S[f"step{i+1}"] = (crush(x), .5)
for i in range(2):
    d = .6; x = osc(np.linspace(75, 28, int(d*SR))) * env(int(d*SR), .005, .3) + .5 * filt(noise(d), 90, 500) * env(int(d*SR), .01, .2) + .2*filt(noise(d), 1500, 4000)*env(int(d*SR), .05, .15)
    S[f"mstep{i+1}"] = (reverb(np.tanh(2 * x), .9, .3), .9)
def thump(f, d=.25): return osc(np.linspace(f, f * .5, int(d*SR))) * env(int(d*SR), .008, .14)
S["heart"] = (lay(.75, [(0, thump(70)), (.2, .7 * thump(60))]), .95)
d = 6; br = np.zeros(int(d*SR))
for k in range(3):
    for off, ln, lo, hi in [(0, .8, 300, 1300), (.95, .95, 180, 800)]:
        n = int(ln*SR); e = np.sin(np.linspace(0, np.pi, n))**1.5
        f = wob(ln, 14, 38, 52)[:n]
        br = br + lay(d, [(k * 2 + off, e * (filt(noise(ln), lo, hi) + .5 * voice(f, ln, [(240, 1), (620, .5)])))])
S["breath"] = (crush(br, 8), .6)
d = 1.9; n = int(d*SR); f = np.linspace(95, 48, n) * (1 + .12 * osc(23, d)) * wob(d, 20, .9, 1.1)[:n]
S["growl"] = (reverb(crush(voice(f, d, [(220, 1), (540, .8), (1100, .4)]) * env(n, .15, 1.6), 7), 1.5, .3), .85)
d = 2.0; n = int(d*SR); u = np.linspace(0, 1, n); f = (260 + 700 * np.sin(np.pi * u**.6)) * wob(d, 34, .85, 1.15)[:n]
x = voice(f, d, [(800, 1), (1700, .9), (3100, .6)], .9) + .5 * voice(f * .5, d, [(400, 1), (900, .6)])
S["scream"] = (reverb(crush(x * np.minimum(1, u * 14) * np.minimum(1, (1 - u) * 4), 6), 2.0, .35), .95)
d = 1.5; n = int(d*SR); u = np.linspace(0, 1, n)
x = sum(osc(b * wob(d, 45, .93, 1.07)[:n], kind="saw") for b in (311, 466, 739, 1108, 1760)) + 2.5 * filt(noise(d), 900, 6000)
x += 3 * osc(np.linspace(140, 35, n)) + 2 * voice(np.linspace(900, 300, n), d, [(900, 1), (2300, 1)], 1)
S["jumpscare"] = (np.tanh(crush(x, 6) * 4) * np.minimum(1, (1 - u) * 3), 1.0)
def tones(ns, kind="sq", dec=.25, gap=.08, d=.8): return lay(d, [(i * gap, .5 * osc(f, dec * 1.6, kind) * env(int(dec*1.6*SR), .004, dec)) for i, f in enumerate(ns)])
S["ui"] = (crush(filt(tones([240, 180], dec=.05, gap=.03, d=.14), hi=2500), 6, 3), .35)
S["click"] = (lay(.1, [(0, filt(noise(.03), 1500) * env(int(.03*SR), .001, .012)), (.035, .6 * filt(noise(.04), 900) * env(int(.04*SR), .001, .015))]), .5)
def metal(d, base, q=(1, 1.47, 2.09, 2.56, 3.9), dec=.7):
    n = int(d*SR); return sum(osc(base * r, d) * env(n, .002, dec / (i * .6 + 1)) / (i + 1) for i, r in enumerate(q))
S["locker"] = (reverb(lay(.8, [(0, .4 * filt(osc(wob(.35, 25, 380, 720), kind="saw"), 500, 2500) * np.sin(np.linspace(0, np.pi, len(wob(.35, 25, 0, 1))))), (.33, metal(.45, 130, dec=.25) + filt(noise(.45), hi=700) * env(int(.45*SR), .002, .1))]), .7, .2), .65)
def bend(a, b, d): return np.linspace(a, b, int(d*SR))
S["hit"] = (reverb(np.tanh(3 * (osc(np.linspace(120, 30, int(.5*SR))) * env(int(.5*SR), .003, .25) + filt(noise(.5), 200, 2500) * env(int(.5*SR), .002, .12))), .8, .25), .95)
S["drip"] = (reverb(osc(np.linspace(900, 1700, int(.07*SR))) * env(int(.07*SR), .003, .04), 1.8, .6), .35)
d = 1.6; n = int(d*SR); S["creak"] = (reverb(filt(osc(wob(d, 11, 90, 260)[:n], kind="saw"), 300, 1500) * np.sin(np.linspace(0, np.pi, n))**2 * wob(d, 18, .2, 1)[:n], 2.2, .5), .4)
d = 4; w = np.zeros(int(d*SR))
for k in range(16):
    ln = R.uniform(.08, .28); n = int(ln*SR); a = R.choice([500, 900, 1500, 2300])
    w += lay(d, [(R.uniform(0, 3.4), filt(noise(ln), a, a * 1.8) * np.sin(np.linspace(0, np.pi, n)))])
S["whisper"] = (reverb(w, 2.5, .5), .5)
S["win"] = (reverb(filt(lay(4, [(i * .32, .5 * osc(f, 1.6, "saw") * env(int(1.6*SR), .02, 1.2)) for i, f in enumerate([220, 262, 330, 440, 523, 659, 880])]), hi=2200), 2.5, .4), .6)
S["lose"] = (reverb(filt(lay(5, [(i * .75, osc(f, 2.4, "saw") * env(int(2.4*SR), .05, 2) + osc(f * 1.06, 2.4, "saw") * env(int(2.4*SR), .05, 2)) for i, f in enumerate([165, 139, 117, 82])]), hi=900), 2.5, .4), .75)
# --- otel ---
d = 2.0; x = sum(osc(f, d) * env(int(d*SR), .001, 1.2) for f in (1180, 1490, 2650)) * 0
for k in range(40): x += lay(d, [(k * .05, (osc(1240, .3) + .8 * osc(1555, .3) + .3 * osc(3400, .3)) * env(int(.3*SR), .001, .12))]) * (1 if k * .05 < 1.5 else 0)
S["ring"] = (reverb(crush(x, 8), .6, .2), .7)
S["dialtick"] = (filt(noise(.03), 800, 5000) * env(int(.03*SR), .001, .01), .35)
S["handset"] = (reverb(lay(.35, [(0, filt(noise(.08), 300, 2500) * env(int(.08*SR), .001, .03)), (.09, metal(.2, 820, dec=.06))]), .3, .15), .5)
S["beep"] = (osc(980, .09) * env(int(.09*SR), .003, .2), .3)
S["ding"] = (reverb(lay(1.6, [(0, metal(1.2, 660, (1, 2.01, 3.02), .9)), (.35, metal(1.2, 523, (1, 2.01, 3.02), .9))]), 1.2, .3), .5)
S["stamp"] = (lay(.25, [(0, thump(140, .2)), (0, filt(noise(.06), 300, 2000) * env(int(.06*SR), .001, .02))]), .7)
d = 1.1; n = int(d*SR); S["flash"] = (lay(1.6, [(0, 1.5 * filt(noise(.12), 1200) * env(int(.12*SR), .001, .04)), (.1, .3 * osc(np.linspace(1800, 9000, n)) * env(n, .1, .9))]), .6)
S["doorslam"] = (reverb(np.tanh(2 * lay(.6, [(0, .3 * filt(osc(wob(.22, 25, 180, 420), kind="saw"), 200, 1800)), (.2, 1.6 * thump(95, .4)), (.2, filt(noise(.3), 100, 1500) * env(int(.3*SR), .001, .08))])), 1.0, .25), .9)
S["knock"] = (reverb(lay(1.2, [(i * .28, thump(170, .2) + .5 * filt(noise(.2), 300, 1500) * env(int(.2*SR), .001, .03)) for i in range(3)]), 1.2, .35), .7)
S["bang"] = (reverb(np.tanh(3 * lay(1.6, [(t, 1.4 * thump(80, .4) + filt(noise(.4), 100, 1200) * env(int(.4*SR), .001, .1)) for t in (0, .3, .52, 1.0)])), 1.4, .3), .95)
S["static"] = (filt(noise(.35), 700, 6000) * env(int(.35*SR), .005, .3), .4)
d = 1.8; n = int(d*SR); S["powerdown"] = (reverb(filt(osc(np.linspace(220, 22, n), kind="saw"), hi=1500) * env(n, .01, 1.6), 1.5, .3), .8)
VOW = {"a": [(730, 1), (1090, .6), (2440, .25)], "e": [(500, 1), (1800, .5), (2500, .3)], "i": [(290, 1), (2200, .4), (3000, .3)], "o": [(480, 1), (850, .6), (2400, .15)], "u": [(320, 1), (800, .4), (2300, .1)]}
def speak(base, syl, dist=0.):
    out = []; at = 0.
    for i, v in enumerate(syl):
        ln = R.uniform(.13, .22); n = int(ln*SR); f = base * np.linspace(1.08, .92, n) * (1 - .03 * i) * (1 + dist * osc(31, ln)[:n])
        out.append((at, np.tanh(1.2 * sum(filt(osc(f, kind="saw") + .08 * noise(ln)[:n], a * .85, a * 1.18) * g for a, g in VOW[v])) * np.sin(np.linspace(0, np.pi, n))**.6))
        out.append((at, .12 * filt(noise(.04), 2000, 6000) * env(int(.04*SR), .002, .02))); at += ln * .92
    return lay(at + .2, out)
for i, (b, w) in enumerate([(118, "eiaouei"), (185, "aeiaoea"), (92, "oauieao")]): S[f"voice{i+1}"] = (crush(speak(b, w), 8), .55)
v = speak(70, "aouoiaeo", .5); S["voice_m"] = (reverb(crush(v + .7 * np.interp(np.arange(len(v)) * .5, np.arange(len(v)), v) + .4 * v[::-1], 6), 1.2, .3), .65)
# --- döngüler ---
L = {}
d = 25; n = int(d*SR)
x = sum(osc(b * wob(d, .6, .985, 1.015)[:n], kind="saw") * wob(d, .35, 0, 1)[:n] for b in (41, 55, 61.7, 82.4, 87.3))
x = filt(x, hi=260) * 1.4 + filt(noise(d), 90, 340) * wob(d, .5, .1, .9)[:n] * 1.3 + .05 * filt(noise(d), 2500, 5000) * wob(d, .8, 0, 1)[:n]
x += .12 * sum(osc(b, d) * wob(d, .4, 0, 1)[:n]**3 for b in (623, 659, 932))
L["ambience"] = (loop(reverb(x, 2, .35, False), 3), .6)
bpm = 150; b = 60 / bpm; bars = 8; d = bars * 4 * b; n = int(d*SR); parts = []
for i in range(bars * 8):
    at = i * b / 2; root = [55, 55, 58.3, 51.9][(i // 16) % 4]; ln = b * .45; m = int(ln*SR)
    parts.append((at, .7 * filt(osc(root * (2 if i % 8 in (3, 6) else 1), ln, "saw"), hi=700) * env(m, .004, .25)))
    if i % 2 == 0: parts.append((at, 1.5 * thump(110, .2)))
    if i % 4 == 2: parts.append((at, .8 * filt(noise(.2), 500, 5000) * env(int(.2*SR), .002, .1)))
    if i % 8 == 7: parts.append((at, .5 * metal(.3, 420, dec=.2)))
x = lay(d, parts) + .1 * filt(sum(osc(f * wob(d, 7, .98, 1.02)[:n], kind="saw") for f in (466, 494, 698)), 400, 3000) * (.5 + .5 * np.sin(2 * np.pi * t_(d)[:n] / (8 * b)))
L["chase"] = (crush(np.tanh(1.3 * x), 8), .7)
ln = 2.0; seq = [220, 262, 330, 311, 220, 262, 349, 330, 175, 220, 262, 247, 165, 208, 247, 233]; d = len(seq) * 1.0; tl = d + 4; parts = []
for i, f in enumerate(seq):
    det = 1 + R.uniform(-.006, .006)
    parts.append((i * 1.0, (osc(f * det, 3) + .4 * osc(f * 2.01 * det, 3) + .15 * osc(f * 5.4, 3) * env(3*SR, .001, .15)) * env(3*SR, .004, 1.8)))
    if i % 4 == 0: parts.append((i * 1.0, .5 * filt(osc(f / 4, 4.5, "saw"), hi=300) * np.sin(np.linspace(0, np.pi, int(4.5*SR)))))
x = reverb(lay(tl, parts), 2.5, .45, False); m = int(d*SR); y = x[:m].copy(); y[:len(x)-m] += x[m:]
L["menu"] = (crush(y + .02 * filt(noise(d), 1500, 4000), 9), .55)
d = 5; n = int(d*SR); x = np.tanh(sum(osc(50 * k, d, "saw") / k for k in (1, 2, 3)) * (1 + .3 * osc(12.5, d))) + .4 * filt(noise(d), 200, 1500)
L["generator"] = (loop(filt(x, hi=1200), .5), .6)
d = 3; L["buzz"] = (filt(osc(100, d, "saw") + .4 * osc(200, d, "sq"), 150, 2500), .22)
def write(it):
    k, (x, g) = it; x = np.nan_to_num(x); x = x / (np.max(np.abs(x)) + 1e-9) * g
    if k not in L: x[-200:] *= np.linspace(1, 0, 200)
    w = os.path.join(OUT, k + ".tmp.wav"); wavfile.write(w, SR, (x * 32767).astype(np.int16))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-c:a", "libvorbis", "-q:a", "3", os.path.join(OUT, k + ".ogg")], check=True); os.remove(w)
    return k, round(len(x) / SR, 2), round(float(np.sqrt(np.mean(x**2))), 3)
with ThreadPoolExecutor(4) as ex:
    for r in ex.map(write, {**S, **L}.items()): print(*r)
