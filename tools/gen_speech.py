"""Konuşmaları sentezler: lang/lines.json -> audio/vo/{tr,en}/*.ogg
Gerekenler: sherpa-onnx, ffmpeg; MODELS = Piper ses modellerinin klasörü. Kullanılan modellerin ses verisi CC0 / kamu malıdır:
  tr: fettah, fahrettin   en: norman, joe, john, bryce, kristin, ljspeech"""
import json, os, subprocess, sys, glob
import numpy as np, sherpa_onnx
from concurrent.futures import ProcessPoolExecutor
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, fftconvolve
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); M = os.environ["MODELS"]; SR = 22050
L = json.load(open(R + "/lang/lines.json"))
# karakter: (ses, perde, hız)
V = {"tr": [("fahrettin", 1, 1.05), ("fettah", 1.07, 1.05), ("fettah", 1.3, .84), ("fahrettin", .86, .95), ("fettah", 1.2, 1.1), ("fettah", 1.1, 1), ("fahrettin", .95, .92), ("fettah", 1.2, .9), ("fahrettin", .78, .85), ("fettah", 1.4, .92), ("fettah", .93, 1), ("fettah", .82, .88), ("fahrettin", 1.05, .9)],
     "en": [("norman", 1.03, 1.05), ("joe", 1.05, 1.08), ("kristin", .95, .84), ("john", .86, .95), ("bryce", 1.18, 1.1), ("joe", 1.1, 1), ("john", .97, .84), ("ljspeech", .97, .9), ("norman", .8, .85), ("kristin", 1.06, .92), ("bryce", .93, 1), ("norman", .92, .84), ("joe", .97, .92)]}
def tts(name, cache={}):
    if name not in cache:
        d = glob.glob(f"{M}/{name}/*/" if name in ("fettah", "fahrettin") else f"{M}/en_{name}-medium/*/")[0]; o = glob.glob(d + "*.onnx")[0]
        cache[name] = sherpa_onnx.OfflineTts(sherpa_onnx.OfflineTtsConfig(model=sherpa_onnx.OfflineTtsModelConfig(vits=sherpa_onnx.OfflineTtsVitsModelConfig(model=o, tokens=d + "tokens.txt", data_dir=d + "espeak-ng-data"), num_threads=1)))
    return cache[name]
def speak(txt, name, pitch, speed):
    a = tts(name).generate(txt, sid=0, speed=speed / pitch); x = np.array(a.samples)
    if a.sample_rate != SR: x = np.interp(np.arange(0, len(x) - 1, a.sample_rate / SR), np.arange(len(x)), x)
    return np.interp(np.arange(0, len(x) - 1, pitch), np.arange(len(x)), x)  # perde + ses yolu birlikte
def filt(x, lo, hi): return sosfilt(butter(2, [lo, hi], "band", fs=SR, output="sos"), x)
def rev(x, d, m, g=np.random.default_rng(5)):
    n = int(d * SR); ir = g.normal(size=n) * np.exp(-np.arange(n) * 6 / n); ir = filt(ir, 150, 3500); ir /= np.sqrt((ir ** 2).sum()); w = fftconvolve(x, ir); y = w * m; y[:len(x)] += x * (1 - m); return y
def res(x, k): return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)
def demon(x, a0=0.):
    """a0'dan sonra ses çatallaşıp derinleşir"""
    n = len(x); t = np.arange(n) / SR; lo = res(x, .72); lo2 = res(x, .55); y = x.copy(); k = np.clip((np.arange(n) / n - a0) * 6, 0, 1)
    b = np.zeros(max(len(lo), n)); b[:n] += y * (1 - .55 * k); m = len(lo); kk = np.interp(np.linspace(0, 1, m), np.linspace(0, 1, n), k); b[:m] += lo * 1.1 * kk; q = min(len(lo2), len(b)); b[:q] += .6 * lo2[:q] * np.interp(np.linspace(0, 1, q), np.linspace(0, 1, n), k)
    b *= 1 + .5 * np.interp(np.arange(len(b)), np.arange(n), k) * np.sin(2 * np.pi * 37 * np.arange(len(b)) / SR); return rev(np.tanh(2.2 * b / (np.abs(b).max() + 1e-9)), .9, .25)
def job(a):
    lang, k = a; txt = L[k][0 if lang == "tr" else 1]
    if k[0] == "c": c = int(k[1:].split("_")[0])
    elif k.startswith("op"): c = 12
    else: c = {"burst_m": 0, "burst_f": 9}.get(k, 8)
    n, p, s = V[lang][c]; x = speak(txt, n, p, s * (1.15 if k.startswith("burst") or k == "op_fear" else 1))
    if c == 2: x = x * (1 + .22 * np.sin(2 * np.pi * 6 * np.arange(len(x)) / SR))
    if c == 8 and k[0] == "c": x = filt(x, 180, 2200) * 1.4
    if k.endswith("_bad"): x = demon(x, .28)
    elif k.startswith("burst") : x = demon(x, .45)
    elif k[0] == "m": x = demon(x, 0.); x = rev(x, 1.6, .4)
    elif k == "op_sick": x = demon(x, .7)
    else: x = rev(filt(x, 90, 8000), .5, .12)
    x = x / np.abs(x).max(); x = np.tanh(1.6 * x) / np.tanh(1.6) * .9; x[-300:] *= np.linspace(1, 0, 300)
    o = f"{R}/audio/vo/{lang}/{k}"; wavfile.write(o + ".wav", SR, (x * 32767).astype(np.int16)); subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", o + ".wav", "-c:a", "libvorbis", "-q:a", "2", o + ".ogg"], check=True); os.remove(o + ".wav"); return k, len(x) / SR
if __name__ == "__main__":
    J = [(l, k) for l in ("tr", "en") for k in L]
    with ProcessPoolExecutor(4) as ex: D = list(ex.map(job, J, chunksize=8))
    print(len(D), "ses, toplam %.0f sn, en uzun %.1f" % (sum(d for _, d in D), max(d for _, d in D)))
