#!/usr/bin/env python3
"""Generates the tileable PBR texture sets in assets/textures.

Every set has three 512x512 maps that tile seamlessly:
  <name>_albedo.png   base colour (sRGB)
  <name>_normal.png   tangent-space normal map (OpenGL / Y+ convention, as Godot expects)
  <name>_orm.png      R = ambient occlusion, G = roughness, B = metallic

All noise is built in the frequency domain or with wrap-around indexing, so
the edges match exactly. Run from the project root:

    python3 tools/gen_textures.py
"""
import os
import numpy as np
from PIL import Image

N = 512
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures")
rng = np.random.default_rng(1203)


# ---------------------------------------------------------------- noise helpers

def fnoise(freq, size=N, aniso=(1.0, 1.0)):
    """Tileable band-limited noise in [0,1]. freq ~ number of features across the tile."""
    white = rng.standard_normal((size, size))
    fy = np.fft.fftfreq(size)[:, None] * size / aniso[0]
    fx = np.fft.fftfreq(size)[None, :] * size / aniso[1]
    r = np.sqrt(fx * fx + fy * fy)
    filt = np.exp(-(r / max(freq, 0.5)) ** 2)
    out = np.real(np.fft.ifft2(np.fft.fft2(white) * filt))
    out -= out.min()
    out /= max(out.max(), 1e-9)
    return out


def fbm(base, octaves=5, gain=0.5, size=N, aniso=(1.0, 1.0)):
    acc = np.zeros((size, size))
    amp, tot, f = 1.0, 0.0, base
    for _ in range(octaves):
        acc += fnoise(f, size, aniso) * amp
        tot += amp
        amp *= gain
        f *= 2.0
    return acc / tot


def blur(a, radius):
    """Tileable gaussian blur via FFT."""
    size = a.shape[0]
    fy = np.fft.fftfreq(size)[:, None]
    fx = np.fft.fftfreq(size)[None, :]
    filt = np.exp(-2 * (np.pi * radius) ** 2 * (fx * fx + fy * fy))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * filt))


def cracks(count, length, size=N, width=1.2):
    """Random-walk crack lines drawn with wrap-around. Returns 0..1 mask."""
    m = np.zeros((size, size))
    for _ in range(count):
        x, y = rng.uniform(0, size, 2)
        ang = rng.uniform(0, np.pi * 2)
        for _ in range(int(length)):
            ang += rng.normal(0, 0.35)
            x = (x + np.cos(ang)) % size
            y = (y + np.sin(ang)) % size
            m[int(y), int(x)] = 1.0
            if rng.random() < 0.01:
                ang += rng.choice([-1, 1]) * 1.1
    return np.clip(blur(m, width) * 6.0, 0, 1)


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5
    nx = -dx * strength
    ny = dy * strength  # OpenGL convention: green points up (image rows go down)
    nz = np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / ln, ny / ln, nz / ln], axis=-1)
    return (n * 0.5 + 0.5)


def ao_from_height(h, radius=6.0, strength=1.6):
    cav = h - blur(h, radius)
    return np.clip(1.0 + cav * strength - 0.0, 0.35, 1.0)


def save(name, albedo, height, rough, metal, nstrength, ao_strength=1.6, ao=None):
    os.makedirs(OUT, exist_ok=True)
    a = np.clip(albedo, 0, 1)
    if a.ndim == 2:
        a = np.stack([a, a, a], -1)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGB").save(os.path.join(OUT, f"{name}_albedo.png"), optimize=True)
    n = normal_from_height(height, nstrength)
    Image.fromarray((n * 255 + 0.5).astype(np.uint8), "RGB").save(os.path.join(OUT, f"{name}_normal.png"), optimize=True)
    if ao is None:
        ao = ao_from_height(height, strength=ao_strength)
    orm = np.stack([np.clip(ao, 0, 1), np.clip(rough, 0.02, 1), np.clip(metal, 0, 1)], -1)
    Image.fromarray((orm * 255 + 0.5).astype(np.uint8), "RGB").save(os.path.join(OUT, f"{name}_orm.png"), optimize=True)
    print("wrote", name)


def tint(gray, color):
    c = np.array(color)[None, None, :]
    return gray[..., None] * c


def lerp(a, b, t):
    if np.ndim(t) == 2 and np.ndim(a) == 3:
        t = t[..., None]
    return a + (b - a) * t


yy, xx = np.mgrid[0:N, 0:N].astype(float)

# ---------------------------------------------------------------- concrete (cast, stained)

def gen_concrete():
    base = fbm(3, 6)
    grain = fnoise(180)
    stains = fbm(2, 4)
    pores = (fnoise(140) > 0.78).astype(float)
    cr = cracks(3, 200, width=0.8) * 0.6
    h = base * 0.6 + grain * 0.25 - pores * 0.25 - cr * 0.7
    g = 0.62 + (base - 0.5) * 0.18 + (grain - 0.5) * 0.08 - np.clip(stains - 0.55, 0, 1) * 0.5 - cr * 0.1 - pores * 0.08
    albedo = tint(g, (1.0, 0.985, 0.96))
    rough = 0.8 + (grain - 0.5) * 0.2 - np.clip(stains - 0.6, 0, 1) * 0.6
    save("concrete", albedo, h, rough, np.zeros_like(h), 3.0)


# ---------------------------------------------------------------- brick (running bond, grimy)

def gen_brick():
    rows, cols = 12, 4
    bh, bw = N / rows, N / cols
    row = (yy // bh).astype(int)
    offset = (row % 2) * bw * 0.5
    lx = (xx + offset) % bw
    ly = yy % bh
    col = (((xx + offset) // bw).astype(int)) % cols
    mortar_w = 3.0
    edge = np.minimum(np.minimum(lx, bw - lx), np.minimum(ly, bh - ly))
    mortar = np.clip(1.0 - (edge - mortar_w * 0.5) / 2.0, 0, 1)
    # per-brick random tone
    tone = np.zeros((rows, cols))
    tone[:] = rng.uniform(-1, 1, (rows, cols))
    bt = tone[row % rows, col]
    rough_n = fnoise(120)
    chips = (fnoise(60) > 0.8).astype(float) * (edge < 6)
    soot = np.clip(fbm(2, 5) * 1.4 - 0.55, 0, 1)
    streak = blur(fnoise(40, aniso=(8, 1)), 2) * np.clip(1 - yy / N * 0.5, 0, 1)
    brick_col = np.array([0.55, 0.27, 0.19])
    c = brick_col[None, None, :] * (1.0 + bt[..., None] * 0.18 + (rough_n[..., None] - 0.5) * 0.25)
    c = lerp(c, np.array([0.42, 0.40, 0.37])[None, None, :] * (0.8 + rough_n[..., None] * 0.3), mortar)
    c = c * (1.0 - soot[..., None] * 0.55) * (1.0 - streak[..., None] * 0.3)
    h = (1.0 - mortar) * 0.8 + rough_n * 0.2 - chips * 0.4
    rough = 0.9 - (1 - mortar) * 0.05 + (rough_n - 0.5) * 0.1
    save("brick", c, h, rough, np.zeros_like(h), 4.0, 2.2)


# ---------------------------------------------------------------- wet asphalt with puddles

def gen_asphalt():
    agg = fnoise(220)
    agg2 = fnoise(90)
    big = fbm(2, 5)
    stones = (agg > 0.72).astype(float) * 0.5 + (agg2 > 0.8) * 0.3
    cr = cracks(3, 220, width=0.8) * 0.6
    patch = (fbm(1.5, 3) > 0.62).astype(float)
    patch = blur(patch, 2)
    puddle_n = fbm(2.5, 5)
    puddle = np.clip((puddle_n - 0.68) * 7.0, 0, 1)
    g = 0.22 + stones * 0.1 + (big - 0.5) * 0.06 - cr * 0.05 - patch * 0.04
    g = g * (1.0 - puddle * 0.15)
    albedo = tint(g, (0.96, 0.97, 1.0))
    h = stones * 0.5 + agg * 0.3 - cr * 0.3
    h = h * (1 - puddle)  # water fills the dips: flat surface
    rough = 0.62 + (agg - 0.5) * 0.25 - (big - 0.5) * 0.2
    rough = lerp(rough, 0.12, puddle)
    rough = lerp(rough, 0.75, patch * 0.4)
    ao = np.clip(ao_from_height(h, strength=1.2) + puddle, 0, 1)
    save("asphalt", albedo, h, rough, np.zeros_like(h), 3.5, ao=ao)


# ---------------------------------------------------------------- paving slabs (sidewalk)

def gen_paving():
    s = N / 4
    lx, ly = xx % s, yy % s
    edge = np.minimum(np.minimum(lx, s - lx), np.minimum(ly, s - ly))
    gap = np.clip(1.0 - (edge - 1.5) / 2.0, 0, 1)
    tiles = rng.uniform(-1, 1, (4, 4))
    tt = tiles[(yy // s).astype(int) % 4, (xx // s).astype(int) % 4]
    grain = fnoise(200)
    dirt = fbm(3, 5)
    wet = np.clip((fbm(2, 4) - 0.5) * 4, 0, 1)
    g = 0.5 + tt * 0.05 + (grain - 0.5) * 0.12 - np.clip(dirt - 0.55, 0, 1) * 0.6
    g = lerp(g, 0.12, gap)
    g = g * (1 - wet * 0.3)
    albedo = tint(g, (0.98, 0.97, 0.95))
    h = (1 - gap) * 0.7 + grain * 0.2 + tt * 0.05
    rough = 0.78 + (grain - 0.5) * 0.2
    rough = lerp(rough, 0.2, wet)
    save("paving", albedo, h, rough, np.zeros_like(h), 4.0, 2.0)


# ---------------------------------------------------------------- wood planks

def gen_wood():
    planks = 5
    pw = N / planks
    pi = (xx // pw).astype(int)
    lx = xx % pw
    gap = np.clip(1.0 - (np.minimum(lx, pw - lx) - 1.0) / 1.5, 0, 1)
    tones = rng.uniform(-1, 1, planks)
    pt = tones[pi % planks]
    grain = np.zeros((N, N))
    for k in range(planks):
        g = fnoise(30, aniso=(10.0, 0.6))
        grain = np.where(pi == k, g, grain)
    rings = np.sin(grain * 60.0) * 0.5 + 0.5
    fine = fnoise(160, aniso=(6.0, 1.0))
    wood = np.array([0.46, 0.31, 0.19])
    c = wood[None, None, :] * (0.85 + pt[..., None] * 0.12 + rings[..., None] * 0.18 + (fine[..., None] - 0.5) * 0.15)
    wear = np.clip(fbm(3, 4) - 0.6, 0, 1) * 1.5
    c = c * (1 - wear[..., None] * 0.3)
    c = lerp(c, np.array([0.05, 0.04, 0.03])[None, None, :], gap)
    h = rings * 0.2 + fine * 0.2 + (1 - gap) * 0.6
    rough = 0.62 + rings * 0.1 + (fine - 0.5) * 0.1 + wear * 0.2
    save("wood", c, h, rough, np.zeros_like(h), 3.0)


# ---------------------------------------------------------------- painted metal, scratched, with rust

def gen_painted_metal():
    chips = np.clip((fbm(4, 6) - 0.68) * 8, 0, 1)
    rust = np.clip((fbm(3, 6) - 0.68) * 5, 0, 1)
    scratches = np.zeros((N, N))
    for _ in range(18):
        x, y = rng.uniform(0, N, 2)
        ang = rng.uniform(0, np.pi)
        ln = rng.uniform(8, 40)
        for t in np.linspace(0, ln, int(ln * 1.5)):
            scratches[int((y + np.sin(ang) * t) % N), int((x + np.cos(ang) * t) % N)] = 1
    scratches = np.clip(blur(scratches, 0.6) * 2.5, 0, 1) * 0.6
    orange_peel = fnoise(200)
    grime = fbm(2, 5)
    paint = 0.76 + (orange_peel - 0.5) * 0.04 - np.clip(grime - 0.5, 0, 1) * 0.15
    c = tint(paint, (1, 1, 1))
    bare = np.maximum(chips * 0.8, scratches)
    c = lerp(c, np.array([0.55, 0.55, 0.56])[None, None, :], bare)
    rust_col = np.array([0.36, 0.17, 0.08])[None, None, :] * (0.7 + fnoise(150)[..., None] * 0.6)
    c = lerp(c, rust_col, rust)
    h = orange_peel * 0.05 - bare * 0.3 + rust * (fnoise(120) * 0.6)
    rough = 0.45 + (grime - 0.5) * 0.3
    rough = lerp(rough, 0.35, bare)
    rough = lerp(rough, 0.9, rust)
    metal = np.clip(bare * (1 - rust), 0, 1)
    save("painted_metal", c, h, rough, metal, 3.0, 1.2)


# ---------------------------------------------------------------- brushed / galvanised steel

def gen_steel():
    brushed = fnoise(250, aniso=(30.0, 0.5))
    spangle = fnoise(50)
    grime = fbm(2.5, 5)
    rust = np.clip((fbm(3, 6) - 0.66) * 5, 0, 1)
    g = 0.68 + (brushed - 0.5) * 0.08 + (spangle - 0.5) * 0.06 - np.clip(grime - 0.5, 0, 1) * 0.4
    c = tint(g, (0.98, 1.0, 1.02))
    rust_col = np.array([0.33, 0.16, 0.08])[None, None, :]
    c = lerp(c, rust_col, rust)
    h = brushed * 0.1 + rust * 0.3
    rough = 0.32 + (brushed - 0.5) * 0.15 + np.clip(grime - 0.5, 0, 1) * 0.5
    rough = lerp(rough, 0.9, rust)
    metal = 1.0 - rust
    save("steel", c, h, rough, metal, 2.0, 1.0)


# ---------------------------------------------------------------- weathered facade (stucco / precast with rain streaks)

def gen_facade():
    panels = 2
    s = N / panels
    lx, ly = xx % s, yy % s
    edge = np.minimum(np.minimum(lx, s - lx), np.minimum(ly, s - ly))
    joint = np.clip(1.0 - (edge - 1.0) / 1.5, 0, 1)
    base = fbm(3, 6)
    stucco = fnoise(170)
    streaks = blur(fnoise(60, aniso=(14.0, 0.8)), 1.5)
    streaks = np.clip((streaks - 0.45) * 2.5, 0, 1)
    dirt = np.clip(fbm(2, 4) - 0.45, 0, 1)
    g = 0.66 + (base - 0.5) * 0.15 + (stucco - 0.5) * 0.1 - streaks * 0.25 - dirt * 0.4 - joint * 0.3
    albedo = tint(g, (1.0, 0.99, 0.97))
    h = stucco * 0.35 + base * 0.2 - joint * 0.6
    rough = 0.88 + (stucco - 0.5) * 0.1 - streaks * 0.25
    save("facade", albedo, h, rough, np.zeros_like(h), 3.5)


# ---------------------------------------------------------------- corrugated sheet metal (shutters, awnings, roofs)

def gen_corrugated():
    ridges = np.sin(xx / N * np.pi * 2 * 16) * 0.5 + 0.5
    grime = fbm(2, 5)
    rust = np.clip((fbm(3, 6) - 0.6) * 4, 0, 1)
    drip = blur(fnoise(70, aniso=(12.0, 0.6)), 1.0)
    g = 0.62 + ridges * 0.08 - np.clip(grime - 0.5, 0, 1) * 0.4 - drip * 0.1
    c = tint(g, (1, 1, 1))
    c = lerp(c, np.array([0.38, 0.19, 0.09])[None, None, :] * (0.8 + drip[..., None] * 0.4), rust)
    h = ridges * 1.0 + rust * fnoise(150) * 0.2
    rough = 0.5 + rust * 0.4 + np.clip(grime - 0.5, 0, 1) * 0.3
    metal = 0.75 * (1 - rust)
    save("corrugated", c, h, rough, metal, 6.0, 0.8)


# ---------------------------------------------------------------- fabric (canvas / cordura / denim weave)

def gen_fabric():
    k = 2 * np.pi * 96 / N
    warp = np.sin(xx * k) * 0.5 + 0.5
    weft = np.sin(yy * k) * 0.5 + 0.5
    checker = ((np.floor(xx * 96 / N) + np.floor(yy * 96 / N)) % 2)
    weave = np.where(checker > 0, warp, weft)
    fuzz = fnoise(220)
    blot = fbm(3, 4)
    g = 0.78 + (weave - 0.5) * 0.12 + (fuzz - 0.5) * 0.08 - np.clip(blot - 0.55, 0, 1) * 0.4
    c = tint(g, (1, 1, 1))
    h = weave * 0.6 + fuzz * 0.3
    rough = 0.9 + (fuzz - 0.5) * 0.1
    save("fabric", c, h, rough, np.zeros_like(h), 2.5, 1.0)


# ---------------------------------------------------------------- grunge plastic / rubber (generic, tinted per object)

def gen_plastic():
    micro = fnoise(220)
    grime = fbm(2.5, 5)
    scuffs = np.clip((fnoise(40, aniso=(1.0, 6.0)) - 0.7) * 5, 0, 1)
    g = 0.8 + (micro - 0.5) * 0.04 - np.clip(grime - 0.5, 0, 1) * 0.45 - scuffs * 0.1
    c = tint(g, (1, 1, 1))
    h = micro * 0.05 + scuffs * 0.1
    rough = 0.5 + np.clip(grime - 0.5, 0, 1) * 0.6 + scuffs * 0.2
    save("plastic", c, h, rough, np.zeros_like(h), 1.5, 0.6)


# ---------------------------------------------------------------- tower lattice: galvanised steel with rust bleeding

def gen_rusty():
    rust = fbm(3, 6)
    flakes = (fnoise(160) > 0.7).astype(float)
    pits = fnoise(200)
    c = np.array([0.42, 0.22, 0.11])[None, None, :] * (0.6 + rust[..., None] * 0.6 + flakes[..., None] * 0.2)
    clean = np.clip((fbm(2, 5) - 0.55) * 4, 0, 1)
    c = lerp(c, np.array([0.5, 0.5, 0.5])[None, None, :], clean)
    h = rust * 0.4 + flakes * 0.3 + pits * 0.2
    rough = lerp(0.88 + (pits - 0.5) * 0.1, 0.45, clean)
    metal = clean * 0.9
    save("rusty", c, h, rough, metal, 4.0, 1.5)


if __name__ == "__main__":
    gen_concrete()
    gen_brick()
    gen_asphalt()
    gen_paving()
    gen_wood()
    gen_painted_metal()
    gen_steel()
    gen_facade()
    gen_corrugated()
    gen_fabric()
    gen_plastic()
    gen_rusty()
