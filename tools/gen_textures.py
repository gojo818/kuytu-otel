"""KUYTU piksel doku üreticisi (numpy + pillow)."""
import os
import numpy as np
from PIL import Image, ImageDraw
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures")
R = np.random.default_rng(7)
def fbm(n=64, octs=(4, 8, 16, 32)):
    o = np.zeros((n, n))
    for i, k in enumerate(octs):
        g = R.uniform(0, 1, (k, k)); g = np.pad(g, (0, 1), "wrap")
        x = np.arange(n) * k / n; a = x.astype(int); f = x - a
        r = g[a] * (1 - f)[:, None] + g[a + 1] * f[:, None]
        o += (r[:, a] * (1 - f) + r[:, a + 1] * f) / 2**i
    return (o - o.min()) / (o.max() - o.min())
def ramp(v, cols):
    c = np.array(cols, float); v = v + (R.uniform(0, 1, v.shape) - .5) * .12
    return c[np.clip((v * len(c)).astype(int), 0, len(c) - 1)]
def save(n, a): Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(f"{OUT}/{n}.png")
con = [(58, 60, 58), (76, 78, 74), (92, 93, 87), (108, 108, 100), (122, 121, 111)]
def rust(a, n=6):
    for _ in range(n):
        x = R.integers(0, 64); l = R.integers(10, 40); y = R.integers(0, 24)
        for j in range(l):
            a[(y + j) % 64, x] = a[(y + j) % 64, x] * .55 + np.array((96, 48, 22)) * .45 * (1 - j / l / 2)
    return a
Y, X = np.mgrid[0:64, 0:64]
# duvar kâğıdı (damask) - gri tonlu, oda rengiyle boyanır
v = fbm()[..., None] * 22
a = np.full((64, 64, 3), 176.) + v
for cx, cy in ((16, 16), (48, 48)):
    dx, dy = np.abs(X - cx), np.abs(Y - cy); q = dx * 1.5 + dy
    m = (q < 14) & (q > 10) | (q < 5) | ((dx < 2) & (dy < 19)) | ((np.abs(dx - 7) < 2) & (np.abs(dy - 10) < 3))
    a[m] -= 38
a[:, ::32] -= 24; a[:, 1::32] += 14
save("wallpaper", rust(a, 3))
# ahşap
g = np.zeros((64, 64))
for x in range(64): g[:, x] = R.uniform(0, .25)
g = g + .45 * fbm()[:, :] + .22 * np.sin(X * .9 + 3 * np.sin(Y * .09)) ** 2
wood = [(52, 30, 18), (70, 41, 24), (88, 54, 31), (106, 67, 39)]
a = ramp(g / g.max(), wood); save("wood", a)
b = a.copy()
for y in (0, 63): b[y] *= .4
b[:, 0] *= .4; b[:, 63] *= .4
for (y0, y1) in ((6, 28), (34, 58)):
    b[y0:y1, 8:56] *= .8; b[y0, 8:56] *= .45; b[y0:y1, 8] *= .45; b[y1 - 1, 8:56] *= 1.6; b[y0:y1, 55] *= 1.6
    b[y0+3, 12:52] *= 1.4; b[y1-4, 12:52] *= .5
save("panel", b)
# halı
a = np.zeros((64, 64, 3)); a[:] = (112, 26, 30); u, w = (X + Y) % 32, (X - Y) % 32
a[(u < 2) | (w < 2)] = (176, 128, 56); a[(np.abs(u - 16) < 4) & (np.abs(w - 16) < 4)] = (188, 142, 66); a[(np.abs(u - 16) < 2) & (np.abs(w - 16) < 2)] = (70, 14, 20)
save("carpet", a * (.75 + .35 * fbm()[..., None]))
# mermer damalı
a = np.where(((X // 32 + Y // 32) % 2)[..., None] > 0, np.array((168, 162, 150.)), np.array((44, 42, 46.))); f = fbm(); a = a * (.8 + .3 * f[..., None]); a[np.abs(f - .5) < .015] *= 1.25; a[::32] *= .5; a[:, ::32] *= .5
save("marble", a)
save("plaster", rust(ramp(fbm(), [(120, 114, 102), (140, 134, 120), (156, 150, 134), (168, 162, 146)]), 5))
a = ramp(fbm(), [(104, 122, 112), (124, 142, 130), (140, 156, 142), (152, 166, 150)])
for i in range(0, 64, 8): a[i] = (44, 50, 46); a[:, i] = (44, 50, 46)
save("tile", rust(a, 10))
save("cloth", (ramp(fbm(), [(168,)*3, (188,)*3, (206,)*3, (222,)*3]) * (.92 + .08 * ((X + Y) % 4 < 2))[..., None]))
save("skin", ramp(fbm(), [(206, 200, 198), (222, 216, 212), (236, 232, 228), (248, 246, 244)]))
save("flesh", rust(ramp(fbm(), [(84, 78, 80), (112, 104, 102), (138, 130, 124), (160, 152, 142)]), 16))
a = ramp(fbm(), [(60, 62, 66), (74, 77, 82), (90, 93, 98)]); a[::32] *= .6; save("metal", rust(a, 6))
save("brass", ramp(np.clip(.5 + .35 * np.sin(Y * .4) + .2 * (fbm() - .5), 0, .99), [(108, 76, 28), (150, 110, 44), (188, 146, 66), (222, 186, 104)]))
def face(op):
    im = Image.new("RGB", (32, 32), (214, 206, 188)); d = ImageDraw.Draw(im)
    px = np.array(im, float) * ramp(fbm(64), [(200,)*3, (225,)*3, (255,)*3])[:32, :32] / 255; im = Image.fromarray(px.astype(np.uint8)); d = ImageDraw.Draw(im)
    for x in (4, 19): d.ellipse((x, 6, x + 8, 15), fill=(8, 4, 6)); d.point((x + 4, 11), fill=(255, 40, 20)); d.point((x + 5, 11), fill=(255, 120, 60))
    for x, l in ((6, 8), (9, 5), (22, 10), (25, 4)): d.line((x, 15, x, 15 + l), fill=(30, 10, 12))
    d.rectangle((15, 15, 16, 18), fill=(60, 40, 36))
    if op:
        d.ellipse((5, 17, 26, 31), fill=(24, 2, 4))
        for x in range(7, 26, 3): d.polygon([(x, 18 + abs(x - 16) // 4), (x + 2, 18 + abs(x - 16) // 4), (x + 1, 23)], fill=(236, 226, 190)); d.polygon([(x, 30 - abs(x - 16) // 4), (x + 2, 30 - abs(x - 16) // 4), (x + 1, 26)], fill=(220, 206, 170))
    else:
        d.arc((5, 14, 26, 28), 15, 165, fill=(20, 4, 6), width=2)
        for x in range(8, 25, 3): d.line((x, 24 - abs(x - 16) // 4, x, 28 - abs(x - 16) // 4), fill=(20, 4, 6))
    return im
ic = Image.new("RGB", (48, 48), (12, 10, 18)); d = ImageDraw.Draw(ic)
for r, c in ((23, (26, 18, 34)), (18, (44, 24, 40)), (14, (74, 28, 36))): d.ellipse((24 - r, 24 - r, 24 + r, 24 + r), fill=c)
d.ellipse((7, 4, 40, 44), fill=(10, 8, 12)); ic.paste(face(1), (8, 9)); ic.resize((432, 432), 0).save(f"{OUT}/icon.png")
Image.fromarray(np.zeros((432, 432, 4), np.uint8) + np.array((20, 12, 24, 255), np.uint8)).save(f"{OUT}/icon_bg.png")
fg = Image.new("RGBA", (432, 432)); fg.paste(ic.crop((7, 5, 41, 45)).resize((238, 280), 0), (97, 76)); fg.save(f"{OUT}/icon_fg.png")
