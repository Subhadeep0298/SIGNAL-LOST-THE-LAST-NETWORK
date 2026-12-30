"""Cuts the Afterlight atlases into separate 512 px tiles, makes the ground and
wall tiles repeat without seams, adds fine grain, and bakes normal maps.
Usage: python3 tools/afterlight/build_textures.py <dir with materials.png, details.png>"""
import sys, os, json
import numpy as np
from PIL import Image, ImageFilter
from concurrent.futures import ThreadPoolExecutor
SRC = sys.argv[1]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "afterlight")
cells = json.load(open(os.path.join(ROOT, "city.json")))["cells"]
N = 512
# Regular patterns (bricks, tiles, ribs) lose their rhythm if blended across the
# middle, so only irregular surfaces get the wide blend. The rest get a thin one.
WIDE = {"tar", "cast", "oxide", "steel", "grass", "ballast", "stone", "earth", "stucco", "sea"}
FACADE_FROM = 16
STRONG = {"tar": 3.2, "brick": 3.4, "grass": 3.0, "ballast": 4.0, "stone": 4.0, "earth": 2.6, "paver": 3.0, "deck": 3.0, "sea": 3.5, "tin": 3.0}

def seamless(a, band):
    """Cross-fades each edge with the opposite side."""
    for ax in (0, 1):
        a = np.moveaxis(a, ax, 0)
        n = a.shape[0]; core = n - band
        w = np.linspace(0, 1, band)[:, None, None]; w = w * w * (3 - 2 * w)
        out = a[:core].copy()
        out[:band] = a[:band] * w + a[core:] * (1 - w)
        a = np.moveaxis(out, 0, ax)
    return a

def blur(a, r):
    k = np.exp(-0.5 * (np.arange(-3 * r, 3 * r + 1) / r) ** 2); k /= k.sum()
    pad = 3 * r
    for ax in (0, 1):
        p = np.concatenate([np.take(a, range(-pad, 0), ax), a, np.take(a, range(pad), ax)], ax)
        a = np.apply_along_axis(lambda v: np.convolve(v, k, "valid"), ax, p)
    return a

def one(i):
    name = cells[i]
    im = ATLAS[i // 16]; w, h = im.size[0] / 4, im.size[1] / 4
    k = i % 16; x, y = round(k % 4 * w) + 3, round(k // 4 * h) + 3
    a = np.asarray(im.crop((x, y, x + int(w) - 6, y + int(h) - 6)).convert("RGB"), np.float32)
    if i < FACADE_FROM:
        a = seamless(a, 70 if name in WIDE else 14)
    img = Image.fromarray(a.clip(0, 255).astype(np.uint8)).resize((N, N), Image.LANCZOS)
    a = np.asarray(img.filter(ImageFilter.UnsharpMask(1.4, 70, 2)), np.float32)
    rng = np.random.default_rng(i)
    a = (a + rng.normal(0, 3.2 if i < 16 else 1.5, (N, N, 1))).clip(0, 255)
    Image.fromarray(a.astype(np.uint8)).save(os.path.join(ROOT, "tex", name + ".png"), optimize=True)
    # Height from brightness at three scales: fine grain, joints, large forms.
    L = a @ np.array([.3, .59, .11], np.float32) / 255
    H = 0.35 * blur(L, 1) + 0.4 * blur(L, 3) + 0.6 * blur(L, 8)
    s = STRONG.get(name, 2.0 if i < 16 else 1.6) * 6
    dx = (np.roll(H, -1, 1) - np.roll(H, 1, 1)) * s; dy = (np.roll(H, -1, 0) - np.roll(H, 1, 0)) * s
    nrm = np.stack([-dx, dy, np.ones_like(H)], -1); nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    Image.fromarray(((nrm * .5 + .5) * 255).astype(np.uint8)).resize((256, 256), Image.BOX).save(os.path.join(ROOT, "tex", name + "_n.png"), optimize=True)

ATLAS = [Image.open(os.path.join(SRC, f)) for f in ("materials.png", "details.png")]
for im in ATLAS: im.load()
with ThreadPoolExecutor(4) as ex: list(ex.map(one, range(32)))
for f in ("faces", "studio"):
    Image.open(os.path.join(SRC, f + ".png")).convert("RGB").save(os.path.join(ROOT, f + ".webp"), quality=92)
