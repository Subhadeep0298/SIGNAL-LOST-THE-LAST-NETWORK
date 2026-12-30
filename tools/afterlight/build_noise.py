"""Tiling cloud noise for the sky, rust and puddles:
assets/shaders/clouds.png and puddles.png.
Usage: python3 tools/afterlight/build_noise.py [out dir]"""
import os, sys
import numpy as np
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "../../assets/shaders")

def fbm(size, seed, base, octaves, contrast):
    g = np.random.default_rng(seed); out = np.zeros((size, size)); amp = 1.0
    for o in range(octaves):
        n = base * 2 ** o
        if n > size: break
        lat = g.random((n, n)); c = np.arange(size) * n / size
        i = c.astype(int); t = c - i; t = t * t * (3 - 2 * t); j = (i + 1) % n
        a = lat[i][:, i] * (1 - t)[None] + lat[i][:, j] * t[None]
        b = lat[j][:, i] * (1 - t)[None] + lat[j][:, j] * t[None]
        out += amp * (a * (1 - t)[:, None] + b * t[:, None]); amp *= 0.5
    out = (out - out.min()) / (out.max() - out.min())
    return np.clip((out - 0.5) * contrast + 0.5, 0, 1)

for name, args in (("clouds", (512, 5, 4, 7, 1.25)), ("puddles", (256, 9, 5, 4, 1.0))):
    Image.fromarray((fbm(*args) * 255).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))
