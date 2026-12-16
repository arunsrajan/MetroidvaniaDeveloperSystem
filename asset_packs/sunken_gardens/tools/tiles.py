"""Sunken Gardens tiles: the pack's freeform art cut into 32 px tiles for MDS's tile-based rooms.

Writes tiles/terrain.png: four terrains side by side, each a 4x4 block of pieces indexed by
joined sides (1 right, 2 bottom, 4 left, 8 top) plus a fifth column of plain fill variants,
the same layout as Mossgrove's terrain.png, so the tile set shares its peering bits. Also
writes tiles/decor.png (the pack's clumps at tile size) and decor_kinds.txt.

    cd asset_packs/sunken_gardens && python3 tools/tiles.py

Needs numpy and Pillow only. Then run tools/build_tileset.gd in Godot.
"""
import os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FREE = os.path.join(HERE, "freeform")
OUT = os.path.join(HERE, "tiles")
T = 32
S = 4
N = T * S
SIDES = ["right", "bottom", "left", "top"]  # bit 0..3

# name, fill, fill brightness, top cap, outline, background
TERRAINS = [
    ("Garden limestone", "fill_limestone.png", 1.0, "edge_grass.png", (0.10, 0.11, 0.07), False),
    ("Garden ruin", "fill_ruin.png", 1.1, "edge_hedge.png", (0.06, 0.09, 0.06), False),
    ("Deep ground", "fill_deep.png", 2.1, "edge_hedge.png", (0.03, 0.05, 0.04), False),
    ("Garden wall", "fill_ruin.png", 0.55, None, None, True),
]


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    t = np.asarray(t)
    if t.ndim == 2:
        t = t[..., None]
    return a + (b - a) * t


def noise1d(n, seed, lowcut=2, beta=1.6):
    r = np.random.default_rng(seed)
    f = np.fft.rfftfreq(n) * n
    amp = np.where(f >= lowcut, 1 / np.maximum(f, 1) ** (beta / 2 + 0.5), 0)
    spec = amp * np.exp(2j * np.pi * r.random(f.size))
    v = np.fft.irfft(spec, n)
    return v / (np.abs(v).max() + 1e-9)


def rgba(name, size=None):
    im = Image.open(os.path.join(FREE, name)).convert("RGBA")
    if size:
        im = im.resize(size, Image.LANCZOS)
    return np.asarray(im).astype(float) / 255


class Terrain:
    def __init__(self, k):
        self.name, fill, self.bright, cap, self.outline, self.background = TERRAINS[k]
        # The fills are seamless 256 px squares painted for big shapes: show them at half
        # size, so one tile holds a quarter of a stone block (128 px at 4x supersampling = 32).
        self.fill = rgba(fill, (256 * S // 2, 256 * S // 2))[..., :3] * self.bright
        self.cap = rgba(cap, (512 * S // 2, 64 * S // 2)) if cap else None
        self.prof = {s: (0.5 + 0.5 * noise1d(N, 10 * k + i)) * 2.6 * S + 0.8 * S for i, s in enumerate(SIDES)}
        self.k = k

    def tile(self, mask, ox, oy):
        yy, xx = np.mgrid[0:N, 0:N] + 0.5
        xi = np.clip(xx.astype(int), 0, N - 1)
        yi = np.clip(yy.astype(int), 0, N - 1)
        inf = np.full((N, N), 1e9)
        open_ = {s: not (mask & (1 << i)) for i, s in enumerate(SIDES)}
        p = self.prof
        d = {
            "top": yy - p["top"][xi] if open_["top"] else inf,
            "bottom": (N - yy) - p["bottom"][xi] if open_["bottom"] else inf,
            "left": xx - p["left"][yi] if open_["left"] else inf,
            "right": (N - xx) - p["right"][yi] if open_["right"] else inf,
        }
        sdf = np.minimum.reduce(list(d.values()))
        r = 7.0 * S
        for a, b in (("top", "left"), ("top", "right"), ("bottom", "left"), ("bottom", "right")):
            if open_[a] and open_[b]:
                sdf = np.minimum(sdf, r - np.hypot(np.maximum(r - d[a], 0), np.maximum(r - d[b], 0)))
        h, w = self.fill.shape[:2]
        col = self.fill[(np.arange(N)[:, None] + oy) % h, (np.arange(N)[None, :] + ox) % w]
        nearest = np.argmin(np.stack([d[s] for s in ("top", "bottom", "left", "right")]), 0)
        band = lambda w0, w1: smoothstep(w0 * S, w1 * S, sdf) * (1 - smoothstep(w1 * S, (w1 + 2.5) * S, sdf))
        if self.background:
            alpha = smoothstep(0, 6 * S, sdf)
        else:
            alpha = (sdf > 0).astype(float)
            col = lerp(col, np.array([1.0, 0.97, 0.82]), band(1.0, 2.4) * (nearest == 0) * 0.35)
            col = lerp(col, np.array([0.02, 0.03, 0.02]), band(1.0, 4.0) * (nearest == 1) * 0.5)
            col = lerp(col, np.array([0.02, 0.03, 0.02]), band(1.0, 2.5) * ((nearest == 2) | (nearest == 3)) * 0.3)
            col = lerp(col, np.array(self.outline), 1 - smoothstep(0.6 * S, 1.5 * S, sdf))
        out = np.zeros((N, N, 4))
        out[..., :3] = np.clip(col, 0, 1)
        out[..., 3] = alpha
        if self.cap is not None and open_["top"]:
            self._cap(out, d, open_, xi, ox)
        return out

    def _cap(self, out, d, open_, xi, ox):
        """Grass or hedge along an open top, following the rock's contour, kept inside the tile."""
        ch, cw = self.cap.shape[:2]
        lift = 6 * S  # how far the cap's strip rises above the contour
        rows = (d["top"] + lift).astype(int)
        cols = (np.arange(N)[None, :] + ox * 3) % cw
        ok = (rows >= 0) & (rows < ch)
        for s in ("left", "right"):
            if open_[s]:
                ok &= d[s] > -0.5 * S
        if open_["bottom"]:
            ok &= d["bottom"] > 0
        strip = np.zeros((N, N, 4))
        strip[ok] = self.cap[rows[ok], np.broadcast_to(cols, (N, N))[ok]]
        a = strip[..., 3:4]
        out[..., :3] = strip[..., :3] * a + out[..., :3] * (1 - a)
        out[..., 3] = np.maximum(out[..., 3], a[..., 0])


def down(img):
    h, w = img.shape[0] // S, img.shape[1] // S
    a = img[..., 3:4]
    pre = (img[..., :3] * a).reshape(h, S, w, S, 3).mean((1, 3))
    al = a.reshape(h, S, w, S, 1).mean((1, 3))
    rgb = np.where(al > 0, pre / np.maximum(al, 1e-6), 0)
    return np.concatenate([rgb, al], -1)


def terrain_sheet():
    img = np.zeros((4 * N, 4 * 5 * N, 4))
    for k in range(len(TERRAINS)):
        t = Terrain(k)
        for m in range(16):
            x, y = (k * 5 + m % 4) * N, (m // 4) * N
            img[y:y + N, x:x + N] = t.tile(m, (m % 4) * N + k * 37 * S, (m // 4) * N)
        for v in range(4):
            x, y = (k * 5 + 4) * N, v * N
            img[y:y + N, x:x + N] = t.tile(15, (v * 23 + 3) * S, (v * 41 + 64) * S)
    return down(img)


# kind, clump cells (column, row) in clumps.png, 128 px each
DECOR = [
    ("grass", [(1, 0), (3, 0), (5, 0), (0, 0), (2, 0), (4, 0)]),
    ("flower", [(6, 0), (7, 0), (0, 1)]),
    ("fern", [(1, 1), (2, 1)]),
    ("mushroom", [(3, 1), (4, 1), (5, 1)]),  # moss tufts take the mushrooms' place
    ("hanging_moss", [(6, 1), (7, 1), (0, 2)]),  # ivy hangs under the rock
    ("foliage", [(1, 2), (2, 2), (3, 2)]),  # dark leaves on the back wall
]


def decor_sheet():
    clumps = Image.open(os.path.join(FREE, "clumps.png")).convert("RGBA")
    sheet = Image.new("RGBA", (T * 8, T * 3))
    kinds = []
    i = 0
    for kind, cells in DECOR:
        for cx, cy in cells:
            c = clumps.crop((cx * 128, cy * 128, cx * 128 + 128, cy * 128 + 128)).resize((T, T), Image.LANCZOS)
            sheet.alpha_composite(c, ((i % 8) * T, (i // 8) * T))
            kinds.append((i % 8, i // 8, kind))
            i += 1
    return sheet, kinds


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    arr = terrain_sheet()
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "terrain.png"))
    sheet, kinds = decor_sheet()
    sheet.save(os.path.join(OUT, "decor.png"))
    with open(os.path.join(OUT, "decor_kinds.txt"), "w") as f:
        for x, y, k in kinds:
            f.write("%d %d %s\n" % (x, y, k))
    print("wrote", OUT)
