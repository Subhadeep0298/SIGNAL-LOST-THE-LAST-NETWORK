"""Sculpts the street's abandoned car and van from signed distance fields.

Vertex colour rgb = paint, alpha = 1 where the paint is fixed (tyres, lamps) and
0 where it is bodywork that takes the shader's `base`. UV.x = baked ambient
occlusion, UV.y = 1 on glass. Faces -Z, metres, wheels on y = 0.

Usage: python3 tools/vehicles/build_vehicles.py <out dir>
then:  godot --headless --path . --script res://tools/vehicles/import_vehicles.gd -- <out dir>
Needs: numpy, scikit-image, fast-simplification."""
import os, struct, sys
import numpy as np
from skimage.measure import marching_cubes
import fast_simplification

OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/vehicles"
F = np.float32

def poly(z, y, pts):
    """Signed distance to a closed polygon in the side view."""
    pts = np.array(pts, F); d = np.full(z.shape, 1e9, F); s = np.ones(z.shape, F)
    j = len(pts) - 1
    for i in range(len(pts)):
        e = pts[j] - pts[i]; wz, wy = z - pts[i][0], y - pts[i][1]
        t = np.clip((wz * e[0] + wy * e[1]) / (e @ e), 0, 1)
        d = np.minimum(d, (wz - e[0] * t) ** 2 + (wy - e[1] * t) ** 2)
        c1, c2, c3 = y >= pts[i][1], y < pts[j][1], e[0] * wy > e[1] * wz
        s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s); j = i
    return s * np.sqrt(d)
def smax(a, b, k):
    h = np.clip(.5 - .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h + k * h * (1 - h)
def smin(a, b, k): return -smax(-a, -b, k)
def rbox(p, c, h, r):
    q = np.abs(p - np.array(c, F)) - (np.array(h, F) - r)
    return np.sqrt((np.maximum(q, 0) ** 2).sum(-1)) + np.minimum(q.max(-1), 0) - r
def cylx(p, c, r, w, k=.02):
    a = np.hypot(p[..., 1] - c[1], p[..., 2] - c[2]) - r; b = np.abs(p[..., 0] - c[0]) - w
    return smax(a, b, k)
def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

class Vehicle:
    def wheel(self, p, m):
        d = np.full(p.shape[:-1], 9., F)
        for i, z in enumerate(self.axles):
            w = cylx(m, (self.track, self.R, z), self.R, .105, .035)
            w = smax(w, -cylx(m, (self.track + .115, self.R, z), self.R * .66, .045, .01), .01)      # rim dish
            w = smin(w, cylx(m, (self.track + .06, self.R, z), self.R * .2, .035, .01), .02)          # hub
            for k in range(6):
                a = k * np.pi / 3; cy, cz = self.R + np.sin(a) * self.R * .42, z + np.cos(a) * self.R * .42
                w = np.maximum(w, -(np.maximum(np.hypot(m[..., 1] - cy, m[..., 2] - cz) - self.R * .10, .03 - (m[..., 0] - self.track))))
            if i == 1 and self.missing: w = np.where(p[..., 0] > 0, 9., w)
            d = np.minimum(d, w)
        return np.maximum(d, -p[..., 1])
    def shell(self, p, m, grow=0.):
        y, z = p[..., 1], p[..., 2]
        prof = poly(z, y, self.side) - grow
        half = np.interp(y, self.wy, self.wx) - .10 * step(self.zf + .55, self.zf, z) - .06 * step(self.zb - .5, self.zb, z)
        return smax(prof, (m[..., 0] - half - grow) * .96, .07)
    def windows(self, p, m):
        """Negative inside a pane, from the side, front or back."""
        x, y, z = m[..., 0], p[..., 1], p[..., 2]
        s = np.min([poly(z, y, q) for q in self.panes], 0)
        s = np.where(x > self.pane_x, s, 9.)
        half = np.interp(y, self.wy, self.wx) - .11
        f = np.maximum(np.maximum(self.fy[0] - y, y - self.fy[1]), x - half); f = np.where(z < self.fz, f, 9.)
        b = np.maximum(np.maximum(self.by[0] - y, y - self.by[1]), x - half); b = np.where(z > self.bz, b, 9.)
        return np.minimum(s, np.minimum(f, b))
    def field(self, p):
        m = p.copy(); m[..., 0] = np.abs(m[..., 0]); x, y, z = m[..., 0], p[..., 1], p[..., 2]
        d = self.shell(p, m)
        d = d + .022 * step(.004, -.010, self.windows(p, m))
        for s in self.seams: d = d + .010 * np.exp(-((z - s[0]) / .010) ** 2) * (x > .5) * (y > s[1]) * (y < s[2])
        d = d + .008 * np.exp(-((y - self.crease) / .018) ** 2) * (x > .5)
        for zc in self.axles:
            d = smax(d, -(np.maximum(np.hypot(y - self.R - .02, z - zc) - self.R - .055, .50 - x)), .025)
        d = np.minimum(d, self.extra(p, m))
        return np.minimum(d, self.wheel(p, m))
    def paint(self, p):
        m = p.copy(); m[..., 0] = np.abs(m[..., 0]); n = len(p)
        c = np.ones((n, 4), F); c[:, 3] = 0; gl = np.zeros(n, F)
        def put(mask, col): c[mask] = (*col, 1.)
        body = np.abs(self.shell(p, m)) < .05
        gmask = body & (self.windows(p, m) < .001); put(gmask, (.055, .075, .09)); gl[gmask] = 1
        put(body & ~gmask & (self.windows(p, m) < .028), (.03, .03, .032))
        put(p[:, 1] < self.sill, (.05, .05, .05))
        self.details(p, m, put)
        for i, zc in enumerate(self.axles):
            r = np.hypot(p[:, 1] - self.R, p[:, 2] - zc)
            put((r < self.R + .05) & (m[:, 0] < self.track - .11) & (p[:, 1] < self.R * 2 + .1), (.02, .02, .022))
            w = (r < self.R + .004) & (np.abs(m[:, 0] - self.track) < .125) & (self.wheel(p, m) < .01)
            put(w, (.035, .035, .037)); put(w & (r < self.R * .655), (.36, .36, .36))
        return c, gl

class Car(Vehicle):
    R, track, axles, missing = .31, .74, (-1.28, 1.30), True
    zf, zb, sill, crease = -2.12, 2.12, .27, .72
    side = [(-2.06, .30), (-2.12, .60), (-2.02, .76), (-1.05, .90), (-.36, 1.36), (-.10, 1.41), (.72, 1.40), (.95, 1.35), (1.52, .97), (2.06, .92), (2.12, .60), (2.05, .32), (1.6, .24), (-1.6, .24)]
    wy, wx = (.2, .45, .72, .92, 1.36, 1.45), (.79, .85, .87, .83, .62, .57)
    panes = [[(-.72, .97), (-.24, 1.29), (.24, 1.32), (.24, .97)], [(.33, .97), (.33, 1.32), (.80, 1.31), (1.16, 1.02), (1.12, .97)]]
    pane_x, fy, fz, by, bz = .5, (.96, 1.33), -.38, (1.02, 1.32), .93
    seams = [(-.78, .3, .97), (.285, .3, .97), (1.13, .62, .97)]
    def extra(self, p, m):
        d = rbox(p, (0, .43, -2.10), (.80, .075, .07), .03)                                    # bumpers
        d = np.minimum(d, rbox(p, (0, .45, 2.10), (.80, .08, .07), .03))
        d = np.minimum(d, rbox(m, (.60, .655, -2.02), (.16, .062, .075), .02))                 # lamps
        d = np.minimum(d, rbox(m, (.64, .73, 2.045), (.14, .075, .05), .015))
        d = np.minimum(d, rbox(p, (0, .655, -2.065), (.40, .050, .035), .01) + .006 * np.sin(p[..., 1] * 210))
        d = np.minimum(d, rbox(m, (.93, .99, -.60), (.075, .05, .04), .02))                    # mirrors
        d = np.minimum(d, rbox(m, (.86, .83, .16), (.022, .014, .06), .008))                   # handles
        d = np.minimum(d, rbox(m, (.86, .83, 1.03), (.022, .014, .06), .008))
        d = np.minimum(d, rbox(p, (0, .60, 2.12), (.24, .055, .012), .005))
        return np.minimum(d, rbox(p, (.68, .13, 1.30), (.13, .13, .20), .01))                  # block for the lost wheel
    def details(self, p, m, put):
        near = lambda c, h: (np.abs(p - np.array(c, F)) < np.array(h, F) + .006).all(1)
        nm = lambda c, h: (np.abs(m - np.array(c, F)) < np.array(h, F) + .006).all(1)
        put(near((0, .43, -2.12), (.80, .08, .08)), (.12, .12, .125)); put(near((0, .45, 2.12), (.80, .085, .08)), (.12, .12, .125))
        put(near((0, .655, -2.09), (.41, .05, .04)), (.04, .04, .042)); put(nm((.60, .655, -2.06), (.16, .062, .06)), (.62, .64, .62))
        put(nm((.64, .73, 2.08), (.14, .075, .05)), (.36, .03, .025)); put(near((0, .60, 2.125), (.24, .055, .014)), (.62, .60, .50))
        put(nm((.88, .83, .16), (.016, .014, .06)), (.05, .05, .05)); put(nm((.88, .83, 1.03), (.016, .014, .06)), (.05, .05, .05))
        put(near((.68, .13, 1.30), (.13, .13, .20)), (.36, .35, .33))

class Van(Vehicle):
    R, track, axles, missing = .36, .92, (-1.62, 1.55), False
    zf, zb, sill, crease = -2.52, 2.50, .36, 1.02
    side = [(-2.46, .36), (-2.52, .72), (-2.44, 1.00), (-1.86, 1.20), (-1.32, 2.06), (-1.05, 2.32), (-.7, 2.40), (2.30, 2.38), (2.46, 2.25), (2.50, .60), (2.46, .36)]
    wy, wx = (.3, .6, 1.02, 1.3, 2.1, 2.4), (1.0, 1.06, 1.08, 1.06, .97, .90)
    panes = [[(-1.62, 1.26), (-1.18, 1.94), (-.55, 1.94), (-.55, 1.26)]]
    pane_x, fy, fz, by, bz = .7, (1.27, 2.02), -1.30, (1.32, 1.98), 2.35
    seams = [(-1.72, .45, 1.26), (-.46, .45, 2.1)]
    def extra(self, p, m):
        d = rbox(p, (0, .50, -2.52), (1.0, .10, .07), .03)
        d = np.minimum(d, rbox(p, (0, .50, 2.52), (1.0, .08, .07), .03))
        d = np.minimum(d, rbox(m, (.76, .82, -2.45), (.15, .10, .07), .03))
        d = np.minimum(d, rbox(m, (.97, 1.05, 2.45), (.055, .20, .06), .015))
        d = np.minimum(d, rbox(p, (0, .82, -2.49), (.52, .075, .035), .01) + .007 * np.sin(p[..., 1] * 160))
        d = np.minimum(d, rbox(m, (1.17, 1.42, -1.42), (.075, .13, .045), .02))
        d = np.minimum(d, rbox(p, (1.105, 1.27, 1.78), (.022, .70, .62), .015))                 # the slid-back door
        d = np.minimum(d, rbox(p, (1.13, 1.12, 1.30), (.018, .016, .07), .008))
        for i in range(3): d = np.minimum(d, rbox(p, (0, 2.46, -.4 + i * 1.1), (.86, .018, .025), .008))   # roof rack
        d = np.minimum(d, rbox(m, (.80, 2.46, .7), (.02, .02, 1.25), .008))
        # a whip aerial and a folded mast: it was a radio service van
        d = np.minimum(d, np.maximum(np.hypot(p[..., 0] - .45, p[..., 1] - 2.52) - .035, np.abs(p[..., 2] - .75) - 1.35))
        return d
    def field(self, p):
        d = super().field(p)
        cav = rbox(p, (.62, 1.27, .50), (.72, .68, .62), .03)                                   # open load bay
        d = np.maximum(d, -cav)
        for y in (.98, 1.42): d = np.minimum(d, rbox(p, (.10, y, .50), (.16, .015, .60), .005))    # shelves inside
        for z, h in ((.10, .13), (.42, .09), (.82, .15)): d = np.minimum(d, rbox(p, (.12, 1.0 + h, z), (.12, h, .12), .01))
        return d
    def details(self, p, m, put):
        near = lambda c, h: (np.abs(p - np.array(c, F)) < np.array(h, F) + .006).all(1)
        nm = lambda c, h: (np.abs(m - np.array(c, F)) < np.array(h, F) + .006).all(1)
        put(near((.50, 1.27, .50), (.52, .69, .63)), (.075, .075, .08))
        for z, h, c in ((.10, .13, (.42, .20, .07)), (.42, .09, (.10, .22, .26)), (.82, .15, (.30, .28, .20))): put(near((.12, 1.0 + h, z), (.12, h, .12)), c)
        put(near((0, .50, -2.54), (1.0, .10, .08)), (.09, .09, .095)); put(near((0, .50, 2.54), (1.0, .085, .08)), (.09, .09, .095))
        put(near((0, .82, -2.51), (.53, .08, .04)), (.04, .04, .042)); put(nm((.76, .82, -2.49), (.15, .10, .06)), (.62, .64, .62))
        put(nm((.97, 1.05, 2.48), (.055, .20, .05)), (.36, .03, .025)); put(p[:, 1] > 2.425, (.10, .10, .11))

def build(name, v, lo, hi, h, target):
    ax = [np.arange(lo[i], hi[i] + h, h, F) for i in range(3)]
    g = np.stack([v.field(np.stack(np.meshgrid(ax[0][i:i + 1], ax[1], ax[2], indexing="ij"), -1))[0] for i in range(len(ax[0]))])
    g = np.pad(g, 1, constant_values=.05)
    p, t, _, _ = marching_cubes(g, 0, spacing=(h, h, h)); p = p.astype(F) + np.array(lo, F) - h
    p, t = fast_simplification.simplify(p, t.astype(np.int32), 1 - target / len(t), agg=3); p = p.astype(F); t = t.copy()
    n = np.empty_like(p); e = h * .5
    for i in range(3): d = np.zeros(3, F); d[i] = e; n[:, i] = v.field(p + d) - v.field(p - d)
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
    gn = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]); flip = (gn * n[t].mean(1)).sum(1) > 0; t[flip] = t[flip][:, ::-1]
    ao = np.ones(len(p), F)
    for s, k in ((.03, .25), (.10, .30), (.28, .35)):
        q = p + n * s; ao -= k * np.clip(1 - np.minimum(v.field(q), q[:, 1] + .02) / s, 0, 1)
    c, gl = v.paint(p)
    with open(os.path.join(OUT, name + ".part"), "wb") as o:
        o.write(struct.pack("<2I", len(p), t.size))
        for a, ty in ((p, "<f4"), (n, "<f4"), (c, "<f4"), (np.stack([np.clip(ao, .1, 1), gl], 1), "<f4"), (t, "<i4")): o.write(a.astype(ty).tobytes())
    print(name, len(t), "tris")

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    build("car", Car(), (-1.06, -.02, -2.24), (1.06, 1.5, 2.24), .017, 15000)
    build("van", Van(), (-1.3, -.02, -2.66), (1.3, 2.62, 2.66), .021, 16000)
