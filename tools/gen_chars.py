"""DON'T LET THEM UP karakter üreticisi: 64 piksel genişliğinde, ışık/gölge hesaplı piksel çizimler.
Her gövde parçası hacimli (yükseklik + yüzey yönü) çizilir, sonra az renge indirgenir.
Kullanım: python3 tools/gen_chars.py [önizleme.png]   (numpy, pillow gerekir)"""
import os, sys, math
import numpy as np
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "chars")
W, H = 64, 136
NONE, EYES, ARM, NOITEM, MIRROR, COLOR, NECK, SMILE, LEGS = range(9)
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
C = lambda s: np.array([int(s[i:i+2], 16) for i in (0, 2, 4)]) / 255.0
def h2(a, b): return np.modf(np.abs(np.sin(a * 12.9898 + b * 78.233) * 43758.5453))[0]
def vnoise(x, y, s):
    xi, yi = np.floor(x), np.floor(y); fx, fy = x - xi, y - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    g = lambda a, b: h2(xi + a + s, yi + b + s * 3)
    return (g(0, 0) * (1 - fx) + g(1, 0) * fx) * (1 - fy) + (g(0, 1) * (1 - fx) + g(1, 1) * fx) * fy

class Cv:
    def __init__(s, w=W, h=H):
        s.w, s.h = w, h
        s.Y, s.X = np.mgrid[0:h, 0:w].astype(float); s.X += .5; s.Y += .5
        s.z = np.full((h, w), -1e9); s.n = np.zeros((h, w, 3)); s.c = np.zeros((h, w, 3)); s.g = np.zeros((h, w)); s.gl = np.zeros((h, w))
    def put(s, m, z, n, c, gloss=0., glow=0.):
        m = m & (z > s.z); s.z[m] = z[m]
        for i in range(3): s.n[..., i][m] = n[i][m] if np.ndim(n[i]) else n[i]
        s.c[m] = c[m] if np.ndim(c) == 3 else c
        s.g[m] = gloss; s.gl[m] = glow
    def cap(s, x0, y0, x1, y1, r0, r1, z, c, gloss=0., glow=0., tex=0.):
        dx, dy = x1 - x0, y1 - y0; L = dx * dx + dy * dy + 1e-6
        t = np.clip(((s.X - x0) * dx + (s.Y - y0) * dy) / L, 0, 1); r = r0 + (r1 - r0) * t
        ax, ay = s.X - (x0 + dx * t), s.Y - (y0 + dy * t); d2 = ax * ax + ay * ay
        m = d2 < r * r; hh = np.sqrt(np.maximum(r * r - d2, 0))
        cc = c
        if tex: cc = np.clip(np.broadcast_to(c, s.c.shape) * (1 - tex * vnoise(s.X * .45, s.Y * .45, 7))[..., None], 0, 1)
        s.put(m, z + hh, (ax / r, ay / r, hh / r), cc, gloss, glow)
    def path(s, pts, r0, r1, z, c, **k):
        n = len(pts) - 1
        for i in range(n): s.cap(*pts[i], *pts[i + 1], r0 + (r1 - r0) * i / n, r0 + (r1 - r0) * (i + 1) / n, z, c, **k)
    def ell(s, x, y, rx, ry, z, c, a=0., dz=None, gloss=0., glow=0., pat=None):
        ca, sa = math.cos(a), math.sin(a); X, Y = s.X - x, s.Y - y
        u, v = (X * ca + Y * sa) / rx, (-X * sa + Y * ca) / ry; q = u * u + v * v
        m = q < 1; hh = np.sqrt(np.maximum(1 - q, 0)); nx, ny = u * ca - v * sa, u * sa + v * ca
        s.put(m, z + hh * (dz or min(rx, ry)), (nx, ny, hh + .15), c if pat is None else pat(s.X, s.Y, u, v), gloss, glow)
    def form(s, keys, z, c, dz=9., folds=0., rough=0., pat=None, sd=1, gloss=0.):
        ks = np.array(keys, float); y = s.Y[:, 0]; ok = (y >= ks[0, 0]) & (y <= ks[-1, 0] + 1)
        l = np.interp(y, ks[:, 0], ks[:, 1]); r = np.interp(y, ks[:, 0], ks[:, 2])
        if rough: l = l + rough * 3 * h2(np.floor(y / 2), sd); r = r - rough * 3 * h2(np.floor(y / 2), sd + 4)
        mid, hw = ((l + r) / 2)[:, None], np.maximum((r - l) / 2, .5)[:, None]
        u = (s.X - mid) / hw; m = (np.abs(u) < 1) & ok[:, None]
        if rough: m &= ~((s.Y > ks[-1, 0] - 5 * rough) & (h2(np.floor(s.X / 2), sd + 9) < rough * .8))
        hh = np.sqrt(np.maximum(1 - u * u, 0)); nx = u * .95
        if folds: nx = nx + folds * (vnoise(s.X * .55 + s.Y * .06, s.Y * .09, sd) - .5) * 2.2
        s.put(m, z + hh * dz, (nx, -.12, hh + .15), c if pat is None else pat(s.X, s.Y, u, np.zeros_like(u)), gloss)
    def shade(s, levels=6, amb=.26, tint=(.36, .32, .5)):
        L = np.array([-.5, -.62, .6]); L /= np.linalg.norm(L)
        n = s.n / (np.linalg.norm(s.n, axis=2, keepdims=True) + 1e-9); a = s.z > -1e8
        v = amb + (1 - amb) * np.clip(n @ L, 0, 1) ** .9
        pad = np.pad(s.z, 4, constant_values=-1e9); occ = np.zeros_like(v)
        for dx, dy, w in [(-1, -1, 1), (-2, -2, .8), (-1, -2, .8), (0, -2, .6), (-3, -3, .5), (1, -1, .4), (-1, 0, .5)]:
            q = pad[4 + dy:4 + dy + s.h, 4 + dx:4 + dx + s.w]; occ += w * np.clip((q - s.z - 1.2) / 5, 0, 1) * (q > -1e8)
        v *= 1 - .55 * np.clip(occ / 2, 0, 1)
        sp = np.clip(n @ np.array([-.35, -.5, .79]), 0, 1) ** 14 * s.g
        b = np.tile(BAY, (s.h // 4 + 1, s.w // 4 + 1))[:s.h, :s.w]
        q = np.clip(np.floor(v * levels + b * .7 + .1) / levels, .14, 1)[..., None]
        t = np.array(tint); rgb = s.c * (t + (1.12 - t) * q) * (.25 + .8 * q)
        rgb += (np.floor(sp * 3 + b * .6) / 3)[..., None] * np.array([.8, .8, .75])
        rim = (n[..., 0] > .72) & a; rgb[rim] += np.array([.02, .055, .06])
        gl = s.gl[..., None]; rgb = rgb * (1 - gl) + s.c * gl
        pa = np.pad(a, 1); edge = a & ~(pa[1:-1, 2:] & pa[2:, 1:-1] & pa[1:-1, :-2] & pa[:-2, 1:-1])
        rgb[edge & (s.gl < .5)] *= .55
        s.im = np.zeros((s.h, s.w, 4)); s.im[..., :3] = np.clip(np.round(np.clip(rgb, 0, 1) * 31) / 31, 0, 1); s.im[..., 3] = a
        return s
    # --- düz ayrıntılar (gölgelemeden sonra) ---
    def px(s, x, y, c, k=1., only=False):
        x, y = int(x), int(y)
        if 0 <= x < s.w and 0 <= y < s.h and not (only and s.im[y, x, 3] == 0): s.im[y, x, :3] = s.im[y, x, :3] * (1 - k) + np.asarray(c) * k; s.im[y, x, 3] = 1
    def rect(s, x, y, w, h, c, k=1., only=False):
        for j in range(int(h)):
            for i in range(int(w)): s.px(x + i, y + j, c, k, only)
    def line(s, x0, y0, x1, y1, c, w=1, k=1., only=False):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) or 1
        for i in range(n + 1): s.rect(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), w, 1, c, k, only)
    def mul(s, x, y, rx, ry, k):
        q = ((s.X - x) / rx) ** 2 + ((s.Y - y) / ry) ** 2; m = (q < 1) & (s.im[..., 3] > 0); s.im[m, :3] *= (k + (1 - k) * q[m])[:, None]
    def blood(s, x, y, w, h, n, sd):
        for i in range(n):
            a, b = x + h2(i, sd) * w, y + h2(i, sd + 5) ** 1.5 * h; ln = int(1 + h2(i, sd + 9) * 5)
            s.rect(a, b, 1 + (h2(i, sd + 2) < .25), ln, BL if h2(i, sd + 3) < .6 else BD, .9, True)
BL, BD, BK, WH, GOLD = C("a01018"), C("560810"), C("08060a"), C("ece6d6"), C("d8a83c")
SK = [C("d8a888"), C("c08a68"), C("e0b8a0"), C("8c5c40")]
stripe = lambda a, b, w: (lambda X, Y, u, v: np.where((((X + 0 * Y) // w) % 2 < 1)[..., None], a, b))
def spots(a, bs, w, sd):
    def f(X, Y, u, v):
        k = h2(np.floor(X / w), np.floor(Y / w) + sd); r = np.broadcast_to(a, X.shape + (3,)).copy()
        for i, b in enumerate(bs): r[(k > i * .16) & (k < i * .16 + .16) & (((X % w - w / 2) ** 2 + (Y % w - w / 2) ** 2) < w * w * .2)] = b
        return r
    return f

class Human:
    """Oranlı insan bedeni; mut: 0 insan, 1 şişen kafa, 2-3 patlamış kafa"""
    def __init__(s, an=0, fr=0, mut=0, skin=0, sh=12.5, hip=9.5, cx=32):
        s.cv = Cv(); s.an, s.fr, s.mut, s.cx, s.sh, s.hip = an, fr, mut, cx, sh, hip
        s.up = 11 if an == NECK else 0; s.hy = 27 - s.up; s.sk = SK[skin] if isinstance(skin, int) else skin; s.post = []; s.it = an != NOITEM; s.hats = []; s.eyes = []
        if mut >= 2: s.sk = s.sk * np.array([.82, .84, .8])
    def later(s, f): s.post.append(f)
    def tint(s, a, b): return C(b) if s.an == COLOR else C(a)
    def legs(s, c, shoe="1a161c", r=5., y0=74, bare=False, pat=None):
        k = [0, 1, -1][s.fr % 3]; cv = s.cv
        for sd in (-1, 1):
            hx = s.cx + sd * s.hip * .52; fx = s.cx + sd * 6.2 + k * sd * 1.5; lift = 5 if k * sd < 0 else 0
            kx, ky = (hx + fx) / 2 + sd * .8, 101 - lift * .6; z = -2 + (2 if lift else 0)
            cv.cap(hx, y0, kx, ky, r, r * .74, z, c, tex=.2); cv.cap(kx, ky, fx, 126 - lift, r * .74, r * .55, z, c, tex=.2)
            cv.ell(fx + sd * 1.6, 130.4 - lift, 4.8, 3.2, z + 1, C(shoe), gloss=.5)
        if s.an == LEGS:
            cv.cap(s.cx, y0, s.cx - 1, 101, r * .9, r * .7, 3, c, tex=.2); cv.cap(s.cx - 1, 101, s.cx, 126, r * .7, r * .5, 3, c, tex=.2); cv.ell(s.cx, 131, 4.8, 3.2, 4, C(shoe), gloss=.5)
    def torso(s, c, folds=.35, bot=80, flare=0., pat=None, waist=.78, dz=9, z=0, rough=0.):
        a, w, q = s.sh, s.sh * waist, s.hip + 1.5 + flare
        s.cv.form([[42, s.cx - 4.5, s.cx + 4.5], [45, s.cx - a * .84, s.cx + a * .84], [49, s.cx - a, s.cx + a], [66, s.cx - w, s.cx + w], [bot, s.cx - q, s.cx + q]], z, c, dz, folds, rough, pat)
    def arm(s, sd, c, hand=None, el=None, ha=None, r=3.7, z=2, skin=None, cuff=None):
        """sd -1 sol / 1 sağ; el, ha: dirsek ve el konumu"""
        cv = s.cv; sx = s.cx + sd * (s.sh - 1.5); sw = [0, 2, -2][s.fr % 3] * sd
        if s.mut >= 2:  # dönüşüm: kollar kalkar, pençe olur
            j = 1.5 if s.mut == 3 else 0
            ex, ey, hx, hy = s.cx + sd * (s.sh + 9), 57 - j, s.cx + sd * (s.sh + 12) , 33 + j * 2 + (4 if sd > 0 else 0)
            cv.cap(sx, 49, ex, ey, r, r * .8, z, c, tex=.2); cv.cap(ex, ey, hx, hy, r * .75, 1.7, z + 1, s.sk * .8, tex=.3)
            for f in range(4):
                a = -math.pi / 2 + (f - 1.5) * .42 + sd * .25; q = 11 + (f % 2) * 2
                mx, my = hx + math.cos(a) * q * .55 + sd, hy + math.sin(a) * q * .55; cv.cap(hx, hy, mx, my, 1.4, 1.1, z + 2, s.sk * .7); cv.cap(mx, my, hx + math.cos(a) * q - sd * 1.5, hy + math.sin(a) * q, 1., .55, z + 2, BK + .1)
            return hx, hy
        if s.an == ARM and sd < 0:  # sol kol çürük pençe
            d = C("4a3a40"); cv.cap(sx, 49, sx - 9, 60, 3, 2.2, z, d, tex=.4); cv.cap(sx - 9, 60, sx - 12, 40, 2.2, 1.5, z, d, tex=.4)
            for f in range(4): cv.cap(sx - 12, 40, sx - 14 + f * 3.2, 28 - (f % 2) * 3, 1.2, .55, z + 1, d * .8)
            return sx - 12, 40
        ex, ey = el or (sx + sd * 3.2, 65); hx, hy = ha or (sx + sd * 2.6 + sw * .5, 82)
        if not ha: ex += sw * .3
        cv.cap(sx, 49, ex, ey, r, r * .84, z, c, tex=.2); cv.cap(ex, ey, hx, hy, r * .84, r * .66, z + .5, c if skin is None else skin, tex=.15)
        if cuff is not None: cv.cap(hx + (ex - hx) * .1, hy + (ey - hy) * .1, hx, hy, r * .72, r * .72, z + 1, cuff)
        g = s.sk if hand is None else hand; vx, vy = (hx - ex) / 17, (hy - ey) / 17
        cv.ell(hx + vx * 2.6, hy + vy * 2.6, 2.6, 3.3, z + 1.5, g)
        for f in range(3): cv.cap(hx + vx * 4 + (f - 1) * 1.5, hy + vy * 4, hx + vx * 7 + (f - 1) * 1.4, hy + vy * 7.5, 1., .7, z + 1.5, g)
        return hx, hy
    def head(s, hair=None, style="short", age=0., brow="2a1c18", lip="8a4440", eye="3a2c22", fem=False, face=True):
        cv, x, y = s.cv, s.cx, s.hy
        cv.cap(x, y + 8, x, 46, 3.4, 4.2, -1, s.sk * .82)
        if s.up:
            for i in range(4): cv.cap(x - 3.4, 45 - i * 4, x + 3.4, 44.6 - i * 4, .9, .9, 2.6, s.sk * .66)
        if s.mut >= 2: s.burst(); return
        g = 1.0 + (.18 if s.mut == 1 else 0)
        cv.ell(x, y - 2, 8.4 * g, 9.2 * g, 2, s.sk, dz=8); cv.ell(x, y + 5, 6.2 if fem else 6.9, 6.8, 2.2, s.sk, dz=7.4)
        for sd in (-1, 1):
            cv.ell(x + sd * 4.4, y + 2.4, 2.8, 2.2, 5.4, s.sk, dz=3.4); cv.ell(x + sd * 8.1, y + 1, 1.6, 2.8, 1, s.sk * .9)
        cv.cap(x, y - 1, x, y + 3, 1, 1.6, 8.2, s.sk)
        if s.mut == 1: cv.ell(x + 5, y - 9, 6, 5.4, 4, s.sk * np.array([1, .72, .7]), dz=5)
        if hair is not None:
            hc = C(hair)
            if style in ("short", "side"):
                cv.form([[y - 13, x - 5, x + 5], [y - 11, x - 8.2, x + 8.2], [y - 6, x - 9, x + 9], [y - 5, x - 9, x + 9]], 3.4, hc, 9, .8)
                for sd in (-1, 1): cv.cap(x + sd * 8.4, y - 7, x + sd * 8.2, y + (0 if style == "short" else 3), 1.6, 1, 4, hc)
            elif style == "bald":
                for sd in (-1, 1): cv.ell(x + sd * 7.9, y - 1, 1.9, 4.6, 3, hc)
            elif style == "long":
                cv.form([[y - 13, x - 5, x + 5], [y - 11, x - 8.6, x + 8.6], [y + 4, x - 10, x + 10], [y + 24, x - 9, x + 9]], -3.5, hc, 8, .9, .3)
                cv.form([[y - 13, x - 5, x + 5], [y - 11, x - 8.4, x + 8.4], [y - 7, x - 8.8, x + 8.8]], 3.4, hc, 9, .8)
                for sd in (-1, 1): cv.path([(x + sd * 8, y - 8), (x + sd * 9, y + 3), (x + sd * 8, y + 17)], 2.4, 1.2, 5, hc)
        if not face: return
        def f(cv):
            sk = s.sk
            for sd in (-1, 1): cv.mul(x + sd * 3.9, y + .3, 3.1, 2.6, .5 if not age else .38)
            for sd in (-1, 1):
                ex = x + sd * 4 - 1; ey = y
                if s.mut == 1:
                    cv.rect(ex - 1, ey - 1, 3, 3, WH); cv.px(ex + (h2(sd, 2) > .5), ey, BL)
                    for q in range(3, 13): cv.px(ex + (q % 5 == 0), ey + q - 1, BL if q % 3 else BD, 1, True)
                else:
                    cv.rect(ex - 1, ey, 3, 1, WH * .92); cv.px(ex, ey, C(eye)); cv.rect(ex - 1, ey - 1, 3, 1, sk * .3); cv.px(ex + sd, ey + 1, sk * .5); cv.px(ex, ey + 1, C(eye) * .6)
                    if fem: cv.px(ex + sd * 2, ey - 1, sk * .25)
                cv.rect(ex - 1, ey - 4, 3, 1, C(brow), .9); cv.px(ex + sd * 2, ey - 3 if not fem else ey - 4, C(brow), .7)
                s.eyes.append((ex, ey))
                if age: cv.line(ex - 1, ey + 3, ex + 1, ey + 3, sk * .5, 1, .7); cv.line(x + sd * 3, y + 5, x + sd * 5 - (sd > 0), y + 9, sk * .5, 1, .7)
            cv.px(x + 1, y + 2, sk * .62); cv.px(x + 1, y + 3, sk * .5); cv.px(x - 2, y + 4, sk * .36); cv.px(x + 1, y + 4, sk * .36)
            m = y + 7.
            if s.mut == 1:
                cv.rect(x - 4, m - 1, 8, 5, BK)
                for q in range(-4, 4): cv.px(x + q, m - 1 + (q % 2) * 4, WH)
                for a, b, c2, d in [(-6, -8, -1, -2), (-1, -2, 2, -6), (2, -6, 7, -3), (0, -14, -1, -8)]: cv.line(x + a, y + b, x + c2, y + d, BL, 1, .95, True)
            elif s.an != SMILE:
                cv.rect(x - 3, m, 6, 1, C(lip) * .55); cv.rect(x - 2, m + 1, 4, 1, C(lip), .75); cv.px(x - 4, m - (0 if not age else -1), sk * .5)
                if fem: cv.rect(x - 2, m - 1, 4, 1, C(lip))
        s.face = f; s.later(f)
    def burst(s):
        """Kafatası taç yaprağı gibi açılır: beyin, diş sıraları, saplı gözler, dokunaçlar"""
        cv, x, y, j = s.cv, s.cx, s.hy + 1, 1 if s.mut == 3 else 0; sk = s.sk
        cv.ell(x, y + 4, 7.2, 8, 3, sk, dz=7)
        cv.ell(x, y + 8 + j, 6, 6, 3.4, sk * .92, dz=6)
        brain = lambda X, Y, u, v: np.where((np.sin(X * 1.5 + 2.2 * np.sin(Y * .8)) + np.sin(Y * 1.4 + 1.8 * np.sin(X * .7)) > -.25)[..., None], C("d8707c"), C("6a1424"))
        for i, a in enumerate((-2.75, -2.2, -.95, -.4)):  # kafatası yaprakları
            q = 13 + j + (i % 2) * 2; ex, ey = x + math.cos(a) * q, y - 2 + math.sin(a) * q
            cv.cap(x + math.cos(a) * 6, y - 1 + math.sin(a) * 5, ex, ey, 4.4, 1.6, 0, sk * .9); cv.cap(x + math.cos(a) * 6, y - 1 + math.sin(a) * 5, ex - math.cos(a) * 1.5, ey - math.sin(a) * 1.5, 3.1, .8, 2.2, C("7a1420"), gloss=.6)
            for k in range(4): t = .3 + k * .2; tx, ty = x + math.cos(a) * (6 + (q - 6) * t), y - 1 + math.sin(a) * (5 + (q - 5) * t); cv.cap(tx, ty, tx - math.sin(a) * 3.2 * (1 - t * .5), ty + math.cos(a) * 3.2 * (1 - t * .5), .95, .5, 6, WH); cv.cap(tx, ty, tx + math.sin(a) * 3.2 * (1 - t * .5), ty - math.cos(a) * 3.2 * (1 - t * .5), .95, .5, 6, WH)
        cv.ell(x - 3.6, y - 9 - j, 6.2, 6.8 + j * .5, 4, 0, dz=7, gloss=.8, pat=brain); cv.ell(x + 3.8, y - 9.5, 6.2, 7 + j * .6, 4, 0, dz=7, gloss=.8, pat=brain)
        for sd, ln in ((-1, 11), (1, 13)):  # saplı gözler
            p = [(x + sd * 3, y - 1), (x + sd * 9, y - 1 - j * 2), (x + sd * (ln + 1), y + 5 - j * 3 + sd * 2)]; cv.path(p, 1.3, 1, 9, BL * .9, gloss=.5); cv.ell(*p[-1], 3.1, 3.1, 11, WH, gloss=.9)
            s.later(lambda cv, p=p[-1], sd=sd: (cv.rect(p[0] - 1 + sd, p[1] - 1, 2, 3, C("b02018")), cv.px(p[0] - (sd < 0) + sd, p[1], BK)))
        for i, a in enumerate((-1.9, -1.55, -1.15)):
            q = 8 + i % 2 * 3; b = y - 14; cv.path([(x + math.cos(a) * 3, b), (x + math.cos(a) * q + (j * 2 - 1) * 2, b - 5), (x + math.cos(a) * q * 1.5 - (j * 2 - 1) * 3, b - 9 - i % 2 * 2)], 1.5, .6, 8, C("8a2030"), gloss=.7)
        def f(cv):
            m = y + 4
            cv.mul(x, m + 4, 7, 8, .55)
            for r in range(9 + j):
                w = [3, 4, 5, 5, 5, 5, 4, 4, 3, 2][r]; cv.rect(x - w, m + r, w * 2, 1, BK if r > 1 else C("3a0810"))
            for q in range(-5, 5):
                cv.rect(x + q, m + abs(q) // 3, 1, 2 + (q % 2) * 2, WH if q % 3 else C("c8b888")); cv.rect(x + q * .8, m + 7 + j - abs(q) // 2 - (q % 2), 1, 2 + q % 2, WH)
            for sd in (-1, 1): cv.rect(x + sd * 4 - 1, y, 3, 3, BK); cv.px(x + sd * 4, y + 1, BD)
            cv.blood(x - 9, y - 4, 18, 24, 26, 3); cv.blood(x - 11, 46, 22, 40, 46, 8)
        s.later(f)
    def done(s):
        cv = s.cv
        cv.shade()
        for f in s.post: f(cv)
        if s.mut < 1:
            if s.an == EYES:
                for ex, ey in s.eyes: cv.rect(ex - 1, ey - 1, 3, 3, C("200404")); cv.px(ex, ey, C("ff3018")); cv.px(ex, ey - 1, C("ff8040")); cv.rect(ex, ey + 2, 1, 5, BL)
            if s.an == SMILE:
                x, m = s.cx, s.hy + 7
                for q in range(-7, 7): d = abs(q + .5) / 7; b = int(m - d * d * 4); cv.rect(x + q, b - 1, 1, 5 - int(d * 3), BK); cv.px(x + q, b - 1, WH); cv.px(x + q, b + 2 - int(d * 2), WH if q % 2 else C("b0a070"))
        im = cv.im
        if s.an == MIRROR: im = im[:, ::-1]
        return im

NAMES = ["İŞ ADAMI", "TURİST", "TEYZE", "AŞÇI", "PALYAÇO", "ÖĞRENCİ", "DOKTOR", "RAHİBE", "VEBA DOKTORU", "GELİN", "TAMİRCİ", "FENERCİ", "ASANSÖRCÜ"]
def guest(ch, an=0, fr=0, mut=0):
    hu = lambda **k: Human(an, fr, mut, **k); m2 = mut >= 2
    if ch == 0:  # lacivert takım, kravat, çanta
        h = hu(skin=0, sh=13.5); c = h.tint("34405c", "5c3440"); h.legs(c * .85)
        h.torso(c); h.cv.form([[43, 28, 36], [60, 31, 33]], 9.4, WH, 1.2); h.cv.form([[45, 31, 33.4], [58, 30.4, 34], [61, 32, 32.6]], 10.6, C("9a2028"), 1)
        for sd in (-1, 1): h.cv.cap(32 + sd * 5, 44, 32 + sd * 1.5, 61, 2.2, 1, 9, c * 1.12)
        h.arm(-1, c, cuff=WH); hx, hy = h.arm(1, c, cuff=WH)
        if h.it and not m2: h.cv.form([[hy + 5, hx - 7, hx + 7], [hy + 19, hx - 8, hx + 8]], 6, C("6a4024"), 3, .2, gloss=.3); h.later(lambda cv: (cv.rect(hx - 3, hy + 3, 7, 1, C("3a2010")), cv.rect(hx - 1, hy + 8, 2, 2, GOLD)))
        h.head("2c2420", "side"); h.later(lambda cv: [cv.px(33, y, GOLD) for y in (66, 71)])
    elif ch == 1:  # turist: çiçekli gömlek, şort, kamera
        h = hu(skin=2, sh=13.5, hip=11); c = h.tint("d8883c", "3c78c0"); h.legs(h.sk, "8a7a60", 4.6); 
        for sd in (-1, 1): h.cv.form([[76, 32 + sd * 6 - 6.5, 32 + sd * 6 + 6.5], [98, 32 + sd * 6.6 - 6, 32 + sd * 6.6 + 6]], 1, C("b0a078"), 6, .4)
        h.torso(c, pat=spots(c, [C("f0e8c0"), C("3c7a50"), C("b83030")], 6, 3), waist=.95); h.arm(-1, c, skin=h.sk); h.arm(1, c, skin=h.sk)
        if h.it: h.cv.form([[58, 26, 39], [67, 26, 39]], 11, C("26262c"), 3); h.cv.ell(32.5, 62.5, 3.6, 3.6, 14, C("505868"), gloss=.9); h.later(lambda cv: (cv.line(24, 45, 27, 58, BK), cv.line(40, 45, 37, 58, BK), cv.px(32, 62, C("a0d0f0"))))
        h.head("7a5a30", "short", lip="b06a58")
        if not m2: y = h.hy; h.cv.form([[y - 15, 26, 38], [y - 8, 22.4, 41.6]], 5, C("e0dcc8"), 9, .3); h.cv.ell(32, y - 7.5, 12, 2.6, 11, C("c8c0a0"), dz=3)
    elif ch == 2:  # teyze: başörtüsü, hırka, çanta
        h = hu(skin=0, sh=12.5, hip=11.5); c = h.tint("7a4a5c", "4a6a4a"); h.legs(C("5a4a44"), "2a2024", 3.6)
        h.cv.form([[72, 21, 43], [100, 18.5, 45.5], [114, 18, 46]], 2, C("4c4650"), 10, .6); h.torso(c, bot=88, waist=.95, dz=10); h.cv.form([[46, 29.5, 34.5], [86, 28, 36]], 10.5, C("d0c4a8"), 1.4)
        h.arm(-1, c); hx, hy = h.arm(1, c, el=(47, 63), ha=(41, 74))
        if h.it and not m2: h.cv.form([[78, 36, 50], [92, 34, 52]], 13, C("3a2a26"), 4, gloss=.4); h.later(lambda cv: (cv.line(38, 78, 41, 72, C("6a4a30"), 1), cv.line(48, 78, 44, 72, C("6a4a30"), 1), cv.rect(42, 80, 3, 2, GOLD)))
        h.head(age=1, brow="a09890", lip="9a6058")
        if not m2:
            y = h.hy; sc = C("c8b494"); p = spots(sc, [C("a03038"), C("4a6a80")], 5, 8); h.cv.form([[y + 9, 25, 39], [y + 15, 20, 44], [y + 24, 24, 40]], 4, sc, 9, .5, pat=p)
            for sd in (-1, 1): h.cv.path([(32 + sd * 2, y - 13), (32 + sd * 8.6, y - 6), (32 + sd * 9, y + 5), (32 + sd * 4, y + 13)], 3, 2.6, 6, sc)
            h.cv.form([[y - 14, 27, 37], [y - 11, 23, 41], [y - 7, 22, 42]], 5, sc, 9, .4, pat=p)
    elif ch == 3:  # aşçı: iri, kanlı önlük, satır
        h = hu(skin=0, sh=15.5, hip=13.5); c = h.tint("d8d4c8", "88a0c0"); h.legs(C("3a3a48"), r=5.6); h.torso(c, waist=1.02, dz=12); h.cv.form([[56, 21, 43], [70, 18, 46], [98, 19, 45]], 7, C("ece8dc"), 6, .5)
        h.arm(-1, c, r=4.6); hx, hy = h.arm(1, c, r=4.6)
        if h.it and not m2: h.cv.form([[hy + 8, hx - 5, hx + 6], [hy + 21, hx - 5.5, hx + 6.5]], 8, C("a8b4c0"), 1.5, gloss=.9); h.cv.cap(hx, hy, hx, hy + 8, 1.6, 1.6, 9, C("5a3420")); h.later(lambda cv: cv.blood(hx - 5, hy + 12, 11, 8, 14, 4))
        h.head("3a2418", "short", lip="9a5048"); h.later(lambda cv: (cv.blood(22, 62, 22, 34, 60, 3), [cv.rect(26 if i else 37, y, 1, 2, C("505058")) for i in (0, 1) for y in (50,)]))
        if not m2:
            y = h.hy; h.later(lambda cv: (cv.rect(27, y + 5, 4, 2, C("2a1810")), cv.rect(33, y + 5, 4, 2, C("2a1810")), cv.px(26, y + 6, C("2a1810")), cv.px(37, y + 6, C("2a1810"))))
            h.cv.form([[y - 14, 23.4, 40.6], [y - 8, 23, 41]], 6, WH, 9)
            for a, b, r in [(25, -18, 5.5), (32, -20, 6.5), (39, -18, 5.5)]: h.cv.ell(a, y + b, r, r, 5, WH)
    elif ch == 4:  # palyaço: solmuş kostüm, siyah balon
        h = hu(skin=C("e4e0da"), sh=12.5, hip=11); c = h.tint("2c7a78", "a8602c"); d = C("d8d0bc"); red = C("9c2430")
        def dia(X, Y, u, v): r = np.where((X < 32)[..., None], c, d); k = np.abs((X - 32) % 10 - 5) / 5 + np.abs((Y - 44) % 14 - 7) / 7 < .62; r[k] = np.where((X < 32)[..., None], red, c * .8)[k]; return r
        if h.it and not m2: h.cv.ell(10, 22, 9, 11, -4, C("2a2432"), gloss=.9); h.cv.cap(10, 32, 10, 34, 1.5, .6, -4, C("2a2432")); h.later(lambda cv: None)
        h.legs(d * .9, "9c2430", 5); h.cv.form([[72, 20, 44], [86, 17, 47], [92, 20, 44]], 1, c, 10, .7, pat=dia); h.torso(c, pat=dia, waist=.9)
        l = h.arm(-1, c, hand=WH, el=(12, 60), ha=(11, 50)); h.arm(1, d, hand=WH)
        if h.it and not m2: h.later(lambda cv: cv.line(10, 34, 11, 47, C("b0b0b0")))
        for i in range(7): h.cv.ell(20 + i * 4, 45 + (i % 2), 3.4, 3.8, 9 - abs(i - 3) * .8, WH, gloss=.1)
        h.head(None, lip="a01c28", eye="101010", brow="a01c28"); y = h.hy
        if not m2:
            for sd in (-1, 1):
                for a, b in [(8.6, -5), (10, -1), (8.8, 3)]: h.cv.ell(32 + sd * a, y + b, 3.4, 3.4, 1, C("b8501c"), gloss=.1)
            h.cv.ell(32, y + 3, 2.6, 2.6, 10, C("d0202c"), gloss=.9)
            def f(cv):
                for sd in (-1, 1): cv.line(32 + sd * 4 - (sd < 0), y - 6, 32 + sd * 4 - (sd < 0), y - 2, c); cv.line(32 + sd * 4 - (sd < 0), y + 2, 32 + sd * 4 - (sd < 0), y + 6, c)
                if an != SMILE and not mut: cv.line(26, y + 5, 28, y + 8, red); cv.rect(28, y + 8, 8, 1, red); cv.line(37, y + 5, 35, y + 8, red); cv.rect(29, y + 7, 6, 1, BK)
            h.later(f); h.cv.form([[y - 25, 31.5, 33], [y - 9, 25, 39]], 5, c, 6, pat=dia); h.cv.ell(32, y - 25, 2.4, 2.4, 9, red)
    elif ch == 5:  # öğrenci: kapüşonlu, kulaklık, sırt çantası
        h = hu(skin=3, sh=11.5, hip=9); c = h.tint("8c8f98", "6a8a50"); h.legs(C("30405c"), "c8c4bc", 4.4); 
        if h.it: h.cv.form([[46, 18, 46], [76, 17, 47]], -6, C("a83828"), 6, .3)
        h.torso(c, .6, waist=.95); h.cv.form([[66, 25, 39], [76, 23, 41]], 9.5, c * .85, 1.5); h.arm(-1, c); h.arm(1, c)
        h.cv.ell(32, 44.5, 9, 3.6, 5, c * .9); h.head("1c1614", "short", lip="7a4038")
        if h.it: h.later(lambda cv: (cv.line(24, 47, 23, 64, C("701c14"), 2), cv.line(39, 47, 40, 64, C("701c14"), 2)))
        h.later(lambda cv: (cv.line(30, 48, 30, 55, WH), cv.line(34, 48, 34, 53, WH)))
        if not m2: y = h.hy; [h.cv.ell(32 + sd * 9, y + 1, 2.6, 4, 8, C("20242c"), gloss=.6) for sd in (-1, 1)]; h.cv.path([(23, y - 2), (24, y - 11), (32, y - 14.5), (40, y - 11), (41, y - 2)], 1.4, 1.4, 12, C("20242c"))
    elif ch == 6:  # doktor: önlük, stetoskop, dosya
        h = hu(skin=0, sh=12.5); c = h.tint("dcdcd8", "b8d0b0"); h.legs(C("44505c")); h.cv.form([[70, 20, 44], [102, 18.5, 45.5]], 1, c, 10, .6); h.torso(c); h.cv.form([[43, 28, 36], [62, 31, 33]], 9.6, C("6a94a8"), 1.2)
        h.arm(-1, c); hx, hy = h.arm(1, c, el=(47, 64), ha=(39, 66))
        if h.it and not m2: h.cv.form([[56, 33, 47], [76, 33, 47]], 12, C("a87c40"), 1.5); h.cv.form([[59, 35, 45], [74, 35, 45]], 13, WH, 1); h.later(lambda cv: [cv.rect(36, y, 6 + y % 3, 1, C("707078")) for y in (62, 65, 68, 71)])
        h.head("5a5250", "side", age=1, lip="8a5048"); h.later(lambda cv: (cv.line(26, 45, 25, 58, C("202428")), cv.line(38, 45, 37, 54, C("202428")), cv.rect(24, 58, 3, 3, C("b0b8c0"))))
        if not m2: y = h.hy; h.later(lambda cv: [(cv.rect(28 if i else 35, y - 1, 1, 3, C("202428")), cv.line(25 + i * 9 if False else (25 if i else 33), y - 2, 30 if i else 38, y - 2, C("202428")), cv.line(25 if i else 33, y + 2, 30 if i else 38, y + 2, C("202428"), 1, .6)) for i in (0, 1)])
    elif ch == 7:  # rahibe
        h = hu(skin=C("c8c4b8"), sh=12, hip=11); c = h.tint("26242e", "5a2230"); h.legs(c, "141218", 3.6); h.torso(c, .5); h.cv.form([[70, 19.5, 44.5], [100, 16.5, 47.5], [127, 14.5, 49.5]], 1, c, 11, .9)
        if m2: h.arm(-1, c); h.arm(1, c)
        else: h.arm(-1, c, el=(16, 63), ha=(28, 68), r=4.4, z=8); h.arm(1, c, el=(48, 63), ha=(37, 66), r=4.4, z=8)
        if h.it and not m2: h.cv.form([[52, 30.4, 34.6], [66, 30.4, 34.6]], 14, C("e8dcb4"), 2); h.cv.ell(32.5, 48, 1.5, 3.4, 15, C("ffc040"), glow=1); h.later(lambda cv: cv.px(32, 48, C("fff8c0")))
        h.cv.form([[42, 21, 43], [50, 20, 44], [54, 26, 38]], 7, WH, 4); h.head(lip="5a3440", eye="d0d0d0", brow="6a6460", fem=True); y = h.hy
        if not m2:
            h.cv.form([[y - 16, 26, 38], [y - 11, 21, 43], [y + 6, 20.5, 43.5], [y + 24, 17, 47]], -2, c, 6, .6)
            for sd in (-1, 1): h.cv.path([(32, y - 11), (32 + sd * 7, y - 8), (32 + sd * 8, y + 4), (32 + sd * 5, y + 12)], 2.2, 2.2, 8, WH); h.cv.path([(32, y - 14), (32 + sd * 9, y - 9), (32 + sd * 11, y + 6), (32 + sd * 12, y + 18)], 3, 2.6, 7, c)
        h.later(lambda cv: (cv.line(32, 72, 32, 88, C("8a7040")), cv.rect(31, 88, 3, 9, GOLD), cv.rect(29, 91, 7, 2, GOLD)))
    elif ch == 8:  # veba doktoru
        h = hu(skin=C("a89878"), sh=13, hip=11); c = h.tint("2c2a36", "48582c"); lt = C("5a4028"); h.legs(c, r=4); h.cv.form([[66, 20, 44], [100, 17, 47], [122, 15, 49]], 1, c, 11, .8, .25); h.torso(c, .5); h.cv.ell(32, 47, 14.5, 5, 6, c * 1.25, dz=7)
        h.arm(-1, c, hand=lt, cuff=lt); hx, hy = h.arm(1, c, hand=lt, cuff=lt, el=(48, 61), ha=(50, 52)) if not m2 else h.arm(1, c)
        if h.it and not m2: h.cv.cap(52, 34, 52, 131, 1.3, 1.3, 6, C("6a4628")); h.cv.form([[24, 48.5, 55.5], [34, 48.5, 55.5]], 7, C("303030"), 3); h.cv.ell(52, 29, 2.4, 4, 10, C("a8f080"), glow=1)
        h.later(lambda cv: [cv.rect(24 + i * 5, 72, 3, 6, C(q)) for i, q in enumerate(("6aa860", "a84848", "5878a8"))] + [cv.rect(21, 70, 22, 2, lt)])
        h.head(face=False); y = h.hy
        if not m2:
            b = C("b8a478"); h.cv.ell(32, y, 8.4, 10, 5, b, dz=7); h.cv.path([(30, y + 3), (23, y + 7), (15, y + 14)], 4.6, .8, 11, b, tex=.2)
            for sd in (-1, 1): h.cv.ell(32 + sd * 4 + 1, y - 2, 2.8, 2.8, 15, C("30241c"), gloss=.2)
            h.eyes = [(28, int(y) - 2), (36, int(y) - 2)]; h.later(lambda cv: ([cv.px(e[0], e[1], C("e06040")) for e in h.eyes], [cv.px(29 - i * 3, y + 4 + i * 2, C("5a4428")) for i in range(5)]))
            h.cv.form([[y - 20, 25, 39], [y - 8, 23.5, 40.5]], 6, C("1c1a22"), 8); h.cv.ell(32, y - 8, 16, 3, 13, C("1c1a22"), dz=3); h.later(lambda cv: cv.rect(24, y - 12, 16, 2, C("6a2028")))
    elif ch == 9:  # gelin
        h = hu(skin=C("c8c0ac"), sh=10.5, hip=10); c = h.tint("d8d0bc", "c890a0"); h.legs(c, "a8a090", 3.6); h.cv.form([[68, 22, 42], [84, 17, 47], [128, 8, 56]], 1, c, 12, 1., .25); h.torso(c, .4, waist=.72)
        if m2: h.arm(-1, h.sk, r=2.9); h.arm(1, h.sk, r=2.9)
        else: h.arm(-1, h.sk, el=(17, 62), ha=(27, 71), r=2.9, z=7); h.arm(1, h.sk, el=(47, 62), ha=(36, 71), r=2.9, z=7)
        if h.it and not m2:
            for i in range(9): h.cv.ell(32 + math.cos(i * 2.4) * (2 + i * .6), 67 + math.sin(i * 2.4) * (2 + i * .4), 2.7, 2.7, 14 + i % 3, [C("7a1c28"), C("4a4430"), C("a89878")][i % 3])
            h.cv.cap(32, 74, 31, 84, 2, 1, 12, C("4a4a2c"))
        h.head("2c201c", "long", fem=True, lip="701820", eye="e8e4d0"); y = h.hy; h.later(lambda cv: (cv.blood(20, 100, 26, 26, 40, 6), cv.blood(26, 50, 12, 16, 12, 5)))
        if not m2:
            h.later(lambda cv: [cv.line(28 if i else 35, y + 2, 28 if i else 35, y + 9, C("181014"), 1, .85) for i in (0, 1)])
            v = C("c0c4bc"); h.cv.form([[y - 14, 26, 38], [y - 8, 21, 43], [y + 30, 15, 49], [122, 7, 57]], -9, v, 4, 1.2, .3)
            for i in range(6): h.cv.ell(24.5 + i * 3, y - 12 + abs(i - 2.5) * .8, 2, 2, 13, WH)
    elif ch == 10:  # tamirci: tulum, şapka, ingiliz anahtarı
        h = hu(skin=1, sh=14, hip=10.5); c = h.tint("3c5878", "787038"); sh = C("a83c30"); h.legs(c, "3a2a20", 5.4); h.torso(sh, .4, waist=.9); h.cv.form([[54, 24, 40], [66, 20.5, 43.5], [82, 20, 44]], 4, c, 8, .3)
        h.arm(-1, sh, skin=h.sk); hx, hy = h.arm(1, sh, skin=h.sk)
        if h.it and not m2: h.cv.cap(hx, hy + 2, hx + 1, hy + 24, 1.7, 1.7, 7, C("98a0a8"), gloss=.8); h.cv.ell(hx + 1, hy + 26, 4, 3.6, 7, C("98a0a8"), gloss=.8); h.later(lambda cv: cv.rect(hx, hy + 26, 3, 5, np.zeros(3)) or [cv.im.__setitem__((int(hy) + 27 + j, int(hx) + i), 0) for j in range(4) for i in range(2) if 0 <= int(hx) + i < W])
        h.head("3a2c20", "short", lip="8a4a3c", age=.5); y = h.hy; h.later(lambda cv: (cv.line(25, 45, 26, 55, c * .8, 2), cv.line(38, 45, 37, 55, c * .8, 2), cv.px(26, 55, GOLD), cv.px(38, 55, GOLD), cv.rect(28, 60, 8, 1, c * .4)))
        if not m2: h.later(lambda cv: cv.rect(28, y + 5, 8, 2, C("3a2c20"))); h.cv.form([[y - 14, 25, 39], [y - 7, 23, 41]], 6, c, 9); h.cv.ell(30, y - 6, 10, 2.4, 14, c * .8, dz=3)
    elif ch == 11:  # fenerci: sarı yağmurluk, sakal, fener
        h = hu(skin=1, sh=14, hip=12); c = h.tint("d0a020", "4a8a5a"); h.legs(C("28323c"), "182028", 5); h.cv.form([[66, 18, 46], [100, 15.5, 48.5]], 1, c, 11, .7, gloss=.5); h.torso(c, .5, waist=.95, gloss=.4) if False else h.torso(c, .5, waist=.95)
        hx, hy = h.arm(-1, c, r=4.4); h.arm(1, c, r=4.4, hand=C("9aa4ac"))
        if h.it and not m2: h.cv.form([[hy + 8, hx - 5, hx + 5], [hy + 22, hx - 5.5, hx + 5.5]], 6, C("485058"), 4); h.cv.form([[hy + 10, hx - 3.4, hx + 3.4], [hy + 19, hx - 3.4, hx + 3.4]], 9, C("ffd870"), 2); h.later(lambda cv: (cv.rect(hx - 1, hy + 12, 2, 6, C("fff8d8")), cv.line(hx, hy + 4, hx, hy + 8, C("485058"))))
        h.head("b8b4a8", "bald", age=1, brow="c8c4b8"); y = h.hy; h.later(lambda cv: [cv.rect(31, q, 2, 2, C("383c40")) for q in (54, 64, 74, 84)])
        if not m2: h.cv.form([[y + 5, 25, 39], [y + 11, 24, 40], [y + 20, 29, 35]], 9, C("a8a498"), 5, 1.4, .3); h.later(lambda cv: cv.rect(29, y + 8, 6, 1, C("3a2420"))); h.cv.form([[y - 17, 27, 37], [y - 7, 22.5, 41.5]], 5, c, 9); h.cv.ell(32, y - 6, 14, 3, 13, c * .95, dz=3)
    else:  # asansörcü: kırmızı üniforma, sırma, kutu şapka
        h = hu(skin=2, sh=13, hip=10); c = h.tint("9a1e28", "2c5a80"); h.legs(C("201c28")); h.torso(c, .25)
        for sd in (-1, 1): h.cv.ell(32 + sd * 11.5, 47.5, 4.6, 2.4, 9, GOLD, gloss=.8)
        h.arm(-1, c, hand=WH, cuff=GOLD); h.arm(1, c, hand=WH, cuff=GOLD); h.head("241a16", "side", lip="8a4840"); y = h.hy
        def f(cv):
            for q in range(5): cv.rect(27, 51 + q * 6, 2, 2, GOLD); cv.rect(36, 51 + q * 6, 2, 2, GOLD); cv.line(29, 52 + q * 6, 35, 52 + q * 6, C("c89030"), 1, .7)
        h.later(f)
        if not m2:
            h.cv.form([[y - 17, 25.5, 38.5], [y - 9, 24.5, 39.5]], 6, c, 8); h.cv.form([[y - 10, 24, 40], [y - 8, 24, 40]], 7, GOLD, 8, gloss=.6)
            if not mut: h.later(lambda cv: (cv.line(26, y + 5, 28, y + 7, h.sk * .4), cv.line(37, y + 5, 35, y + 7, h.sk * .4)))
    return h.done()

def staff():
    """Oyuncu gövdesi: kolsuz ve başsız (kollar ve baş oyunda ayrı hareket eder). 0-2 ön, 3-5 arka, 6 baş ön, 7 baş arka"""
    out = []; c = C("9a1e28")
    for i in range(8):
        h = Human(0, i % 3 if i < 6 else 0, 0, skin=2, sh=13, hip=10); y = h.hy
        if i < 6:
            h.cv.cap(32, y + 8, 32, 46, 3.4, 4.2, -1, h.sk * .82); h.legs(C("201c28")); h.torso(c, .25)
            for sd in (-1, 1): h.cv.ell(32 + sd * 11.5, 47.5, 4.6, 2.4, 9, GOLD, gloss=.8)
            if i < 3: h.later(lambda cv: [(cv.rect(27, 51 + q * 6, 2, 2, GOLD), cv.rect(36, 51 + q * 6, 2, 2, GOLD), cv.line(29, 52 + q * 6, 35, 52 + q * 6, C("c89030"), 1, .7)) for q in range(5)])
            else: h.later(lambda cv: (cv.line(32, 48, 32, 78, c * .4), cv.rect(24, 68, 17, 2, GOLD)))
        else:
            h.head("241a16", "side", face=i == 6)
            if i == 7: h.cv.form([[y - 11, 24, 40], [y + 4, 24, 40], [y + 8, 26, 38]], 8, C("241a16"), 9, .8)
            h.cv.form([[y - 17, 25.5, 38.5], [y - 9, 24.5, 39.5]], 9, c, 8); h.cv.form([[y - 10, 24, 40], [y - 8, 24, 40]], 10, GOLD, 8, gloss=.6)
        im = h.done()
        if i >= 6: im[39:] = 0
        out.append(im)
    save(np.concatenate(out, 1), "staff"); return out
def beast(fr=0):
    """KUYTU: çenesi göğsüne sarkmış, göğüs kafesinden yüz ve eller çıkan eski belboy"""
    cv = Cv(120, 168); cx = 60; w = fr >= 2; a = fr % 2; sk = C("4a3e42"); pale = C("cfc4ac"); bone = C("d8ccac"); red = C("7a1620"); fl = C("8a2630"); t = [-2, 2][a]
    for sd in (-1, 1):  # keçi bacaklar
        s = (sd if a else -sd) * 5 if w else 0; hx = cx + sd * 6; k = (cx + sd * 15 + s, 122 - abs(s) * .4); an = (cx + sd * 8 + s * 1.3, 146); ft = (cx + sd * 13 + s * 1.5, 163)
        cv.cap(hx, 100, *k, 5, 3.4, -4, sk, tex=.4, gloss=.25); cv.cap(*k, *an, 3.3, 1.9, -5, sk, tex=.4, gloss=.25); cv.cap(*an, *ft, 1.9, 2.4, -5, sk, tex=.4)
        for f in (-1, 0, 1): cv.cap(*ft, ft[0] + f * 4 + sd, 166.5, 1.4, .6, -3, BK + .08)
    cv.form([[52, cx - 11, cx + 11], [60, cx - 19, cx + 19], [76, cx - 15, cx + 15], [90, cx - 7, cx + 7], [104, cx - 9, cx + 9]], -3, sk, 11, .8)
    cv.ell(cx, 74, 11, 16, 8.2, C("1c0408"), dz=1.5)  # açık göğüs boşluğu
    vx = cx + t * .4; cv.ell(vx, 74, 5.6, 7.4, 11, C("b89a88"), dz=4); cv.ell(vx, 78, 4.2, 5, 11.6, C("b89a88"), dz=4)  # içerideki kurban yüzü
    for sd in (-1, 1):
        for i in range(6): y = 61 + i * 5; cv.path([(cx + sd * 15, y - 2), (cx + sd * 13, y + 1), (cx + sd * (6.5 + (i % 2) * 1.6 - a), y + 4)], 1.9, .6, 13, bone, gloss=.4)
    for i in range(4): cv.cap(cx - 6 + i * 4, 88, cx - 8 + i * 5 + t, 106 + (i % 2) * 6, 1.6, .7, 8, fl, gloss=.8)  # sarkan bağırsaklar
    for sd in (-1, 1):  # yırtık üniforma
        cv.form([[52, cx + min(sd * 10, sd * 22), cx + max(sd * 10, sd * 22)], [70, cx + min(sd * 14, sd * 22), cx + max(sd * 14, sd * 22)], [92 + sd * 5, cx + min(sd * 12, sd * 17), cx + max(sd * 12, sd * 17)]], 4, red, 6, 1.1, .7, sd=5 + sd)
        cv.ell(cx + sd * 19, 55, 6, 3, 13, GOLD * .8, gloss=.6)
    for sd in (-1, 1):  # yere değen kollar, bıçak parmaklar
        b = (3 if (sd > 0) == bool(a) else -3) if w else (a * 2 - 1) * sd; el = (cx + sd * 37, 86 + b); ha = (cx + sd * 33 - b, 124 + b)
        cv.cap(cx + sd * 19, 58, *el, 4.6, 2.8, 3, sk, tex=.45, gloss=.3); cv.ell(*el, 3.6, 3.6, 4, sk * 1.25); cv.cap(*el, *ha, 2.7, 1.9, 4, sk, tex=.45, gloss=.3); cv.ell(*ha, 3.6, 4.6, 6, sk * 1.1)
        for f in range(4): ax, ay = ha[0] + (f - 1.5) * 3.6, ha[1] + 13 + (f % 2) * 2; cv.cap(ha[0] + (f - 1.5) * 1.8, ha[1] + 2, ax, ay, 1.6, 1.2, 7, sk * 1.1); cv.cap(ax, ay, ax - sd * (2 + f * .4), ay + 16 + (f % 2) * 4, 1.2, .5, 7, bone * .9, gloss=.7)
        p = [(cx + sd * 9, 82), (cx + sd * 17, 90 + t * sd), (cx + sd * 12, 99)]; cv.path(p, 1.9, 1.3, 15, C("a88c7c")); [cv.cap(*p[2], p[2][0] - 3 + f * 2, 105 + (f % 2), .8, .5, 15, C("a88c7c")) for f in range(4)]
    hx, hy = cx + t, 31 + (a if w else 0); cv.cap(cx, 56, hx, hy + 10, 5, 4, -2, sk * .9, tex=.5)
    cv.ell(hx, hy - 1, 14, 15.5, 8, pale, dz=11); cv.ell(hx + 4, hy - 11, 9, 7, 10, pale * .97, dz=9)  # uzamış kafatası
    for sd in (-1, 1): cv.cap(hx + sd * 11, hy + 4, hx + sd * 7.6, hy + 37, 3, 2.2, 13, pale * .82, tex=.3); cv.ell(hx + sd * 8.6, hy + 5, 4.4, 3.4, 14, pale, dz=5)
    cv.ell(hx, hy + 22, 9.2, 17, 15, C("240408"), dz=.6); cv.ell(hx, hy + 39, 8, 3.6, 16, pale * .8, dz=4)
    cv.path([(hx, hy + 32), (hx + 2 + t, hy + 46), (hx - 5 + t * 2, hy + 58), (hx + 3, hy + 66)], 3, 1, 21, fl, gloss=.9)  # dil
    for r, (q, y0, sg) in enumerate([(15, hy + 8, 1), (13, hy + 38, -1)]):
        for i in range(q): u = (i - (q - 1) / 2) / ((q - 1) / 2); ln = (5 + 7 * h2(i, r + 2)) * (1 - .3 * abs(u)); x = hx + u * 9; y = y0 + sg * abs(u) ** 2 * 4; cv.cap(x, y, x - u * 1.5, y + sg * ln, 1.25, .45, 21, bone * (1.05 if i % 3 else .8), gloss=.5)
    for i in range(6): sd = -1 if i % 2 else 1; y = hy + 12 + i * 4; cv.cap(hx + sd * 8.6, y, hx + sd * (3.6 + h2(i, 4) * 2), y + 1, 1.1, .45, 21, bone)
    for i in range(13): x = hx - 14 + i * 2.3; ln = 26 + 26 * h2(i, 6); cv.path([(hx + (x - hx) * .5, hy - 15), (x, hy - 8), (x + (x - hx) * .25 + t * .5, hy - 8 + ln * (.35 if abs(x - hx) < 9 else 1))], 1.3, .6, 20 if abs(x - hx) > 10 else -4, C("120e14"), gloss=.5)
    cv.form([[hy - 26, hx - 2, hx + 11], [hy - 17, hx - 4, hx + 12]], 14, red, 6, .3); cv.form([[hy - 18, hx - 4.5, hx + 12.5], [hy - 16, hx - 4.5, hx + 12.5]], 16, GOLD * .85, 6, gloss=.5)
    cv.shade(6, .2, (.3, .24, .4))
    for sd in (-1, 1):
        ex, ey = hx + sd * 5.6, hy; cv.mul(ex, ey, 6, 6.6, .3)
        for j in range(-4, 5):
            for i in range(-3, 4):
                if (i / 3.3) ** 2 + (j / 4.2) ** 2 < 1: cv.px(ex + i, ey + j, BK)
        cv.rect(ex - 1 + t * .3, ey - 1, 2, 3, C("ffe8b0")); cv.px(ex - 1 + t * .3, ey, C("ff4020")); cv.line(ex, ey + 5, ex + sd, ey + 13, BL)
    for x, y in ((-3, -9), (3, -8), (8, -11), (0, -13)): cv.rect(hx + x - 1, hy + y - 1, 3, 2, BK); cv.px(hx + x, hy + y - (a and x == 3), C("ff5028"))
    for i, (x0, y0, x1, y1) in enumerate([(-8, -10, -3, -3), (9, -6, 5, -4), (-11, 2, -7, 8)]): cv.line(hx + x0, hy + y0, hx + x1, hy + y1, C("5a4038"), 1, .8, True)
    for sd in (-1, 1): cv.rect(vx + sd * 2.6 - 1, 72, 2, 2, BK)
    cv.rect(vx - 2, 77, 4, 5, BK); cv.rect(vx - 2, 77, 4, 1, WH, .8); cv.blood(vx - 6, 66, 12, 18, 14, 4); cv.blood(hx - 9, hy + 10, 18, 40, 16, 9); cv.blood(cx - 18, 66, 36, 40, 22, 2)
    return cv.im

def face(fr=0):
    """Korkutma anı: yüz ekranı doldurur (160x160)"""
    N = 160; cv = Cv(N, N); x, y = 80, 58 + fr * 2; pale = C("cdc0a6"); bone = C("dccfac"); fl = C("8a2630"); o = 3 * fr
    cv.ell(x, y, 50, 50, 0, pale, dz=34); cv.ell(x + 12, y - 28, 34, 26, 8, pale * .97, dz=26)
    for sd in (-1, 1): cv.cap(x + sd * 42, y + 6, x + sd * 34, y + 90 + o, 12, 8, 14, pale * .8, tex=.35); cv.ell(x + sd * 32, y + 20, 15, 10, 24, pale, dz=14)
    cv.cap(x, y + 2, x, y + 16, 3, 5, 32, pale * .92)
    cv.ell(x, y + 64 + o, 35, 46 + o, 40, C("1c0206"), dz=1); cv.ell(x, y + 72, 20, 30, 40.6, C("4a0a14"), dz=2, gloss=.4)
    cv.path([(x, y + 84), (x + 8, y + 70 - o), (x - 6 + o * 3, y + 60 - o), (x - 16 + o * 5, y + 72)], 10, 3, 44, fl, gloss=1)
    for r in range(4):
        up = r % 2 == 0; q = 15 - r; rx = 34 - (r // 2) * 9
        for i in range(q):
            u = (i - (q - 1) / 2) / ((q - 1) / 2); ln = (13 + 17 * h2(i, r + 2)) * (1 - .35 * abs(u)) * (1 - .35 * (r // 2)); c = math.sqrt(max(0, 1 - (u * .97) ** 2))
            tx = x + u * rx; ty = y + 64 + o + (-1 if up else 1) * c * (44 + o - (r // 2) * 9); cv.cap(tx, ty, tx - u * 7, ty + (1 if up else -1) * ln, 3.1, .7, 52 - (r // 2) * 5, bone * (1.05 if i % 3 else .78), gloss=.7)
    for i in range(26): s = -1 if i % 2 else 1; q = 24 + h2(i, 3) * 30; cv.path([(x + s * q * .4, y - 54), (x + s * q, y - 30), (x + s * (q + 9 + 6 * h2(i, 8)) + o, y + 20 + 90 * h2(i, 6))], 2, .9, 46 if q > 40 else 34, C("100c12"), gloss=.6)
    cv.shade(8, .16, (.32, .22, .36))
    for sd in (-1, 1):
        ex, ey = x + sd * 21, y - 2; cv.mul(ex, ey, 21, 21, .1)
        m = ((cv.X - ex) / 13) ** 2 + ((cv.Y - ey) / 15) ** 2 < 1; cv.im[m, :3] = BK
        m = ((cv.X - ex) / 6) ** 2 + ((cv.Y - ey - 1) / 6) ** 2 < 1; cv.im[m, :3] = C("f4e8c4"); m = ((cv.X - ex) / 3.6) ** 2 + ((cv.Y - ey - 1) / 3.6) ** 2 < 1; cv.im[m, :3] = C("d82810"); cv.rect(ex - 1, ey - 1, 3, 4, BK)
        for i in range(5): cv.line(ex - 9 + i * 4, ey + 14 - abs(i - 2) * 2, ex - 10 + i * 5, ey + 28 + 12 * h2(i, sd + 3), BL if i % 2 else BD, 2, .95, True)
    for i, (a, b, r) in enumerate([(-8, -34, 5), (10, -30, 6), (27, -34, 4), (-24, -30, 4), (0, -46, 4)]):
        m = ((cv.X - x - a) / (r * 1.3)) ** 2 + ((cv.Y - y - b) / r) ** 2 < 1; cv.im[m, :3] = BK; cv.rect(x + a - 1 + fr, y + b - 1, 3, 3, C("ff5a28")); cv.px(x + a + fr, y + b, C("fff0b0"))
    for a in [(-40, -20, -22, -8), (36, -22, 44, 2), (-14, -50, -18, -36), (18, 10, 30, 26), (-34, 24, -26, 14)]: cv.line(x + a[0], y + a[1], x + a[2], y + a[3], C("503430"), 1, .85, True)
    cv.blood(x - 40, y + 14, 80, 86, 150, 9)
    return cv.im

def job(k):
    ch = k
    # satırlar: anomali 0-8, sütunlar: yürüme 0-2; son satır: dönüşüm 1-3
    A = np.zeros((H * 10, W * 3, 4))
    for an in range(9):
        for fr in range(3): A[an * H:(an + 1) * H, fr * W:(fr + 1) * W] = guest(ch, an, fr)
    for m in range(3): A[9 * H:, m * W:(m + 1) * W] = guest(ch, 0, 0, m + 1)
    save(A, "g%d" % ch); return A
def save(a, n): Image.fromarray((np.clip(a, 0, 1) * 255).round().astype(np.uint8), "RGBA").save(os.path.join(OUT, n + ".png"), optimize=True)
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(4) as ex: S = list(ex.map(job, range(13)))
    B = np.concatenate([beast(i) for i in range(4)], 1); save(B, "beast"); F = np.concatenate([face(0), face(1)], 1); save(F, "face"); T = staff()
    TX = os.path.join(OUT, "..", "textures"); f = Image.fromarray((np.clip(face(0), 0, 1) * 255).astype(np.uint8), "RGBA").crop((10, 10, 150, 150))
    bg = Image.new("RGBA", (432, 432), (58, 10, 14, 255)); bg.save(TX + "/icon_bg.png"); ic = bg.copy(); q = f.resize((420, 420), 0); ic.paste(q, (6, 12), q); ic.save(TX + "/icon.png")
    fg = Image.new("RGBA", (432, 432)); q = f.resize((280, 280), 0); fg.paste(q, (76, 80), q); fg.save(TX + "/icon_fg.png")
    if len(sys.argv) > 1:
        s = 4; bg = np.array([.36, .42, .38, 1]); L = np.tile(bg, (H * 3, W * 13, 1))
        def lay(d, q, y, x): h, w = q.shape[:2]; a = q[..., 3:]; d[y:y + h, x:x + w] = d[y:y + h, x:x + w] * (1 - a) + q * a
        for i, A in enumerate(S): lay(L, A[:H, :W], 0, i * W); lay(L, A[(1 + i % 8) * H:(2 + i % 8) * H, W:2 * W], H, i * W); lay(L, A[9 * H:, W * (i % 3):W * (i % 3 + 1)], 2 * H, i * W)
        Image.fromarray((np.clip(L, 0, 1) * 255).astype(np.uint8)).convert("RGB").resize((L.shape[1] * 2, L.shape[0] * 2), 0).save(sys.argv[1])
        M = np.tile(bg, (168, 120 * 2 + 320 + 256, 1)); [lay(M, T[i], 0, 560 + k * 64) for k, i in enumerate((0, 6, 3, 7))]; lay(M, B[:, :240], 0, 0); lay(M, F, 4, 240)
        Image.fromarray((np.clip(M, 0, 1) * 255).astype(np.uint8)).convert("RGB").resize((M.shape[1] * 3, M.shape[0] * 3), 0).save(sys.argv[1].replace(".png", "_b.png"))
