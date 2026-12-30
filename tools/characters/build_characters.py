"""Sculpts the game's people from signed distance fields and writes them as raw
skinned meshes for tools/characters/import_characters.gd.

Every part (head, hair styles, jacket, trousers, boots, bag, hats...) is its own
mesh on one shared skeleton, so any survivor is a list of parts plus colours.
Vertex colour rgb = paint, alpha = how much the paint replaces the part's base
colour. UV.x = baked ambient occlusion. UV2 = cloth coordinates.

Usage: python3 tools/characters/build_characters.py <out dir>
Needs: numpy, scikit-image, fast-simplification. Faces -Z, metres."""
import sys, os, struct
import numpy as np
from skimage.measure import marching_cubes
import fast_simplification
from concurrent.futures import ProcessPoolExecutor

OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/characters"
V = lambda *a: np.array(a, np.float32)
BONES = ["hips", "spine", "chest", "neck", "head",
         "arm_l", "fore_l", "hand_l", "arm_r", "fore_r", "hand_r",
         "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]
B = {n: i for i, n in enumerate(BONES)}
SH, EL, WR = V(.160, 1.408, .012), V(.216, 1.150, .022), V(.246, .905, -.022)
HIP, KN, AN, TOE = V(.092, .93, .005), V(.102, .50, -.008), V(.108, .09, .022), V(.122, .035, -.135)

# ------------------------------------------------------------ field helpers
def ln(p): return np.sqrt((p * p).sum(-1))
def sph(p, c, r): return ln(p - c) - r
def ell(p, c, r):
    r = V(*r); q = (p - c) / r; k0 = ln(q); k1 = ln(q / r)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
def cap(p, a, b, ra, rb=None):
    rb = ra if rb is None else rb
    ab = b - a; t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return ln(p - a - t[..., None] * ab) - (ra + (rb - ra) * t)
def rbox(p, c, h, r):
    q = np.abs(p - c) - (V(*h) - r)
    return ln(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - r
def su(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def ss(a, b, k): return -su(-a, b, k)
def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mir(p): q = p.copy(); q[..., 0] = np.abs(q[..., 0]); return q
def rot(p, c, ax, ang):
    q = p - c; s, co = np.sin(ang), np.cos(ang); i, j = [(1, 2), (2, 0), (0, 1)][ax]
    o = q.copy(); o[..., i] = co * q[..., i] + s * q[..., j]; o[..., j] = -s * q[..., i] + co * q[..., j]
    return o + c
_rng = np.random.default_rng(7); _T = _rng.random((32, 32, 32)).astype(np.float32)
def noise(p, f):
    q = p * f; i = np.floor(q).astype(int); t = q - i; t = t * t * (3 - 2 * t); r = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (t[..., 0] if dx else 1 - t[..., 0]) * (t[..., 1] if dy else 1 - t[..., 1]) * (t[..., 2] if dz else 1 - t[..., 2])
                r = r + w * _T[(i[..., 0] + dx) % 32, (i[..., 1] + dy) % 32, (i[..., 2] + dz) % 32]
    return r * 2 - 1

# ------------------------------------------------------------ the body
HC = V(0, 1.668, .012)
def f_skull(p):
    d = ell(p, HC, (.077, .106, .096))
    d = su(d, ell(p, V(0, 1.603, -.026), (.056, .056, .062)), .035)
    return d
def f_head(p):
    m = mir(p); d = f_skull(p)
    d = su(d, sph(p, V(0, 1.571, -.066), .018), .022)                       # chin
    d = su(d, cap(m, V(.052, 1.60, .0), V(.022, 1.577, -.055), .014), .022) # jaw line
    d = su(d, ell(m, V(.046, 1.640, -.058), (.018, .014, .018)), .02)       # cheekbone
    d = su(d, cap(m, V(.012, 1.694, -.086), V(.050, 1.695, -.066), .009), .014)  # brow
    d = ss(d, sph(m, V(.033, 1.675, -.104), .021), .014)                     # eye socket
    d = su(d, cap(p, V(0, 1.690, -.084), V(0, 1.650, -.107), .0075, .0115), .012)  # nose
    d = su(d, sph(m, V(.011, 1.645, -.095), .0085), .007)                   # nostrils
    d = ss(d, sph(m, V(.0065, 1.637, -.107), .0032), .003)
    # eyelids: a thin shell over each eyeball with an almond opening
    e = m - V(.0325, 1.6735, -.0735); sh = np.abs(ln(e) - .0150) - .0022
    op = np.sqrt((e[..., 0] / .0145) ** 2 + ((e[..., 1] + .0005) / .0054) ** 2) - 1
    sh = np.maximum(sh, -op * .007); sh = np.maximum(sh, e[..., 2] + .002)
    d = su(np.maximum(d, -(ln(e) - .0146)), sh, .004)
    # mouth
    d = su(d, ell(p, V(0, 1.6155, -.086), (.021, .0058, .012)), .006)
    d = su(d, ell(p, V(0, 1.6045, -.085), (.018, .0066, .012)), .006)
    d = ss(d, cap(m, V(0, 1.6102, -.1005), V(.023, 1.6112, -.088), .0016), .003)
    # ears
    ear = ell(m, V(.080, 1.658, .016), (.010, .031, .019)); ear = ss(ear, ell(m, V(.090, 1.660, .012), (.007, .020, .011)), .006)
    d = su(d, ear, .008)
    n = cap(p, V(0, 1.44, .028), V(0, 1.60, .022), .056, .051)
    n = su(n, cap(m, V(.014, 1.47, -.022), V(.050, 1.60, .02), .013), .02)
    return su(d, n, .022)
def f_eye(p): return sph(mir(p), V(.0325, 1.6735, -.0735), .0142)

PY = np.array([.80, .86, .95, 1.05, 1.16, 1.28, 1.36, 1.42, 1.47, 1.52])
RX = np.array([.156, .168, .163, .150, .157, .170, .168, .138, .094, .068])
RZ = np.array([.110, .119, .116, .107, .113, .122, .115, .096, .078, .066])
CZ = np.array([.004, .004, .004, .000, -.004, -.004, .004, .012, .018, .02])
def f_torso(p, grow=0.):
    y = p[..., 1]; rx = np.interp(y, PY, RX) + grow; rz = np.interp(y, PY, RZ) + grow; cz = np.interp(y, PY, CZ)
    e = 2.35
    r = (np.abs(p[..., 0] / rx) ** e + np.abs((p[..., 2] - cz) / rz) ** e) ** (1 / e)
    d = (r - 1) * np.minimum(rx, rz)
    return np.maximum(d, np.maximum(.835 - y, y - 1.515))
def f_sleeve(p):
    m = mir(p); d = cap(m, SH, EL, .057, .049)
    d = su(d, cap(m, EL, WR + (WR - EL) * -.04, .049, .041), .03)
    return d
def f_jacket(p):
    m = mir(p); y = p[..., 1]
    t = f_torso(p); s = f_sleeve(p); d = su(t, s, .045)
    # cloth: folds gather at the elbow, armpit and above the hem
    n1 = noise(p * V(1, 2.2, 1), 17); n2 = noise(p * V(1, 3.2, 1) + 5, 30)
    e = np.exp(-(ln(m - EL) / .085) ** 2); a = np.exp(-(ln(m - V(.155, 1.33, .0)) / .09) ** 2); w = np.exp(-((y - .965) / .07) ** 2)
    d = d - (.0025 + .0075 * e + .006 * a + .0055 * w) * n1 - (.0012 + .003 * e + .002 * w) * n2
    d = su(d, np.maximum(f_torso(p, .008), np.abs(y - .868) - .026), .008)          # hem band
    cu = np.maximum(cap(m, EL, WR, .050, .046), np.abs(((m - WR) @ ((EL - WR) / ln(EL - WR))) - .018) - .017)
    d = su(d, cu, .006)                                                             # cuffs
    ph = np.maximum(rbox(m, V(.098, 1.262, -.118), (.043, .050, .030), .01), -1)    # chest pockets
    d = su(d, ph, .006); d = ss(d, np.maximum(np.abs(y - 1.292) - .0022, rbox(m, V(.098, 1.29, -.145), (.044, .01, .03), .004)), .003)
    d = su(d, rbox(m, V(.112, .965, -.098), (.045, .046, .032), .01), .006)          # hip pockets
    d = ss(d, np.maximum(np.abs(p[..., 0]) - .0022, np.maximum(p[..., 2] + .07, .87 - y)), .004)  # zip
    d = ss(d, np.maximum(np.maximum(np.abs(y - 1.385 + .1 * np.abs(p[..., 0])) - .0018, .03 - p[..., 2]), y - 1.45), .003)  # yoke seam
    # stand collar, open at the front
    c = p - V(0, 1.495, .018); r = np.sqrt((c[..., 0] / 1.06) ** 2 + c[..., 2] ** 2)
    col = np.maximum(np.abs(r - .078 - .25 * np.maximum(c[..., 1], 0)) - .0085, np.abs(c[..., 1]) - .040 - .0)
    col = np.maximum(col, -(np.maximum(np.abs(c[..., 0]) - .022 - .35 * np.maximum(c[..., 1] + .04, 0), c[..., 2])))
    d = su(d, col, .010)
    d = ss(d, cap(p, V(0, 1.47, .02), V(0, 1.62, .02), .066), .006)
    return d
def f_legs(p):
    m = mir(p); d = cap(m, HIP, KN, .087, .062); return su(d, cap(m, KN, AN, .062, .053), .03)
def f_pants(p):
    m = mir(p); y = p[..., 1]
    d = su(f_legs(p), ell(p, V(0, .945, .012), (.146, .10, .096)), .04)
    n1 = noise(p * V(1, 2.4, 1) + 3, 16); n2 = noise(p * V(1, 3.5, 1) + 9, 28)
    k = np.exp(-(ln(m - KN) / .10) ** 2); a = np.exp(-((y - .17) / .07) ** 2)
    d = d - (.002 + .007 * k + .008 * a) * n1 - (.001 + .003 * (k + a)) * n2
    d = su(d, rbox(m, V(.180, .645, .004), (.016, .072, .055), .009), .008)
    d = su(d, rbox(m, V(.187, .705, .004), (.015, .018, .060), .006), .004)
    return np.maximum(d, np.maximum(.125 - y, y - .925))
def f_boot(p):
    m = mir(p); y = p[..., 1]
    d = cap(m, V(.108, .10, .022), V(.107, .205, .022), .056, .062)
    d = su(d, cap(m, V(.108, .055, .045), V(.118, .050, -.085), .047, .046), .04)
    d = su(d, ell(m, V(.120, .046, -.125), (.050, .040, .055)), .03)
    for k in range(4): d = d - .0035 * np.exp(-(((y - .105 - .026 * k) / .005) ** 2)) * (m[..., 2] < 0)
    d = su(d, np.maximum(np.abs(y - .20) - .009, cap(m, V(.107, .1, .022), V(.107, .3, .022), .069)), .006)
    sole = np.maximum(np.minimum(cap(m, V(.108, .02, .045), V(.119, .02, -.128), .055, .056), 9), np.abs(y - .014) - .014)
    heel = np.maximum(-(np.maximum(np.abs(m[..., 2] + .0) - .018, y - .012)), sole)
    return np.maximum(np.minimum(np.maximum(d, .012 - y), heel), -y)
FING = [(-.030, .076), (-.010, .086), (.010, .082), (.028, .066)]
def f_hand(p):
    m = mir(p); ax = (WR - EL) / ln(WR - EL); c = WR + ax * .048
    # local frame: u = finger direction, w = front/back across the palm, s = thickness
    u = ax; w = V(0, 0, -1) - u * (V(0, 0, -1) @ u); w = w / ln(w); s = np.cross(u, w)
    q = m - c; a, b, t = q @ u, q @ w, q @ s
    L = np.stack([a, b, t], -1)
    d = rbox(L, V(-.004, 0, 0), (.046, .040, .0145), .014)
    d = su(d, cap(m, WR - ax * .03, WR + ax * .02, .029, .026), .02)
    for i, (bo, le) in enumerate(FING):
        A = V(.036, -bo, 0); M = A + V(le * .52, -bo * .05, -.007); E = A + V(le * .92, -bo * .1, -.030)
        d = su(d, np.minimum(cap(L, A, M, .0098, .0090), cap(L, M, E, .0090, .0075)), .005)
    d = su(d, cap(L, V(-.020, .034, -.004), V(.018, .056, -.016), .0135, .0115), .012)
    d = su(d, cap(L, V(.018, .056, -.016), V(.046, .054, -.024), .0110, .0085), .006)
    return d

# ------------------------------------------------------------ hair and hats
def scalp(p, off): return f_skull(p) - off
def hairline(p, front=1.728, side=1.665, back=1.60):
    """Positive below the hairline (used to cut the shell)."""
    z = p[..., 2]; x = np.abs(p[..., 0])
    lim = np.where(z < -.02, side + (front - side) * sstep(.078, .050, x), side + (back - side) * sstep(-.02, .055, z))
    lim = np.where(z < -.02, np.maximum(lim, side + (front - side) * sstep(-.03, -.07, z) * sstep(.082, .06, x)), lim)
    return lim - p[..., 1]
def strands(p, amt, f=55):
    a = np.arctan2(p[..., 0], p[..., 2] - .01); r = np.sin(a * 23 + noise(p, 14) * 3.5)
    return amt * (r * .6 + noise(p * V(1, .35, 1), f) * .7)
def tufts(p, n, seed, ra, le, lift, curl=0., region=None, down=.4):
    g = np.random.default_rng(seed); d = np.full(p.shape[:-1], 9., np.float32); k = 0
    while k < n:
        v = g.normal(size=3); v /= np.linalg.norm(v)
        if v[1] < -.25 or (v[2] < -.35 and v[1] < .42) or (region and not region(v)): continue
        a = HC + v * np.array([.077, .106, .096]) * 1.0
        t = np.cross(v, g.normal(size=3)); t += np.array([0, -down, .1]); t -= v * (t @ v); t /= np.linalg.norm(t)
        L = le * g.uniform(.7, 1.25); m = a + t * L * .5 + v * lift; e = a + t * L + v * lift * (.4 + curl * g.random())
        a, m, e = (np.float32(q) for q in (a, m, e)); R = ra * g.uniform(.8, 1.2)
        near = ln(p - m) < L + R * 3 + .04
        if near.any():
            q = p[near]; d[near] = su(d[near], np.minimum(cap(q, a, m, R, R * .95), cap(q, m, e, R * .95, R * .25)), .006)
        k += 1
    return d
def h_shell(p, off, **kw): return np.maximum(scalp(p, off) - strands(p, .0022), hairline(p, **kw) * .8)
def h_tousled(p):
    return su(h_shell(p, .014), tufts(p, 95, 3, .0145, .062, .017, 1.0), .008)
def h_short(p): return h_shell(p, .0085, front=1.732, back=1.61)
def h_curly(p):
    g = np.random.default_rng(11); d = np.maximum(scalp(p, .022), hairline(p, front=1.73, back=1.56))
    for _ in range(210):
        v = g.normal(size=3); v /= np.linalg.norm(v)
        if v[2] < -.30 and v[1] < .50: continue
        if v[1] < -.75: continue
        c = np.float32(HC + v * np.array([.098, .118, .112]) * g.uniform(.94, 1.12) + np.array([0, -.022 if v[1] < 0 else 0, .008]))
        R = g.uniform(.014, .024); n = ln(p - c) < R + .03
        if n.any(): d[n] = su(d[n], ln(p[n] - c) - R, .005)
    return d
def h_bun(p):
    d = h_shell(p, .011, back=1.60); b = V(0, 1.795, .045)
    return su(d, sph(p, b, .044) - .006 * noise(p, 60) - .003 * np.sin(ln(p - b - V(.02, 0, 0)) * 400), .008)
def h_lowbun(p):
    d = h_shell(p, .011, back=1.58); return su(d, sph(p, V(0, 1.625, .125), .036) - .005 * noise(p, 60), .010)
def h_braid(p):
    d = su(h_shell(p, .013, back=1.57), tufts(p, 26, 5, .010, .05, .005, .2, lambda v: v[1] > 0), .008)
    pts = [V(.03, 1.60, .095), V(.075, 1.53, .090), V(.105, 1.47, .055), V(.115, 1.42, -.03), V(.105, 1.35, -.105), V(.10, 1.27, -.142), V(.10, 1.19, -.148)]
    for a, b in zip(pts, pts[1:]):
        for t in (0, .33, .66):
            c = a + (b - a) * t; s = .012 * (1 if int(t * 3) % 2 else -1)
            d = su(d, ell(p, c + V(s * .5, 0, 0), (.0185, .019, .0175)), .005)
    return su(d, cap(p, pts[-1], pts[-1] - V(0, .05, 0), .012, .004), .006)
def h_bob(p):
    y = p[..., 1]; q = p.copy(); o = .020 + .018 * sstep(1.70, 1.60, y)
    d = np.maximum(f_skull(q * V(1, 1, 1)) - o, 0 * y - 9); s = ell(p, V(0, 1.655, .022), (.112, .125, .108))
    d = su(np.maximum(d, 1.57 - y), np.maximum(s, 1.565 - y), .01) - strands(p, .004, 40)
    face = np.maximum(np.maximum(p[..., 2] + .035, np.abs(p[..., 0]) - .066), y - 1.722)
    return su(np.maximum(d, -face), tufts(p, 24, 9, .012, .055, .006, .2, lambda v: v[1] > .1), .008)
def f_brows(p):
    m = mir(p); return np.maximum(np.minimum(cap(m, V(.015, 1.6975, -.0915), V(.036, 1.7015, -.084), .0046, .0042), cap(m, V(.036, 1.7015, -.084), V(.052, 1.6965, -.071), .0042, .0024)), -9)
def jawmask(p): return np.maximum(p[..., 1] - 1.632, np.maximum(p[..., 2] - .01, 1.548 - p[..., 1]))
def f_beard(p):
    d = f_head_plain(p) - .0095 - .003 * noise(p, 70); d = np.maximum(d, jawmask(p))
    d = np.maximum(d, -np.maximum(ell(p, V(0, 1.610, -.09), (.024, .0125, .05)), -9))
    return su(d, f_mous(p), .006)
def f_stubble(p): return np.maximum(f_head_plain(p) - .0035, jawmask(p))
def f_head_plain(p): return su(su(f_skull(p), sph(p, V(0, 1.571, -.066), .018), .022), cap(mir(p), V(.052, 1.60, .0), V(.022, 1.577, -.055), .014), .022)
def f_mous(p):
    m = mir(p); d = cap(m, V(.004, 1.6275, -.0985), V(.026, 1.6215, -.088), .0072, .005)
    return su(d, cap(m, V(.026, 1.6215, -.088), V(.036, 1.612, -.075), .005, .002), .004) - .0012 * noise(p, 90)
def f_beanie(p):
    y = p[..., 1]; d = np.maximum(scalp(p, .017) - .002 * noise(p, 40), 1.706 - y - .10 * np.maximum(-p[..., 2], 0) + .25 * np.maximum(p[..., 2], 0))
    top = ell(p, V(0, 1.745, .02), (.096, .070, .112)); d = su(d, np.maximum(top, 1.71 - y), .02)
    band = np.maximum(scalp(p, .026), np.abs(y - 1.722 - .10 * np.maximum(-p[..., 2], 0) + .25 * np.maximum(p[..., 2], 0)) - .017)
    return su(d, band - .0012 * np.sin(np.arctan2(p[..., 0], p[..., 2]) * 60), .005)
def f_flatcap(p):
    y, z = p[..., 1], p[..., 2]; d = np.maximum(ell(p, V(0, 1.735, .002), (.106, .056, .130)), 1.722 - y + .12 * z)
    b = np.maximum(ell(p, V(0, 1.728, -.075), (.078, .012, .070)), z + .055); return su(d, b, .012) - .0015 * noise(p, 50)
def f_widehat(p):
    q = p - V(0, 1.735, .01); r = np.sqrt(q[..., 0] ** 2 + (q[..., 2] * .95) ** 2)
    br = np.maximum(r - .165, np.abs(q[..., 1] - 1.6 * r * r * .6 * np.abs(q[..., 0]) * 3) - .004)
    cr = np.maximum(su(ell(p, V(0, 1.75, .01), (.092, .085, .104)), 9 + 0 * r, .001), 1.732 - p[..., 1])
    cr = ss(cr, cap(p, V(0, 1.852, -.06), V(0, 1.845, .07), .016), .02); return su(br, cr, .008)
def f_hijab(p):
    y, z = p[..., 1], p[..., 2]; d = scalp(p, .020); n = cap(p, V(0, 1.47, .018), V(0, 1.60, .02), .092, .080)
    n = su(n, ell(p, V(0, 1.462, .0), (.135, .055, .115)), .03); d = su(d, n, .035)
    d = d - .0045 * np.sin((y + p[..., 0] * .55 + noise(p, 9) * .035) * 170) * sstep(1.72, 1.60, y) - .0015 * noise(p, 40)
    face = ell(p, V(0, 1.648, -.10), (.0595, .076, .075)); return np.maximum(d, -face)
def f_scarf(p):
    q = p - V(0, 1.505, .012); r = np.sqrt((q[..., 0] / 1.12) ** 2 + q[..., 2] ** 2); a = np.arctan2(q[..., 0], -q[..., 2])
    y1 = q[..., 1] - .012 * np.sin(a * 2 + .6); d = np.sqrt((r - .083) ** 2 + (y1 * .85) ** 2) - .026
    y2 = q[..., 1] + .026 + .010 * np.sin(a * 3); d = su(d, np.sqrt((r - .097) ** 2 + y2 ** 2) - .021, .006)
    d = d - .0035 * np.sin(a * 5 + q[..., 1] * 190 + noise(p, 10) * 2)
    t = rbox(rot(p, V(.045, 1.40, -.137), 2, .15), V(.045, 1.385, -.140), (.030, .085, .009), .008); return su(d, t - .0015 * np.sin(p[..., 0] * 420), .014)

# ------------------------------------------------------------ gear (painted)
def f_bag(p):
    d = rbox(p, V(0, 1.245, .205), (.140, .200, .075), .035); d = d - .003 * noise(p, 18)
    d = su(d, rbox(p, V(0, 1.150, .290), (.100, .085, .030), .018), .008)
    d = su(d, rbox(p, V(0, 1.425, .200), (.130, .040, .088), .025), .010)
    d = su(d, rbox(mir(p), V(.158, 1.150, .205), (.028, .075, .048), .018), .006)
    return ss(d, np.maximum(np.abs(p[..., 1] - 1.385) - .003, -9 + 0 * p[..., 0]), .004)
def f_roll(p):
    q = p - V(0, 1.498, .205); r = np.sqrt(q[..., 1] ** 2 + q[..., 2] ** 2)
    d = np.maximum(r - .052 - .0025 * np.sin(q[..., 0] * 90), np.abs(q[..., 0]) - .185); return ss(d, np.maximum(np.abs((r * 60) % 1 - .5) * .01 - .001, .178 - np.abs(q[..., 0])), .001)
def f_straps(p):
    m = mir(p); pts = [V(.088, 1.44, .125), V(.098, 1.475, .06), V(.100, 1.468, -.02), V(.098, 1.42, -.092), V(.100, 1.33, -.135), V(.118, 1.22, -.128), V(.158, 1.10, -.085), V(.178, 1.05, .0), V(.150, 1.04, .13)]
    d = np.full(p.shape[:-1], 9., np.float32)
    for a, b in zip(pts, pts[1:]): d = np.minimum(d, cap(m * V(1, 1, 1), a, b, .0165))
    tor = np.minimum(f_torso(p) - .012, f_jacket(p) - .010); d = np.maximum(d, tor)
    for y in (1.235,): d = su(d, np.maximum(tor - .001, rbox(p, V(0, y, -.135), (.105, .011, .05), .004)), .003)
    return su(d, rbox(p, V(0, 1.235, -.140), (.020, .015, .012), .005), .002)
def f_radio(p):
    c = V(.135, 1.40, .285); d = rbox(p, c, (.034, .060, .020), .006); d = su(d, cap(p, c + V(-.018, .06, 0), c + V(-.018, .080, 0), .008), .003)
    return np.minimum(d, cap(p, c + V(.016, .05, 0), c + V(.030, .50, .02), .0042, .0028))
def f_phones(p, neck=False):
    m = mir(p)
    if neck:
        q = p - V(0, 1.520, .012); r = np.sqrt((q[..., 0] / 1.05) ** 2 + q[..., 2] ** 2)
        b = np.maximum(np.sqrt((r - .098) ** 2 + (q[..., 1] - .15 * q[..., 2]) ** 2) - .0085, -q[..., 2] - .045)
        c = m - V(.066, 1.495, -.098); ax = V(.42, .22, -.88); ax /= ln(ax); h = c @ ax; r2 = ln(c - h[..., None] * ax)
    else:
        q = p - V(0, 1.672, .012); r = np.sqrt((q[..., 0]) ** 2 + (q[..., 1] * .86) ** 2)
        b = np.maximum(np.sqrt(np.maximum(np.abs(r - .101) - .004, 0) ** 2 + np.maximum(np.abs(q[..., 2]) - .011, 0) ** 2) - .003, .0 - q[..., 1])
        c = m - V(.098, 1.660, .014); ax = V(1, 0, 0); h = c @ ax; r2 = ln(c - h[..., None] * ax)
    cup = np.sqrt(np.maximum(r2 - .029, 0) ** 2 + np.maximum(np.abs(h) - .010, 0) ** 2) - .009
    cup = ss(cup, np.abs(np.sqrt((r2 - .022) ** 2 + (h - .019) ** 2)) - .003, .002)
    return su(b, cup, .006)
def f_mic(p): return np.minimum(cap(p, V(-.10, 1.64, .0), V(-.075, 1.605, -.085), .003), cap(p, V(-.075, 1.605, -.085), V(-.035, 1.603, -.115), .003, .0075))
def f_glasses(p, r=.0235):
    m = mir(p); c = m - V(.0345, 1.672, -.1035); c = rot(c, V(0, 0, 0), 1, .16)
    d = np.sqrt((np.sqrt(c[..., 0] ** 2 + (c[..., 1] * 1.08) ** 2) - r) ** 2 + c[..., 2] ** 2) - .0021
    d = np.minimum(d, cap(p, V(-.011, 1.677, -.1075), V(.011, 1.677, -.1075), .0020))
    return np.minimum(d, cap(m, V(.058, 1.677, -.098), V(.084, 1.672, .012), .0021))
def f_goggles(p):
    m = mir(p); c = m - V(.034, 1.735, -.098); c = rot(c, V(0, 0, 0), 0, -.45); r = np.sqrt(c[..., 0] ** 2 + c[..., 1] ** 2)
    d = np.maximum(np.abs(c[..., 2]) - .014, r - .030); d = ss(d, np.maximum(r - .024, c[..., 2] + .008), .002)
    q = scalp(p, .017); st = np.maximum(np.maximum(q, -q - .006), np.abs(p[..., 1] - 1.735 - .10 * p[..., 2]) - .010); return su(d, st, .006)
def f_vest(p):
    y = p[..., 1]; m = mir(p); d = f_torso(p, .013) - .003 * noise(p * V(1, 2, 1), 15); d = np.maximum(d, np.maximum(.90 - y, y - 1.455))
    d = np.maximum(d, -(cap(m, SH + V(.03, -.05, 0), SH + V(.06, .1, 0), .075))); d = np.maximum(d, -cap(p, V(0, 1.50, -.05), V(0, 1.38, -.16), .055, .02))
    return d
def f_apron(p):
    y = p[..., 1]; x = np.abs(p[..., 0]); d = np.maximum(f_torso(p, .014), np.minimum(p[..., 2] + .02, 9)); w = np.where(y > 1.12, .115, .175); d = np.maximum(d, np.maximum(x - w, y - 1.36))
    sk = ell(p, V(0, .80, .01), (.178, .40, .150)); sk = np.maximum(np.maximum(sk, p[..., 2] + .025), np.maximum(np.maximum(.60 - y, y - .92), x - .165))
    d = su(d, sk - .003 * noise(p * V(2, .5, 2), 14), .02); m = mir(p); d = np.minimum(d, cap(m, V(.095, 1.35, -.128), V(.06, 1.475, -.055), .008)); return su(d, np.maximum(rbox(p, V(0, 1.02, -.13), (.085, .05, .03), .008), -9), .005)
def f_coat(p):
    y = p[..., 1]; f = sstep(1.0, .55, y); rx, rz = .176 + .050 * f, .128 + .050 * f
    r = np.sqrt((p[..., 0] / rx) ** 2 + ((p[..., 2] - .006) / rz) ** 2); a = np.arctan2(p[..., 0], p[..., 2])
    d = (r - 1) * .14 - .006 * f * np.sin(a * 9 + noise(p, 6) * 2); d = np.maximum(np.abs(d + .006) - .006, np.maximum(.56 - y, y - .97))
    return np.maximum(d, -np.maximum(np.abs(p[..., 0]) - .010 - .05 * f, p[..., 2] + .02))
def f_satchel(p):
    d = rbox(p, V(.205, .93, .02), (.040, .085, .115), .018); d = su(d, rbox(p, V(.240, .955, .02), (.012, .062, .112), .008), .005)
    s = np.minimum(f_torso(p) - .010, f_jacket(p) - .008); n = V(.62, .78, 0); pl = np.abs((p - V(0, 1.21, 0)) @ n) - .017; return np.minimum(d, np.maximum(np.maximum(s, -s - .012), np.maximum(pl, np.maximum(1.0 - p[..., 1], -9))))
def f_steth(p):
    q = p - V(0, 1.515, .018); r = np.sqrt((q[..., 0] / 1.05) ** 2 + q[..., 2] ** 2); d = np.maximum(np.sqrt((r - .092) ** 2 + (q[..., 1] - .1 * q[..., 2]) ** 2) - .0055, -q[..., 2] - .06); m = mir(p)
    d = np.minimum(d, cap(m, V(.070, 1.505, -.045), V(.075, 1.40, -.118), .0055)); d = np.minimum(d, cap(m, V(.075, 1.40, -.118), V(.0, 1.27, -.152), .0055)); return np.minimum(d, sph(p, V(0, 1.255, -.150), .017))
def f_cane(p):
    a = WR + V(.012, -.085, -.035); return np.minimum(cap(p, a, V(.285, .01, -.10), .011, .009), cap(p, a + V(0, 0, .035), a + V(0, .004, -.05), .013))

# ------------------------------------------------------------ paint
C = lambda *a: np.array(a, np.float32)
def paint(n, rgb, a): o = np.empty((n, 4), np.float32); o[:, :3] = rgb; o[:, 3] = a; return o
def mix(c, w, rgb, a=None):
    w = w[:, None]; c[:, :3] = c[:, :3] * (1 - w) + C(*rgb) * w
    if a is not None: c[:, 3] = c[:, 3] * (1 - w[:, 0]) + a * w[:, 0]
def c_head(p, n):
    c = paint(len(p), 1, 0); m = mir(p)
    lips = np.exp(-((p[:, 0] / .022) ** 4 + ((p[:, 1] - 1.6100) / .0105) ** 4)) * (p[:, 2] < -.07); mix(c, lips * .62, (.78, .50, .48))
    for q, r, k in ((V(.048, 1.640, -.07), .024, .28), (V(0, 1.648, -.108), .016, .24), (V(.082, 1.66, .02), .03, .22)): mix(c, np.exp(-(ln(m - q) / r) ** 2) * k, (1.0, .66, .58))
    mix(c, np.exp(-(ln((m - V(.0325, 1.672, -.092)) * V(1, 1.4, 1)) / .017) ** 2) * .34, (.62, .46, .44)); c[:, :3] *= (1 + .045 * noise(p, 60) + .03 * noise(p, 20))[:, None]; return c
def c_eye(p, n):
    c = paint(len(p), (.80, .78, .75), 1); e = mir(p) - V(.0325, 1.6735, -.0735); a = np.sqrt((e[:, 0] + .0008) ** 2 + (e[:, 1] - .0004) ** 2); f = e[:, 2] < 0
    mix(c, f * (1 - sstep(.0062, .0072, a)), (.24, .15, .08)); mix(c, f * (1 - sstep(.0027, .0034, a)), (.01, .01, .012)); return c
def c_hair(p, n): c = paint(len(p), 1, 0); c[:, :3] = (1 + .30 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 46 + noise(p, 20) * 4) * .5 + .25 * noise(p, 45))[:, None]; return c
def c_jacket(p, n):
    c = paint(len(p), 1, 0); y = p[:, 1]; m = mir(p); c[:, :3] *= (1 + .10 * noise(p, 7) + .06 * noise(p, 38))[:, None]
    grime = np.clip((.98 - y) * 3, 0, .35) + np.clip(noise(p, 11) - .45, 0, .3); mix(c, np.clip(grime, 0, .5), (.45, .40, .36))
    ax = (EL - WR) / ln(EL - WR); s = f_sleeve(p) < f_torso(p); t = (m - EL) @ (SH - EL) / ln(SH - EL)
    band = (s & (np.abs(t - .115) < .019)) | (~s & (np.abs(y - 1.135) < .020)); edge = (s & (np.abs(t - .115) < .029)) | (~s & (np.abs(y - 1.135) < .031))
    BANDS.append((band, edge)); return c
BANDS = []
def c_bands(p, n):
    c = c_jacket(p, n); b, e = BANDS[-1]; mix(c, e.astype(np.float32) * .85, (.16, .17, .18), 1); mix(c, b.astype(np.float32), (.74, .77, .78), 1); return c
def c_cloth(p, n): c = paint(len(p), 1, 0); c[:, :3] *= (1 + .12 * noise(p, 8) + .07 * noise(p, 40))[:, None]; mix(c, np.clip((.42 - p[:, 1]) * .9, 0, .45), (.52, .45, .38)); return c
def c_boot(p, n):
    c = paint(len(p), (.115, .085, .062), 1); c[:, :3] *= (1 + .25 * noise(p, 30))[:, None]; mix(c, (p[:, 1] < .029).astype(np.float32), (.045, .043, .042)); m = mir(p)
    mix(c, ((np.abs(m[:, 0] - .110) < .022) & (m[:, 2] < -.028) & (np.sin((p[:, 1] - .10) * 240) > .45) & (p[:, 1] > .095) & (p[:, 1] < .19)).astype(np.float32), (.42, .33, .20)); mix(c, np.clip(.055 - p[:, 1], 0, .05) * 9, (.27, .22, .17)); return c
def flat(rgb, var=.10):
    def f(p, n): c = paint(len(p), rgb, 1); c[:, :3] *= (1 + var * noise(p, 10) + var * .6 * noise(p, 45))[:, None]; return c
    return f
def c_bag(p, n):
    c = flat((.155, .175, .125), .16)(p, n); mix(c, (p[:, 1] > 1.387).astype(np.float32) * .6, (.10, .115, .085)); x = np.abs(p[:, 0])
    mix(c, ((np.abs(x - .070) < .010) & (p[:, 2] > .2)).astype(np.float32), (.075, .072, .066)); mix(c, ((np.abs(p[:, 1] - 1.185) < .010) & (x < .098) & (p[:, 2] > .30)).astype(np.float32), (.72, .75, .76)); return c
def c_radio(p, n): c = paint(len(p), (.055, .057, .06), 1); mix(c, ((p[:, 1] > 1.405) & (p[:, 1] < 1.435) & (np.abs(p[:, 0] - .135) < .022) & (p[:, 2] > .30)).astype(np.float32), (1.0, .62, .22)); return c
def c_vest(p, n):
    c = flat((.86, .33, .05), .08)(p, n); y = p[:, 1]; x = np.abs(p[:, 0]); mix(c, ((np.abs(y - 1.08) < .024) | (np.abs(x - .105) < .022)).astype(np.float32), (.78, .80, .74)); return c
def c_phones(p, n): c = paint(len(p), (.055, .056, .06), 1); return c
def c_white(p, n): c = paint(len(p), 1, 0); c[:, :3] *= (1 + .09 * noise(p, 9) + .06 * noise(p, 45))[:, None]; return c

# ------------------------------------------------------------ skin weights
def w_blank(n): return np.zeros((n, len(BONES)), np.float32)
def w_spine(p):
    w = w_blank(len(p)); y = p[:, 1]; a = sstep(1.0, 1.10, y); b = sstep(1.14, 1.27, y); c = sstep(1.455, 1.52, y); d = sstep(1.545, 1.60, y)
    w[:, 0] = 1 - a; w[:, 1] = a * (1 - b); w[:, 2] = b * (1 - c); w[:, 3] = c * (1 - d); w[:, 4] = d; return w
def w_torso(p): q = p.copy(); q[:, 1] = np.minimum(q[:, 1], 1.45); return w_spine(q)
def w_arm(p):
    w = w_blank(len(p)); m = mir(p); L = p[:, 0] < 0; u1 = (EL - SH) / ln(EL - SH); u2 = (WR - EL) / ln(WR - EL); ub = (u1 + u2); ub /= ln(ub)
    e = sstep(-.045, .045, (m - EL) @ ub); h = sstep(-.022, .022, (m - WR) @ u2)
    for s, sel in (("_l", L), ("_r", ~L)): w[sel, B["arm" + s]] = (1 - e)[sel]; w[sel, B["fore" + s]] = (e * (1 - h))[sel]; w[sel, B["hand" + s]] = (e * h)[sel]
    return w
def w_jacket(p):
    k = np.clip(.5 + (f_torso(p) - f_sleeve(p)) / .075, 0, 1); k = k * k * (3 - 2 * k); k = np.where(p[:, 1] < 1.02, (np.abs(p[:, 0]) > .205).astype(np.float32), k); return w_torso(p) * (1 - k[:, None]) + w_arm(p) * k[:, None]
def w_legs(p):
    w = w_blank(len(p)); m = mir(p); r = sstep(-.03, .03, p[:, 0]); y = p[:, 1]; t = 1 - sstep(.80, .985, y + .25 * np.maximum(.0, .05 - np.abs(p[:, 0]))); k = 1 - sstep(.44, .56, y); f = 1 - sstep(.085, .15, y)
    w[:, 0] = 1 - t
    for s, q in (("_l", 1 - r), ("_r", r)): w[:, B["thigh" + s]] = t * (1 - k) * q; w[:, B["shin" + s]] = t * k * (1 - f) * q; w[:, B["foot" + s]] = t * k * f * q
    return w
def w_skirt(p): w = w_legs(p); w2 = w * .55; w2[:, 0] += .45; up = sstep(.88, .98, p[:, 1])[:, None]; sp = w_torso(p); return w2 * (1 - up) + sp * up
def w_one(b):
    def f(p): w = w_blank(len(p)); w[:, B[b]] = 1; return w
    return f

SK, CL = "skin", "cloth"
HB = ((-.14, 1.42, -.15), (.14, 1.90, .16))
# name: (field, paint, weights, bounds, voxel, triangles)
PARTS = {
    "head": (f_head, c_head, w_spine, ((-.10, 1.425, -.13), (.10, 1.79, .12)), .0034, 5200),
    "eyes": (f_eye, c_eye, w_one("head"), ((-.052, 1.65, -.095), (.052, 1.70, -.055)), .0018, 1000),
    "hands": (f_hand, c_white, w_arm, ((-.33, .68, -.16), (.33, .96, .08)), .0040, 2200),
    "jacket_hivis": (f_jacket, c_bands, w_jacket, ((-.35, .82, -.18), (.35, 1.56, .17)), .0062, 7600),
    "jacket": (f_jacket, c_jacket, w_jacket, ((-.35, .82, -.18), (.35, 1.56, .17)), .0062, 6800),
    "pants": (f_pants, c_cloth, w_legs, ((-.23, .11, -.15), (.23, 1.02, .15)), .0070, 3600),
    "boots": (f_boot, c_boot, w_legs, ((-.20, -.01, -.20), (.20, .235, .12)), .0056, 2200),
    "hair_tousled": (h_tousled, c_hair, w_one("head"), HB, .0042, 4200),
    "hair_short": (h_short, c_hair, w_one("head"), HB, .0040, 1800),
    "hair_curly": (h_curly, c_hair, w_one("head"), ((-.17, 1.50, -.15), (.17, 1.84, .18)), .0048, 4600),
    "hair_bun": (h_bun, c_hair, w_one("head"), HB, .0042, 2600),
    "hair_lowbun": (h_lowbun, c_hair, w_one("head"), ((-.14, 1.54, -.13), (.14, 1.82, .19)), .0042, 2400),
    "hair_braid": (h_braid, c_hair, w_spine, ((-.14, 1.10, -.19), (.16, 1.82, .16)), .0044, 4200),
    "hair_bob": (h_bob, c_hair, w_one("head"), ((-.16, 1.54, -.14), (.16, 1.83, .17)), .0044, 3600),
    "brows": (f_brows, c_hair, w_one("head"), ((-.06, 1.68, -.105), (.06, 1.71, -.06)), .0021, 360),
    "beard": (f_beard, c_hair, w_one("head"), ((-.10, 1.53, -.13), (.10, 1.65, .03)), .0036, 1900),
    "moustache": (f_mous, c_hair, w_one("head"), ((-.05, 1.60, -.115), (.05, 1.64, -.06)), .0024, 500),
    "beanie": (f_beanie, c_white, w_one("head"), HB, .0044, 2200),
    "flatcap": (f_flatcap, c_white, w_one("head"), ((-.13, 1.69, -.17), (.13, 1.82, .16)), .0044, 1500),
    "widehat": (f_widehat, c_white, w_one("head"), ((-.20, 1.70, -.20), (.20, 1.87, .21)), .0046, 2000),
    "hijab": (f_hijab, c_white, w_spine, ((-.17, 1.38, -.15), (.17, 1.82, .16)), .0048, 4200),
    "scarf": (f_scarf, c_white, w_torso, ((-.16, 1.27, -.17), (.16, 1.57, .16)), .0044, 3600),
    "bag": (f_bag, c_bag, w_torso, ((-.21, 1.02, .10), (.21, 1.48, .34)), .0062, 2400),
    "bedroll": (f_roll, flat((.36, .27, .17), .14), w_torso, ((-.20, 1.43, .13), (.20, 1.57, .28)), .0056, 1100),
    "straps": (f_straps, flat((.085, .083, .078), .12), w_jacket, ((-.22, .98, -.18), (.22, 1.52, .16)), .0052, 2600),
    "radio": (f_radio, c_radio, w_torso, ((.08, 1.32, .25), (.19, 1.92, .33)), .0026, 700),
    "phones": (f_phones, c_phones, w_one("head"), ((-.13, 1.60, -.05), (.13, 1.81, .08)), .0032, 1800),
    "phones_neck": (lambda p: f_phones(p, True), c_phones, w_torso, ((-.13, 1.44, -.15), (.13, 1.57, .13)), .0032, 1900),
    "mic": (f_mic, c_phones, w_one("head"), ((-.12, 1.59, -.13), (-.02, 1.65, .01)), .0016, 300),
    "glasses": (f_glasses, flat((.10, .07, .045), .0), w_one("head"), ((-.095, 1.64, -.125), (.095, 1.70, .02)), .0013, 1500),
    "goggles": (f_goggles, flat((.20, .13, .075), .15), w_one("head"), ((-.12, 1.69, -.14), (.12, 1.78, .14)), .0032, 1700),
    "vest": (f_vest, c_vest, w_jacket, ((-.23, .88, -.18), (.23, 1.48, .17)), .0062, 2600),
    "apron": (f_apron, flat((.20, .125, .085), .10), w_skirt, ((-.21, .58, -.20), (.21, 1.50, .03)), .0062, 2400),
    "coat": (f_coat, c_white, w_skirt, ((-.26, .54, -.22), (.26, .99, .22)), .0060, 2600),
    "satchel": (f_satchel, flat((.27, .165, .085), .14), w_torso, ((-.22, .82, -.18), (.29, 1.52, .18)), .0060, 2400),
    "stethoscope": (f_steth, flat((.05, .055, .06), 0.), w_torso, ((-.12, 1.22, -.18), (.12, 1.55, .13)), .0030, 1500),
    "cane": (f_cane, flat((.20, .115, .06), .1), w_one("hand_r"), ((.22, -.01, -.16), (.36, .85, .02)), .0044, 500),
}
BODY = [f_head, f_jacket, f_pants, f_hand, f_boot]

def grid_eval(f, lo, hi, h):
    ax = [np.arange(lo[i], hi[i] + h, h, np.float32) for i in range(3)]; out = np.empty([len(a) for a in ax], np.float32)
    for i in range(0, len(ax[0]), 16): out[i:i + 16] = f(np.stack(np.meshgrid(ax[0][i:i + 16], ax[1], ax[2], indexing="ij"), -1))
    return out
def build(name):
    f, col, wf, (lo, hi), h, target = PARTS[name]
    g = grid_eval(f, lo, hi, h); g = np.pad(g, 1, constant_values=.05)
    v, t, _, _ = marching_cubes(g, 0, spacing=(h, h, h)); v = v.astype(np.float32) + V(*lo) - h
    if len(t) > target: v, t = fast_simplification.simplify(v, t.astype(np.int32), 1 - target / len(t), agg=4)
    v = v.astype(np.float32); e = h * .6; n = np.empty_like(v)
    for i in range(3): d = np.zeros(3, np.float32); d[i] = e; n[:, i] = f(v + d) - f(v - d)
    n /= np.maximum(ln(n), 1e-9)[:, None]
    # triangles must agree with the field's outside (Godot: clockwise front)
    gn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); flip = (gn * n[t].mean(1)).sum(1) > 0; t[flip] = t[flip][:, ::-1]
    ao = np.ones(len(v), np.float32); allf = BODY if f in BODY else BODY + [f]
    for s, k in ((.012, .35), (.035, .35), (.09, .40)):
        q = v + n * s; d = np.min([b(q) for b in allf], 0); ao -= k * np.clip(1 - d / s, 0, 1)
    ao = np.clip(ao * 1.08 + .05, .12, 1)
    w = wf(v); idx = np.argsort(-w, 1)[:, :4]; ww = np.take_along_axis(w, idx, 1); ww /= ww.sum(1, keepdims=True); idx[ww == 0] = 0
    c = np.clip(col(v, n), 0, 1); a = np.arctan2(v[:, 0], v[:, 2])
    with open(os.path.join(OUT, name + ".part"), "wb") as o:
        o.write(struct.pack("<2I", len(v), t.size))
        for arr, ty in ((v, "<f4"), (n, "<f4"), (c, "<f4"), (np.stack([ao, ao], 1), "<f4"), (np.stack([a * .16, v[:, 1]], 1), "<f4"), (idx, "<i4"), (ww, "<f4"), (t, "<i4")): o.write(arr.astype(ty).tobytes())
    return "%-14s %5d tris" % (name, len(t))
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True); names = sys.argv[2:] or list(PARTS)
    with ProcessPoolExecutor(4) as ex:
        for r in ex.map(build, names): print(r)
