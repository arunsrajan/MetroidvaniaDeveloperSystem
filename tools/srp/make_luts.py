"""Writes MDS-SRP's color lookup tables (LUTs) to addons/MetroidvaniaDeveloperSystem/rendering/luts/
and its palettes (rows of colors for MDSPosterizePass) to rendering/palettes/.

A LUT is a strip of N tiles of N x N pixels (N = 32: 1024 x 32): tile b holds blue = b / (N - 1),
and in each tile red grows to the right and green downwards. lut_neutral_32.png changes nothing:
grade a screenshot with it pasted in (Photoshop, Krita, GIMP...), then crop it back out and use it
as MDSGradePass.lut. The others are made here from color formulas.

    python tools/srp/make_luts.py
"""
import colorsys
import os

from PIL import Image

N = 32
RENDERING = os.path.join(os.path.dirname(__file__), "..", "..", "addons", "MetroidvaniaDeveloperSystem", "rendering")
OUT = os.path.join(RENDERING, "luts")
PALETTES_OUT = os.path.join(RENDERING, "palettes")


def clamp(x):
    return 0.0 if x < 0.0 else 1.0 if x > 1.0 else x


def luma(r, g, b):
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def smooth(e0, e1, x):
    t = clamp((x - e0) / (e1 - e0))
    return t * t * (3 - 2 * t)


def neutral(r, g, b):
    return r, g, b


def warm_sunset(r, g, b):
    # Golden highlights, rosy mids, a little lift in the blacks.
    l = luma(r, g, b)
    r = r * 1.08 + 0.03 + 0.05 * smooth(0.5, 1.0, l)
    g = g * 1.0 + 0.01
    b = b * 0.85 + 0.03 * (1 - l)
    return r, g, b


def cold_night(r, g, b):
    # Blue shadows, cool and slightly drained, highlights kept clean.
    l = luma(r, g, b)
    h, s, v = colorsys.rgb_to_hsv(clamp(r), clamp(g), clamp(b))
    r, g, b = colorsys.hsv_to_rgb(h, s * 0.8, v)
    shadow = 1 - smooth(0.0, 0.6, l)
    return r * 0.92, g * 0.97 + 0.02 * shadow, b * 1.05 + 0.10 * shadow


def sepia(r, g, b):
    # Old photograph: brown monochrome with soft blacks.
    l = luma(r, g, b) * 0.9 + 0.05
    return l * 1.07 + 0.04, l * 0.92 + 0.02, l * 0.72


def bleach_bypass(r, g, b):
    # Silver: low saturation, hard contrast.
    l = luma(r, g, b)
    m = [x * 0.45 + l * 0.55 for x in (r, g, b)]
    return [(x - 0.5) * 1.25 + 0.5 for x in m]


def teal_orange(r, g, b):
    # The blockbuster split: shadows toward teal, skin and light toward orange.
    l = luma(r, g, b)
    t = smooth(0.15, 0.75, l)
    r = r + (-0.06 * (1 - t) + 0.07 * t)
    g = g + (0.02 * (1 - t) + 0.02 * t)
    b = b + (0.06 * (1 - t) - 0.07 * t)
    return r, g, b


LUTS = {
    "lut_neutral_32": neutral,
    "lut_warm_sunset": warm_sunset,
    "lut_cold_night": cold_night,
    "lut_sepia": sepia,
    "lut_bleach_bypass": bleach_bypass,
    "lut_teal_orange": teal_orange,
}


def hexes(*codes):
    return [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in codes]


PALETTES = {
    # Four greens, darkest first: a handheld console's screen.
    "palette_handheld_green_4": hexes("1f2b1a", "3f5a2c", "8aa04a", "cfdc8f"),
    # Sixteen colors for a home computer of the 80s look (MDS's own pick).
    "palette_retro_16": hexes("0d0b14", "2b2440", "52466e", "8a7fa8", "e8e1f2", "6e2b34", "b8453a", "e88a4a",
                              "f2d27a", "3a6b3a", "6aa84f", "2f5e8f", "5fa3d6", "a35d8c", "7a5a3a", "c9a27a"),
    # Six browns: an old photograph.
    "palette_sepia_6": hexes("1e140d", "4a3423", "7a5a3e", "a8835c", "d1b48a", "f2e2c4"),
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, f in LUTS.items():
        img = Image.new("RGB", (N * N, N))
        px = img.load()
        for bi in range(N):
            for gi in range(N):
                for ri in range(N):
                    c = f(ri / (N - 1), gi / (N - 1), bi / (N - 1))
                    px[bi * N + ri, gi] = tuple(int(round(clamp(x) * 255)) for x in c)
        img.save(os.path.join(OUT, name + ".png"))
        print("wrote", name)
    os.makedirs(PALETTES_OUT, exist_ok=True)
    for name, colors in PALETTES.items():
        img = Image.new("RGB", (len(colors), 1))
        img.putdata(colors)
        img.save(os.path.join(PALETTES_OUT, name + ".png"))
        print("wrote", name)


if __name__ == "__main__":
    main()
