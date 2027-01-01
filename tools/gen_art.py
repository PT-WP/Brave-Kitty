#!/usr/bin/env python3
"""BraveKitty art generator.

Draws every sprite of the game procedurally with Pillow (4x supersampled for
smooth edges) and writes them to assets/sprites/ plus scripts/generated/art_meta.gd
(anchor points). Run again after changing anything:  python3 tools/gen_art.py
"""
import json
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sprites")
S = 4  # supersampling factor
TW, TH = 128, 64  # iso tile size
META = {}

OUTLINE = (58, 40, 34, 255)


# ---------------------------------------------------------------- helpers
class Pic:
    """A canvas drawn at S x resolution, using 1x coordinates."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.img = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def _p(self, pts):
        return [(x * S, y * S) for x, y in pts]

    def poly(self, pts, fill, outline=None, width=2):
        self.d.polygon(self._p(pts), fill=fill)
        if outline:
            pp = self._p(pts)
            self.d.line(pp + [pp[0]], fill=outline, width=int(width * S), joint="curve")

    def ellipse(self, cx, cy, rx, ry, fill, outline=None, width=2):
        box = [(cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S]
        self.d.ellipse(box, fill=fill, outline=outline, width=int(width * S) if outline else 0)

    def circle(self, cx, cy, r, fill, outline=None, width=2):
        self.ellipse(cx, cy, r, r, fill, outline, width)

    def line(self, pts, fill, width=2):
        self.d.line(self._p(pts), fill=fill, width=max(1, int(width * S)), joint="curve")
        # round caps
        for x, y in (pts[0], pts[-1]):
            self.circle(x, y, width / 2, fill)

    def rect(self, x0, y0, x1, y1, fill, outline=None, width=2, radius=0):
        box = [x0 * S, y0 * S, x1 * S, y1 * S]
        if radius:
            self.d.rounded_rectangle(box, radius=radius * S, fill=fill, outline=outline,
                                     width=int(width * S) if outline else 0)
        else:
            self.d.rectangle(box, fill=fill, outline=outline, width=int(width * S) if outline else 0)

    def done(self):
        return self.img.resize((self.w, self.h), Image.LANCZOS)


def save(img, name, anchor=None, extra=None):
    path = os.path.join(OUT, name + ".png")
    img.save(path)
    m = {"w": img.width, "h": img.height}
    if anchor:
        m["ax"], m["ay"] = anchor
    if extra:
        m.update(extra)
    META[name] = m


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (c[3] if len(c) > 3 else 255,)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)


def bezier(p0, p1, p2, n=12):
    pts = []
    for i in range(n + 1):
        t = i / n
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
        y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        pts.append((x, y))
    return pts


def iso(x, y, z, ox, oy):
    """Map tile units (x, y) and pixel height z to picture coordinates."""
    return (ox + (x - y) * TW / 2, oy + (x + y) * TH / 2 - z)


def diamond_mask():
    m = Image.new("L", (TW * S, TH * S), 0)
    ImageDraw.Draw(m).polygon([(TW * S / 2, 0), (TW * S, TH * S / 2), (TW * S / 2, TH * S), (0, TH * S / 2)], fill=255)
    return m.resize((TW, TH), Image.LANCZOS)


# ---------------------------------------------------------------- ground tiles
def noise_tile(base, specks, seed, speck_size=(1, 3), density=260):
    rnd = random.Random(seed)
    p = Pic(TW, TH)
    p.rect(0, 0, TW, TH, base)
    for _ in range(density):
        x, y = rnd.uniform(0, TW), rnd.uniform(0, TH)
        c = rnd.choice(specks)
        r = rnd.uniform(*speck_size)
        p.ellipse(x, y, r, r * 0.6, c)
    return p


def grass_tile(seed, flowers=False):
    rnd = random.Random(seed)
    base = (112, 186, 82, 255)
    p = noise_tile(base, [(98, 170, 70, 255), (126, 198, 92, 255), (90, 160, 64, 255)], seed, (1.5, 3.5), 220)
    for _ in range(40):  # grass blades
        x, y = rnd.uniform(4, TW - 4), rnd.uniform(4, TH - 4)
        p.line([(x, y), (x + rnd.uniform(-1.5, 1.5), y - rnd.uniform(3, 5))], (80, 150, 58, 255), 1.2)
    if flowers:
        for _ in range(9):
            x, y = rnd.uniform(20, TW - 20), rnd.uniform(14, TH - 14)
            col = rnd.choice([(255, 255, 255, 255), (255, 214, 64, 255), (240, 110, 150, 255), (170, 130, 240, 255)])
            for a in range(5):
                ang = a * math.tau / 5
                p.circle(x + math.cos(ang) * 2, y + math.sin(ang) * 1.3, 1.6, col)
            p.circle(x, y, 1.2, (255, 190, 40, 255))
    return p


def path_tile(seed):
    return noise_tile((222, 196, 150, 255), [(205, 178, 132, 255), (236, 214, 172, 255), (190, 165, 125, 255)], seed, (1, 2.5), 320)


def sand_tile(seed):
    return noise_tile((238, 216, 160, 255), [(225, 200, 140, 255), (246, 230, 186, 255)], seed, (0.8, 2), 300)


def asphalt(seed):
    return noise_tile((92, 94, 104, 255), [(80, 82, 92, 255), (104, 106, 116, 255), (72, 74, 84, 255)], seed, (0.8, 2), 340)


def road_tile(seed, mark=None):
    p = asphalt(seed)
    white = (240, 240, 236, 255)
    if mark == "x":  # dashed line along tile edge y=1 (map x direction)
        for i in range(3):
            a, b = 0.1 + i * 0.33, 0.27 + i * 0.33
            p.line([iso(a, 0.96, 0, TW / 2, 0), iso(b, 0.96, 0, TW / 2, 0)], white, 3)
    elif mark == "y":
        for i in range(3):
            a, b = 0.1 + i * 0.33, 0.27 + i * 0.33
            p.line([iso(0.96, a, 0, TW / 2, 0), iso(0.96, b, 0, TW / 2, 0)], white, 3)
    elif mark == "zebra_x":  # stripes for crossing a road that runs along x
        for i in range(4):
            a = 0.08 + i * 0.24
            p.poly([iso(a, 0.05, 0, TW / 2, 0), iso(a + 0.12, 0.05, 0, TW / 2, 0),
                    iso(a + 0.12, 0.95, 0, TW / 2, 0), iso(a, 0.95, 0, TW / 2, 0)], white)
    elif mark == "zebra_y":
        for i in range(4):
            a = 0.08 + i * 0.24
            p.poly([iso(0.05, a, 0, TW / 2, 0), iso(0.05, a + 0.12, 0, TW / 2, 0),
                    iso(0.95, a + 0.12, 0, TW / 2, 0), iso(0.95, a, 0, TW / 2, 0)], white)
    return p


def sidewalk_tile(seed):
    p = noise_tile((196, 196, 200, 255), [(184, 184, 190, 255), (206, 206, 210, 255)], seed, (0.8, 1.8), 200)
    joint = (160, 160, 168, 255)
    for i in range(1, 3):
        t = i / 3
        p.line([iso(t, 0, 0, TW / 2, 0), iso(t, 1, 0, TW / 2, 0)], joint, 1.2)
        p.line([iso(0, t, 0, TW / 2, 0), iso(1, t, 0, TW / 2, 0)], joint, 1.2)
    return p


def plaza_tile(seed):
    rnd = random.Random(seed)
    p = Pic(TW, TH)
    p.rect(0, 0, TW, TH, (150, 140, 136, 255))
    n = 5
    for i in range(n):
        for j in range(n):
            c = rnd.choice([(204, 182, 160, 255), (190, 170, 150, 255), (214, 196, 176, 255), (180, 160, 146, 255)])
            g = 0.04
            p.poly([iso(i / n + g, j / n + g, 0, TW / 2, 0), iso((i + 1) / n - g, j / n + g, 0, TW / 2, 0),
                    iso((i + 1) / n - g, (j + 1) / n - g, 0, TW / 2, 0), iso(i / n + g, (j + 1) / n - g, 0, TW / 2, 0)], c)
    return p


def water_tile(frame):
    p = Pic(TW, TH)
    p.rect(0, 0, TW, TH, (74, 156, 214, 255))
    rnd = random.Random(7)
    ph = frame / 4 * math.tau
    for k in range(14):
        x0, y0 = rnd.uniform(-10, TW), rnd.uniform(0, TH)
        dx = math.sin(ph + k) * 5
        col = (150, 210, 245, 255) if k % 2 else (104, 180, 232, 255)
        p.line([(x0 + dx, y0), (x0 + dx + 8, y0 - 1.5), (x0 + dx + 16, y0)], col, 1.6)
    return p


def dock_tile():
    p = Pic(TW, TH)
    p.rect(0, 0, TW, TH, (74, 156, 214, 255))
    n = 6
    for i in range(n):
        a, b = i / n + 0.01, (i + 1) / n - 0.01
        c = (176, 128, 80, 255) if i % 2 else (162, 116, 72, 255)
        p.poly([iso(a, 0.06, 0, TW / 2, 0), iso(b, 0.06, 0, TW / 2, 0), iso(b, 0.94, 0, TW / 2, 0), iso(a, 0.94, 0, TW / 2, 0)], c)
        p.circle(*iso((a + b) / 2, 0.15, 0, TW / 2, 0), 1, (90, 60, 40, 255))
        p.circle(*iso((a + b) / 2, 0.85, 0, TW / 2, 0), 1, (90, 60, 40, 255))
    return p


def build_ground_atlas():
    tiles = [
        ("grass", grass_tile(1)), ("grass2", grass_tile(2)), ("flowers", grass_tile(3, True)),
        ("path", path_tile(4)), ("sand", sand_tile(5)), ("road", road_tile(6)),
        ("road_x", road_tile(7, "x")), ("road_y", road_tile(8, "y")),
        ("zebra_x", road_tile(9, "zebra_x")), ("zebra_y", road_tile(10, "zebra_y")),
        ("sidewalk", sidewalk_tile(11)), ("plaza", plaza_tile(12)), ("dock", dock_tile()),
        ("yard", grass_tile(13)),
    ]
    mask = diamond_mask()
    cols = len(tiles)
    atlas = Image.new("RGBA", (TW * cols, TH * 2), (0, 0, 0, 0))
    names = {}
    for i, (name, pic) in enumerate(tiles):
        img = pic.done()
        img.putalpha(mask)
        atlas.paste(img, (i * TW, 0))
        names[name] = [i, 0]
    for f in range(4):
        img = water_tile(f).done()
        img.putalpha(mask)
        atlas.paste(img, (f * TW, TH))
    names["water"] = [0, 1]
    save(atlas, "ground", extra={"tiles": names, "tile_w": TW, "tile_h": TH, "water_frames": 4})


# ---------------------------------------------------------------- iso boxes
def iso_box(p, x0, y0, x1, y1, z0, z1, col, ox, oy, outline=True):
    """Draws the visible faces of a box (top, +x face, +y face)."""
    ol = shade(col, 0.45) if outline else None
    right = [iso(x1, y0, z0, ox, oy), iso(x1, y1, z0, ox, oy), iso(x1, y1, z1, ox, oy), iso(x1, y0, z1, ox, oy)]
    left = [iso(x0, y1, z0, ox, oy), iso(x1, y1, z0, ox, oy), iso(x1, y1, z1, ox, oy), iso(x0, y1, z1, ox, oy)]
    top = [iso(x0, y0, z1, ox, oy), iso(x1, y0, z1, ox, oy), iso(x1, y1, z1, ox, oy), iso(x0, y1, z1, ox, oy)]
    p.poly(right, shade(col, 0.78), ol, 1.5)
    p.poly(left, shade(col, 0.92), ol, 1.5)
    p.poly(top, shade(col, 1.08), ol, 1.5)


def face_quad(p, face, x, a0, a1, z0, z1, col, ox, oy, ol=None):
    """Quad on the x=const ('x') or y=const ('y') face spanning a0..a1 along the other axis."""
    if face == "x":
        pts = [iso(x, a0, z0, ox, oy), iso(x, a1, z0, ox, oy), iso(x, a1, z1, ox, oy), iso(x, a0, z1, ox, oy)]
    else:
        pts = [iso(a0, x, z0, ox, oy), iso(a1, x, z0, ox, oy), iso(a1, x, z1, ox, oy), iso(a0, x, z1, ox, oy)]
    p.poly(pts, col, ol, 1.2)


def house(name, wall, roof, fw=2, fd=2, height=86, shop=False, seed=0):
    rnd = random.Random(seed)
    W = int((fw + fd) * TW / 2) + 8
    roof_h = 46
    H = int((fw + fd) * TH / 2 + height + roof_h + 16)
    ox = fd * TW / 2 + 4
    oy = H - (fw + fd) * TH / 2 - 4
    p = Pic(W, H)
    # shadow
    p.poly([iso(0, 0, 0, ox, oy), iso(fw + 0.35, 0, 0, ox, oy), iso(fw + 0.35, fd + 0.35, 0, ox, oy), iso(0, fd + 0.35, 0, ox, oy)], (0, 0, 0, 60))
    iso_box(p, 0, 0, fw, fd, 0, height, wall, ox, oy)
    # foundation strip
    face_quad(p, "x", fw, 0, fd, 0, 8, shade(wall, 0.55), ox, oy)
    face_quad(p, "y", fd, 0, fw, 0, 8, shade(wall, 0.62), ox, oy)
    glass = (150, 205, 240, 255)
    frame = (250, 246, 236, 255)
    floors = 2 if height > 70 else 1
    for fl in range(floors):
        z0 = 16 + fl * 38
        for k in range(fd * 2):  # windows on +x face
            a = 0.15 + k * (fd / (fd * 2))
            face_quad(p, "x", fw, a, a + 0.28, z0 + 6, z0 + 26, frame, ox, oy)
            face_quad(p, "x", fw, a + 0.04, a + 0.24, z0 + 8, z0 + 24, glass, ox, oy)
        for k in range(fw * 2):  # windows on +y face
            a = 0.15 + k * (fw / (fw * 2))
            if fl == 0 and k == 1:
                continue  # door goes here
            face_quad(p, "y", fd, a, a + 0.28, z0 + 6, z0 + 26, frame, ox, oy)
            face_quad(p, "y", fd, a + 0.04, a + 0.24, z0 + 8, z0 + 24, glass, ox, oy)
    # door
    face_quad(p, "y", fd, 0.62, 0.9, 6, 36, (120, 76, 48, 255), ox, oy, OUTLINE)
    p.circle(*iso(0.84, fd, 20, ox, oy), 1.4, (240, 200, 80, 255))
    if shop:
        # striped awning above the shop window on the +y face
        for k in range(8):
            a = 0.1 + k * (fw - 0.2) / 8
            b = a + (fw - 0.2) / 8
            col = (230, 70, 70, 255) if k % 2 == 0 else (250, 245, 235, 255)
            pts = [iso(a, fd, 48, ox, oy), iso(b, fd, 48, ox, oy), iso(b, fd + 0.3, 36, ox, oy), iso(a, fd + 0.3, 36, ox, oy)]
            p.poly(pts, col)
        # sign with bread icon
        cx, cy = iso(fw / 2, fd, 70, ox, oy)
        p.ellipse(cx, cy, 16, 10, (250, 230, 180, 255), OUTLINE, 1.5)
        p.ellipse(cx, cy, 9, 5, (210, 150, 70, 255), (150, 100, 50, 255), 1)
        for k in (-4, 0, 4):
            p.line([(cx + k - 1, cy - 3), (cx + k + 1, cy + 3)], (250, 220, 160, 255), 1)
    # gable roof along x
    eave = 0.18
    zr = height + roof_h
    rc = roof
    back = [iso(-eave, -eave, height, ox, oy), iso(fw + eave, -eave, height, ox, oy), iso(fw + eave, fd / 2, zr, ox, oy), iso(-eave, fd / 2, zr, ox, oy)]
    p.poly(back, shade(rc, 1.1), shade(rc, 0.5), 1.5)
    gable = [iso(fw, 0, height, ox, oy), iso(fw, fd, height, ox, oy), iso(fw, fd / 2, zr, ox, oy)]
    p.poly(gable, shade(wall, 0.72), shade(wall, 0.45), 1.5)
    # round attic window
    gx, gy = iso(fw, fd / 2, height + 16, ox, oy)
    p.ellipse(gx, gy, 6, 7, frame, shade(wall, 0.45), 1)
    p.ellipse(gx, gy, 4, 5, glass)
    front = [iso(-eave, fd + eave, height, ox, oy), iso(fw + eave, fd + eave, height, ox, oy), iso(fw + eave, fd / 2, zr, ox, oy), iso(-eave, fd / 2, zr, ox, oy)]
    p.poly(front, rc, shade(rc, 0.5), 1.5)
    # roof tile rows
    for k in range(1, 5):
        t = k / 5
        a = iso(-eave, fd + eave + (fd / 2 - fd - eave) * t, height + roof_h * t, ox, oy)
        b = iso(fw + eave, fd + eave + (fd / 2 - fd - eave) * t, height + roof_h * t, ox, oy)
        p.line([a, b], shade(rc, 0.8), 1.2)
    # chimney
    if not shop:
        cx0 = 0.4 + rnd.uniform(0, 0.6)
        iso_box(p, cx0, fd * 0.55, cx0 + 0.25, fd * 0.55 + 0.25, height + 22, zr + 6, (170, 90, 70, 255), ox, oy)
    img = p.done()
    cx, cy = iso(fw / 2, fd / 2, 0, ox, oy)
    save(img, name, (round(cx), round(cy)), {"fw": fw, "fd": fd})


# ---------------------------------------------------------------- nature & props
def tree(name, kind, seed):
    rnd = random.Random(seed)
    W, H = 132, 176
    p = Pic(W, H)
    bx, by = W / 2, H - 14
    p.ellipse(bx + 6, by, 40, 16, (0, 0, 0, 55))
    trunk = (126, 86, 56, 255)
    p.poly([(bx - 7, by), (bx + 7, by), (bx + 5, by - 50), (bx - 5, by - 50)], trunk, shade(trunk, 0.55), 2)
    if kind == "pine":
        cols = [(46, 118, 76, 255), (58, 136, 88, 255), (72, 154, 100, 255)]
        for i, (w, y) in enumerate([(48, by - 36), (40, by - 70), (30, by - 102), (20, by - 128)]):
            c = cols[min(i, 2)]
            p.poly([(bx - w, y), (bx + w, y), (bx, y - 52)], c, shade(c, 0.6), 2)
            p.poly([(bx - w + 6, y - 2), (bx - 4, y - 2), (bx - 2, y - 44)], shade(c, 1.12))
    else:
        base = (86, 164, 72, 255) if kind == "round" else (120, 176, 60, 255)
        blobs = []
        for _ in range(9):
            a = rnd.uniform(0, math.tau)
            r = rnd.uniform(10, 30)
            blobs.append((bx + math.cos(a) * r, by - 100 + math.sin(a) * r * 0.8, rnd.uniform(22, 30)))
        for x, y, r in blobs:
            p.circle(x, y, r + 2, shade(base, 0.55))
        for x, y, r in blobs:
            p.circle(x, y, r, base)
        for x, y, r in blobs:
            p.circle(x - r * 0.25, y - r * 0.3, r * 0.6, shade(base, 1.15))
        if kind == "fruit":
            for _ in range(7):
                a = rnd.uniform(0, math.tau)
                r = rnd.uniform(5, 36)
                p.circle(bx + math.cos(a) * r, by - 100 + math.sin(a) * r * 0.8, 4, (226, 64, 54, 255), (140, 30, 30, 255), 1)
    save(p.done(), name, (round(bx), round(by)))


def bush(name, seed, flowers=False):
    rnd = random.Random(seed)
    W, H = 72, 56
    p = Pic(W, H)
    bx, by = W / 2, H - 8
    p.ellipse(bx + 3, by, 30, 10, (0, 0, 0, 50))
    base = (74, 150, 66, 255)
    blobs = [(bx + rnd.uniform(-18, 18), by - 16 + rnd.uniform(-8, 4), rnd.uniform(12, 17)) for _ in range(6)]
    for x, y, r in blobs:
        p.circle(x, y, r + 2, shade(base, 0.55))
    for x, y, r in blobs:
        p.circle(x, y, r, base)
    for x, y, r in blobs:
        p.circle(x - 3, y - 4, r * 0.55, shade(base, 1.15))
    if flowers:
        for _ in range(8):
            p.circle(bx + rnd.uniform(-22, 22), by - 18 + rnd.uniform(-12, 8), 2.6, (246, 120, 160, 255))
    save(p.done(), name, (round(bx), round(by)))


def bench():
    W, H = 110, 80
    p = Pic(W, H)
    ox, oy = W / 2, H - 30
    wood = (176, 118, 70, 255)
    metal = (70, 70, 80, 255)
    p.poly([iso(-0.55, -0.12, 0, ox, oy), iso(0.55, -0.12, 0, ox, oy), iso(0.55, 0.22, 0, ox, oy), iso(-0.55, 0.22, 0, ox, oy)], (0, 0, 0, 50))
    for x in (-0.45, 0.45):
        p.line([iso(x, 0.12, 0, ox, oy), iso(x, 0.12, 14, ox, oy)], metal, 2.5)
        p.line([iso(x, -0.1, 0, ox, oy), iso(x, -0.1, 30, ox, oy)], metal, 2.5)
    for k in range(2):  # backrest
        z = 22 + k * 7
        p.poly([iso(-0.55, -0.1, z, ox, oy), iso(0.55, -0.1, z, ox, oy), iso(0.55, -0.1, z + 5, ox, oy), iso(-0.55, -0.1, z + 5, ox, oy)], shade(wood, 0.9), shade(wood, 0.5), 1)
    for k in range(3):  # seat
        y0 = -0.08 + k * 0.08
        p.poly([iso(-0.55, y0, 14, ox, oy), iso(0.55, y0, 14, ox, oy), iso(0.55, y0 + 0.065, 14, ox, oy), iso(-0.55, y0 + 0.065, 14, ox, oy)], wood, shade(wood, 0.5), 1)
    save(p.done(), "bench", (round(ox), round(oy)))


def lamp():
    W, H = 40, 130
    p = Pic(W, H)
    bx, by = W / 2, H - 6
    p.ellipse(bx + 2, by, 10, 4, (0, 0, 0, 60))
    pole = (60, 66, 76, 255)
    p.rect(bx - 2.5, by - 96, bx + 2.5, by, pole)
    p.rect(bx - 6, by - 8, bx + 6, by, pole, radius=2)
    p.circle(bx, by - 104, 10, (255, 240, 170, 200), (60, 66, 76, 255), 2.5)
    p.circle(bx - 3, by - 107, 4, (255, 255, 230, 255))
    p.poly([(bx - 9, by - 112), (bx + 9, by - 112), (bx, by - 122)], pole)
    save(p.done(), "lamp", (round(bx), round(by)))


def fountain(frame):
    W, H = 260, 200
    p = Pic(W, H)
    ox, oy = W / 2, H - 70
    stone = (190, 186, 182, 255)
    r = 1.6
    def ring(rad, z):
        return [iso(math.cos(a) * rad, math.sin(a) * rad, z, ox, oy) for a in [i * math.tau / 48 for i in range(48)]]
    p.poly(ring(r + 0.15, 0), (0, 0, 0, 50))
    p.poly(ring(r, 0), shade(stone, 0.75), shade(stone, 0.45), 2)
    p.poly(ring(r, 18), stone, shade(stone, 0.5), 2)
    p.poly(ring(r - 0.2, 18), (80, 160, 215, 255))
    ph = frame / 2 * math.pi
    for k in range(3):
        rr = (0.4 + k * 0.4 + (frame * 0.2)) % 1.3 + 0.2
        pts = ring(rr, 18)
        p.d.line([(x * S, y * S) for x, y in pts + [pts[0]]], fill=(170, 220, 250, 255), width=int(1.2 * S))
    # pillar and bowl
    p.rect(ox - 8, oy - 70, ox + 8, oy - 10, stone, shade(stone, 0.5), 2)
    p.ellipse(ox, oy - 72, 28, 10, stone, shade(stone, 0.5), 2)
    p.ellipse(ox, oy - 74, 22, 7, (90, 170, 220, 255))
    # water jets
    jet = (200, 235, 255, 230)
    for side in (-1, 1):
        for k in range(2):
            spread = 34 + k * 16 + frame * 3
            p.line(bezier((ox, oy - 92), (ox + side * spread * 0.6, oy - 120 + k * 8), (ox + side * spread, oy - 30 + k * 6)), jet, 2.5)
    p.line([(ox, oy - 74), (ox, oy - 104 - frame * 2)], jet, 4)
    for k in range(6):
        a = k * math.tau / 6 + ph
        p.circle(ox + math.cos(a) * 20, oy - 108 + math.sin(a) * 4, 2, (240, 250, 255, 255))
    return p.done(), (round(ox), round(oy))


# ---------------------------------------------------------------- animals
def quadruped(p, view, phase, cfg, ax, ay, pounce=False):
    """Side/3-4 view facing right, feet at (ax, ay). view: 'front' or 'back'."""
    col, dark, light, ol = cfg["col"], cfg["dark"], cfg["light"], OUTLINE
    sc = cfg.get("scale", 1.0)

    def P(x, y):
        return (ax + x * sc, ay + y * sc)

    s = math.sin(phase * math.pi / 2) if phase is not None else 0.0
    bob = -abs(s) * 2 if phase is not None else 0
    body_y = -24 + bob
    if pounce:
        body_y -= 6
    stretch = 6 if pounce else 0
    # tail
    tail_sway = math.sin((phase or 0) * math.pi / 2 + 1) * 3
    if cfg["kind"] == "cat":
        tp = bezier(P(-20, body_y - 2), P(-34, body_y - 6 + tail_sway), P(-30 + tail_sway, body_y - 30))
        for i, (x, y) in enumerate(tp):
            p.circle(x, y, 4.6 * sc, ol)
        for i, (x, y) in enumerate(tp):
            p.circle(x, y, 3.2 * sc, col if i < len(tp) - 3 else dark)
    else:
        wag = math.sin((phase or 0) * math.pi) * 5
        tp = bezier(P(-22, body_y - 2), P(-32, body_y - 8), P(-34 + wag, body_y - 20))
        for x, y in tp:
            p.circle(x, y, 4 * sc, ol)
        for x, y in tp:
            p.circle(x, y, 2.8 * sc, col)
    # legs (far legs first, darker)
    leg_w = cfg["leg_w"]

    def leg(x, swing, far):
        c = shade(col, 0.78) if far else col
        top = P(x, body_y + 4)
        if pounce:
            foot = P(x + (10 if x > 0 else -12), -6)
        else:
            foot = P(x + swing, 0)
        p.line([top, foot], ol, (leg_w + 2.4) * sc)
        p.line([top, foot], c, leg_w * sc)
        p.ellipse(foot[0] + 1.5 * sc, foot[1] - 1.2 * sc, 4.2 * sc, 2.6 * sc, light if not far else shade(light, 0.85), ol, 1.2)

    fx, bx = cfg["front_x"] + stretch, cfg["back_x"] - stretch
    leg(bx + 4, -s * 6, True)
    leg(fx + 4, s * 6, True)
    # body
    bxc, rx, ry = cfg["body_cx"], cfg["body_rx"] + stretch, cfg["body_ry"]
    p.ellipse(*P(bxc, body_y), rx * sc, ry * sc, col, ol, 2.2)
    p.ellipse(*P(bxc + 2, body_y + ry * 0.45), rx * 0.7 * sc, ry * 0.45 * sc, light)
    if cfg["kind"] == "cat":
        for k in range(3):
            x0 = bxc - 10 + k * 9
            p.line([P(x0, body_y - ry + 1), P(x0 + 3, body_y - ry + 7)], dark, 2.4 * sc)
    else:
        p.ellipse(*P(bxc - 8, body_y - 3), 7 * sc, 5 * sc, light)
    leg(bx, s * 6, False)
    leg(fx, -s * 6, False)
    # collar / scarf
    hx, hy = cfg["head_x"] + stretch, body_y - 13
    if cfg["kind"] == "cat":
        scarf = (220, 50, 50, 255)
        p.ellipse(*P(hx - 6, hy + 10), 10 * sc, 6 * sc, scarf, ol, 1.6)
        flap = math.sin((phase or 0) * math.pi / 2) * 3
        p.poly([P(hx - 12, hy + 9), P(hx - 26, hy + 6 + flap), P(hx - 24, hy + 14 + flap), P(hx - 12, hy + 13)], scarf, ol, 1.4)
    else:
        p.ellipse(*P(hx - 6, hy + 9), 9 * sc, 5 * sc, (60, 110, 220, 255), ol, 1.4)
        p.circle(*P(hx - 3, hy + 14), 2.4 * sc, (250, 210, 60, 255), ol, 0.8)
    # head
    hr = cfg["head_r"]
    if cfg["kind"] == "cat":
        for ex, flip in ((-8, -1), (6, 1)):
            base_l = P(hx + ex - 5, hy - hr + 6)
            base_r = P(hx + ex + 5, hy - hr + 4)
            tip = P(hx + ex + flip * 1, hy - hr - 9)
            p.poly([base_l, tip, base_r], col, ol, 1.8)
            if view == "front":
                p.poly([P(hx + ex - 2.5, hy - hr + 5), P(hx + ex + flip * 1, hy - hr - 4), P(hx + ex + 2.5, hy - hr + 4)], (244, 160, 170, 255))
        p.circle(*P(hx, hy), hr * sc, col, ol, 2.2)
        if view == "front":
            p.ellipse(*P(hx + 5, hy + 5), 8 * sc, 5.5 * sc, light)
            for ex in (-1, 9):
                p.ellipse(*P(hx + ex, hy - 1), 3.6 * sc, 4.4 * sc, (250, 250, 240, 255), ol, 1)
                p.ellipse(*P(hx + ex + 0.6, hy - 0.5), 2.4 * sc, 3.6 * sc, (90, 190, 90, 255))
                p.ellipse(*P(hx + ex + 0.8, hy - 0.2), 1.1 * sc, 2.8 * sc, (20, 20, 20, 255))
                p.circle(*P(hx + ex - 0.4, hy - 2.2), 0.9 * sc, (255, 255, 255, 255))
            p.poly([P(hx + 3, hy + 3), P(hx + 7, hy + 3), P(hx + 5, hy + 5.5)], (240, 120, 140, 255))
            p.line([P(hx + 5, hy + 5.5), P(hx + 3, hy + 8)], ol, 0.9 * sc)
            p.line([P(hx + 5, hy + 5.5), P(hx + 7.5, hy + 8)], ol, 0.9 * sc)
            for dy in (-1, 1.5):
                p.line([P(hx + 11, hy + 5), P(hx + 20, hy + 4 + dy * 2)], (250, 250, 250, 220), 0.7 * sc)
                p.line([P(hx - 1, hy + 5), P(hx - 9, hy + 4 + dy * 2)], (250, 250, 250, 220), 0.7 * sc)
            # forehead stripes
            for k in (-3, 1, 5):
                p.line([P(hx + k, hy - hr + 2), P(hx + k, hy - hr + 6)], dark, 1.6 * sc)
        else:
            for k in (-6, -1, 4):
                p.line([P(hx + k, hy - hr + 3), P(hx + k + 1, hy + 2)], dark, 2 * sc)
    else:  # dog
        p.circle(*P(hx, hy), hr * sc, col, ol, 2.2)
        if view == "front":
            p.ellipse(*P(hx + 12, hy + 4), 10 * sc, 7 * sc, light, ol, 1.8)
            p.ellipse(*P(hx + 20, hy + 1), 3.4 * sc, 2.8 * sc, (30, 30, 30, 255))
            p.circle(*P(hx + 4, hy - 3), 2.6 * sc, (30, 30, 30, 255))
            p.circle(*P(hx + 3.2, hy - 4), 0.9 * sc, (255, 255, 255, 255))
            p.line([P(hx + 10, hy + 9), P(hx + 18, hy + 8)], ol, 1 * sc)
            p.ellipse(*P(hx + 14, hy + 11), 3 * sc, 2.4 * sc, (230, 90, 100, 255))
        ear = shade(col, 0.6)
        p.ellipse(*P(hx - 7, hy + 2), 5.5 * sc, 10 * sc, ear, ol, 1.6)


CAT = dict(kind="cat", col=(240, 150, 60, 255), dark=(196, 98, 34, 255), light=(255, 232, 200, 255),
           leg_w=5.2, front_x=10, back_x=-14, body_cx=-2, body_rx=19, body_ry=11, head_x=16, head_r=12, scale=1.0)
DOG = dict(kind="dog", col=(196, 150, 100, 255), dark=(140, 100, 64, 255), light=(246, 230, 206, 255),
           leg_w=6.5, front_x=13, back_x=-17, body_cx=-2, body_rx=24, body_ry=13, head_x=20, head_r=12, scale=1.15)


def animal_sheet(name, cfg, fw, fh, anchor):
    """Row 0: front view, row 1: back view. Columns: idle0, idle1, walk0-3, pounce."""
    cols = 7
    sheet = Image.new("RGBA", (fw * cols, fh * 2), (0, 0, 0, 0))
    for r, view in enumerate(("front", "back")):
        for c in range(cols):
            p = Pic(fw, fh)
            if c < 2:
                quadruped(p, view, None if c == 0 else 0.6, cfg, *anchor)
            elif c < 6:
                quadruped(p, view, c - 2 + 0.5, cfg, *anchor)
            else:
                quadruped(p, view, 1, cfg, *anchor, pounce=True)
            sheet.paste(p.done(), (c * fw, r * fh))
    save(sheet, name, anchor, {"fw": fw, "fh": fh, "cols": cols, "rows": 2})


def duck_sheet():
    fw, fh = 56, 52
    ax, ay = 28, 44
    frames = []
    body = (150, 140, 128, 255)
    for mode in ("swim0", "swim1", "walk0", "walk1", "fly0", "fly1"):
        p = Pic(fw, fh)
        lift = -14 if mode.startswith("fly") else 0
        alt = mode.endswith("1")
        yb = ay - 10 + lift
        if mode.startswith("swim"):
            yb = ay - 6 + (1 if alt else 0)
            p.ellipse(ax, ay - 2, 22, 5, (140, 200, 240, 200))
        else:
            p.ellipse(ax, ay, 14, 4, (0, 0, 0, 50 if not lift else 25))
        if mode.startswith("walk"):
            for k, dx in enumerate((-4, 4)):
                o = 3 if (k == 0) == alt else -3
                p.line([(ax + dx, yb + 6), (ax + dx + o, ay - 1)], (240, 140, 40, 255), 2)
                p.ellipse(ax + dx + o + 2, ay - 1, 4, 1.6, (240, 140, 40, 255))
        # tail
        p.poly([(ax - 14, yb - 4), (ax - 22, yb - 9), (ax - 16, yb + 1)], (60, 60, 70, 255), OUTLINE, 1.2)
        p.ellipse(ax, yb, 16, 9, body, OUTLINE, 1.8)
        p.ellipse(ax + 6, yb + 1, 8, 6, (150, 96, 70, 255))  # brown chest
        # wing
        if mode.startswith("fly"):
            if alt:
                p.poly([(ax - 6, yb - 3), (ax + 6, yb - 3), (ax - 8, yb - 24)], (200, 196, 186, 255), OUTLINE, 1.4)
            else:
                p.poly([(ax - 6, yb - 1), (ax + 6, yb - 1), (ax - 10, yb + 12)], (200, 196, 186, 255), OUTLINE, 1.4)
        else:
            p.ellipse(ax - 3, yb - 1, 9, 5, (124, 116, 106, 255), OUTLINE, 1)
            p.line([(ax - 6, yb + 1), (ax + 2, yb + 1)], (70, 90, 200, 255), 1.6)
        # head
        hx, hy = ax + 12, yb - 12
        p.line([(ax + 9, yb - 4), (hx, hy + 2)], (40, 120, 60, 255), 6)
        p.circle(hx, hy, 6.5, (40, 128, 64, 255), OUTLINE, 1.6)
        p.line([(hx - 4, hy + 6), (hx + 2, hy + 6.5)], (255, 255, 255, 255), 1.4)
        p.poly([(hx + 5, hy - 1), (hx + 13, hy + 1), (hx + 5, hy + 3)], (250, 200, 60, 255), OUTLINE, 1)
        p.circle(hx + 2, hy - 2, 1.3, (10, 10, 10, 255))
        frames.append(p.done())
    sheet = Image.new("RGBA", (fw * len(frames), fh), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, (i * fw, 0))
    save(sheet, "duck", (ax, ay), {"fw": fw, "fh": fh, "cols": len(frames), "rows": 1})


def car(name, color, axis):
    W, H = 170, 130
    p = Pic(W, H)
    ox, oy = W / 2, H - 46
    L, Wd = 0.75, 0.36
    if axis == "x":
        x0, x1, y0, y1 = -L, L, -Wd, Wd
    else:
        x0, x1, y0, y1 = -Wd, Wd, -L, L
    p.poly([iso(x0 - 0.05, y0, 0, ox, oy), iso(x1 + 0.12, y0, 0, ox, oy), iso(x1 + 0.12, y1 + 0.12, 0, ox, oy), iso(x0, y1 + 0.12, 0, ox, oy)], (0, 0, 0, 60))
    # wheels
    tire = (34, 34, 38, 255)
    if axis == "x":
        for x in (x0 + 0.25, x1 - 0.25):
            p.ellipse(*iso(x, y1, 7, ox, oy), 8, 7, tire)
        p.ellipse(*iso(x1, y0 + 0.15, 7, ox, oy), 5, 7, tire)
    else:
        for y in (y0 + 0.25, y1 - 0.25):
            p.ellipse(*iso(x1, y, 7, ox, oy), 8, 7, tire)
        p.ellipse(*iso(x0 + 0.15, y1, 7, ox, oy), 5, 7, tire)
    iso_box(p, x0, y0, x1, y1, 6, 24, color, ox, oy)
    # cabin
    if axis == "x":
        cx0, cx1, cy0, cy1 = x0 + 0.32, x1 - 0.42, y0 + 0.05, y1 - 0.05
    else:
        cx0, cx1, cy0, cy1 = x0 + 0.05, x1 - 0.05, y0 + 0.32, y1 - 0.42
    iso_box(p, cx0, cy0, cx1, cy1, 24, 44, (240, 244, 248, 255), ox, oy)
    glass = (110, 170, 220, 255)
    if axis == "x":
        face_quad(p, "y", cy1, cx0 + 0.06, cx1 - 0.06, 27, 41, glass, ox, oy)
        face_quad(p, "x", cx1, cy0 + 0.06, cy1 - 0.06, 27, 41, glass, ox, oy)
        face_quad(p, "x", x1, y0 + 0.06, y0 + 0.2, 12, 18, (255, 246, 180, 255), ox, oy)
        face_quad(p, "x", x1, y1 - 0.2, y1 - 0.06, 12, 18, (255, 246, 180, 255), ox, oy)
    else:
        face_quad(p, "x", cx1, cy0 + 0.06, cy1 - 0.06, 27, 41, glass, ox, oy)
        face_quad(p, "y", cy1, cx0 + 0.06, cx1 - 0.06, 27, 41, glass, ox, oy)
        face_quad(p, "y", y1, x0 + 0.06, x0 + 0.2, 12, 18, (255, 246, 180, 255), ox, oy)
        face_quad(p, "y", y1, x1 - 0.2, x1 - 0.06, 12, 18, (255, 246, 180, 255), ox, oy)
    iso_box(p, cx0 + 0.02, cy0 + 0.02, cx1 - 0.02, cy1 - 0.02, 44, 46, color, ox, oy)
    save(p.done(), name, (round(ox), round(oy)))


# ---------------------------------------------------------------- pickups & ui
def fish():
    p = Pic(48, 40)
    ax, ay = 24, 34
    p.ellipse(ax, ay, 12, 4, (0, 0, 0, 50))
    c = (120, 170, 220, 255)
    p.poly([(ax - 12, ay - 14), (ax - 20, ay - 21), (ax - 20, ay - 7)], shade(c, 0.85), OUTLINE, 1.5)
    p.ellipse(ax, ay - 14, 14, 8, c, OUTLINE, 1.8)
    p.ellipse(ax + 1, ay - 11, 10, 3.5, (220, 236, 250, 255))
    p.circle(ax + 8, ay - 16, 2.2, (255, 255, 255, 255))
    p.circle(ax + 8.5, ay - 16, 1.2, (20, 20, 20, 255))
    p.line([(ax + 2, ay - 20), (ax + 2, ay - 9)], shade(c, 0.7), 1)
    save(p.done(), "fish", (ax, ay))


def snack():
    p = Pic(44, 44)
    ax, ay = 22, 38
    p.ellipse(ax, ay, 11, 4, (0, 0, 0, 50))
    p.rect(ax - 10, ay - 22, ax + 10, ay - 4, (230, 80, 90, 255), OUTLINE, 1.8, radius=3)
    p.ellipse(ax, ay - 22, 10, 3.5, (210, 210, 220, 255), OUTLINE, 1.4)
    p.rect(ax - 10, ay - 17, ax + 10, ay - 10, (255, 240, 200, 255))
    # tiny fish logo
    p.ellipse(ax, ay - 13.5, 4.5, 2.4, (90, 150, 210, 255))
    p.poly([(ax - 4, ay - 13.5), (ax - 7, ay - 16), (ax - 7, ay - 11)], (90, 150, 210, 255))
    save(p.done(), "snack", (ax, ay))


def heart_shape(p, cx, cy, r, fill, ol=OUTLINE, w=2):
    pts = []
    for i in range(60):
        t = i / 60 * math.tau
        x = 16 * math.sin(t) ** 3
        y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
        pts.append((cx + x * r / 16, cy + y * r / 16))
    p.poly(pts, fill, ol, w)


def hearts():
    for name, fill in (("heart", (236, 60, 80, 255)), ("heart_empty", (90, 80, 90, 160))):
        p = Pic(48, 44)
        heart_shape(p, 24, 22, 19, fill)
        if name == "heart":
            p.ellipse(16, 14, 5, 3.5, (255, 170, 180, 255))
        save(p.done(), name, (24, 22))
    p = Pic(44, 44)
    ax, ay = 22, 40
    p.ellipse(ax, ay, 11, 4, (0, 0, 0, 50))
    heart_shape(p, ax, ay - 18, 14, (236, 60, 80, 255))
    p.ellipse(ax - 6, ay - 24, 4, 3, (255, 170, 180, 255))
    save(p.done(), "heart_pickup", (ax, ay))


def ui():
    p = Pic(220, 220)
    p.circle(110, 110, 104, (255, 255, 255, 50), (255, 255, 255, 140), 4)
    for a in range(4):
        ang = a * math.pi / 2
        cx, cy = 110 + math.cos(ang) * 82, 110 + math.sin(ang) * 82
        p.poly([(cx + math.cos(ang) * 10, cy + math.sin(ang) * 10),
                (cx + math.cos(ang + 2.3) * 10, cy + math.sin(ang + 2.3) * 10),
                (cx + math.cos(ang - 2.3) * 10, cy + math.sin(ang - 2.3) * 10)], (255, 255, 255, 150))
    save(p.done(), "joy_base", (110, 110))
    p = Pic(100, 100)
    p.circle(50, 50, 44, (255, 255, 255, 190), (255, 255, 255, 240), 3)
    p.circle(42, 40, 14, (255, 255, 255, 120))
    save(p.done(), "joy_knob", (50, 50))
    # pounce button: paw
    for name, a in (("btn_pounce", 200), ("btn_pounce_pressed", 255)):
        p = Pic(180, 180)
        p.circle(90, 90, 84, (240, 150, 60, a - 60), (255, 255, 255, a), 5)
        paw = (255, 255, 255, a)
        p.ellipse(90, 106, 26, 21, paw)
        for dx, dy in ((-30, -14), (-11, -34), (11, -34), (30, -14)):
            p.ellipse(90 + dx, 92 + dy, 10, 12, paw)
        save(p.done(), name, (90, 90))
    # attack button: three claw slashes
    for name, a in (("btn_claw", 200), ("btn_claw_pressed", 255)):
        p = Pic(180, 180)
        p.circle(90, 90, 84, (210, 60, 60, a - 60), (255, 255, 255, a), 5)
        for k in (-1, 0, 1):
            ox = k * 22
            pts = []
            for i in range(9):
                t = i / 8
                pts.append((52 + ox + 70 * t, 48 + 84 * t - 10 * math.sin(t * math.pi)))
            w = [6 * math.sin(t / 8 * math.pi) + 1.5 for t in range(9)]
            left = [(x - w[i], y + w[i] * 0.4) for i, (x, y) in enumerate(pts)]
            right = [(x + w[i], y - w[i] * 0.4) for i, (x, y) in enumerate(pts)]
            p.poly(left + right[::-1], (255, 255, 255, a))
        save(p.done(), name, (90, 90))
    bite_buttons()
    relief_buttons()
    p = Pic(96, 96)
    p.circle(48, 48, 44, (0, 0, 0, 110), (255, 255, 255, 220), 3)
    p.rect(34, 30, 43, 66, (255, 255, 255, 240), radius=2)
    p.rect(53, 30, 62, 66, (255, 255, 255, 240), radius=2)
    save(p.done(), "btn_pause", (48, 48))
    # quest star / marker
    p = Pic(64, 64)
    pts = []
    for i in range(10):
        r = 28 if i % 2 == 0 else 12
        a = -math.pi / 2 + i * math.pi / 5
        pts.append((32 + math.cos(a) * r, 33 + math.sin(a) * r))
    p.poly(pts, (255, 214, 60, 255), (170, 110, 20, 255), 2.5)
    p.ellipse(26, 26, 5, 3.5, (255, 250, 200, 255))
    save(p.done(), "star", (32, 33))
    p = Pic(64, 64)
    p.poly([(60, 32), (14, 8), (24, 32), (14, 56)], (255, 214, 60, 255), (120, 70, 10, 255), 3)
    save(p.done(), "arrow", (32, 32))
    # soft shadow
    p = Pic(64, 32)
    p.ellipse(32, 16, 28, 11, (0, 0, 0, 70))
    save(p.done().filter(ImageFilter.GaussianBlur(1.5)), "shadow", (32, 16))


def bite_buttons():
    """Bite button: open jaws with fangs."""
    for name, a in (("btn_bite", 200), ("btn_bite_pressed", 255)):
        p = Pic(180, 180)
        p.circle(90, 90, 84, (140, 60, 170, a - 60), (255, 255, 255, a), 5)
        w = (255, 255, 255, a)
        # upper jaw: curved gum band with two long fangs and small teeth
        up = [(36, 70), (60, 58), (90, 54), (120, 58), (144, 70), (138, 80), (90, 70), (42, 80)]
        p.poly(up, w)
        p.poly([(54, 74), (72, 71), (64, 112)], w)
        p.poly([(108, 71), (126, 74), (116, 112)], w)
        for x in (80, 90, 100):
            p.poly([(x - 5, 70), (x + 5, 70), (x, 84)], w)
        # lower jaw
        lo = [(46, 118), (90, 128), (134, 118), (128, 130), (90, 140), (52, 130)]
        p.poly(lo, w)
        p.poly([(70, 124), (82, 126), (76, 100)], w)
        p.poly([(98, 126), (110, 124), (104, 100)], w)
        save(p.done(), name, (90, 90))


def relief_buttons():
    """Pee (yellow drop) and poop (brown swirl) buttons, smaller than the others."""
    import math as _m
    for name, a in (("btn_pee", 200), ("btn_pee_pressed", 255)):
        p = Pic(140, 140)
        p.circle(70, 70, 64, (225, 185, 40, a - 60), (255, 255, 255, a), 5)
        pts = [(70, 26)]
        for i in range(25):
            t = -_m.pi / 6 + (4 * _m.pi / 3) * i / 24  # around the bottom, y down
            pts.append((70 + 26 * _m.cos(t), 84 + 26 * _m.sin(t)))
        p.poly(pts, (255, 255, 255, a))
        p.ellipse(60, 88, 5, 8, (225, 185, 40, a))
        save(p.done(), name, (70, 70))
    for name, a in (("btn_poop", 200), ("btn_poop_pressed", 255)):
        p = Pic(140, 140)
        p.circle(70, 70, 64, (120, 75, 40, a - 60), (255, 255, 255, a), 5)
        w = (255, 255, 255, a)
        p.ellipse(70, 96, 36, 14, w)
        p.ellipse(70, 78, 27, 12, w)
        p.ellipse(70, 61, 18, 10, w)
        p.poly([(62, 54), (78, 54), (74, 38)], w)
        save(p.done(), name, (70, 70))


def icon():
    for size, name, pad in ((512, "icon", 0.0), (432, "icon_fg", 0.2)):
        p = Pic(size, size)
        if name == "icon":
            p.rect(0, 0, size, size, (120, 200, 240, 255), radius=size * 0.18)
            p.ellipse(size / 2, size * 0.9, size * 0.7, size * 0.3, (112, 186, 82, 255))
        sc = size / 512 * (1 - pad)
        tmp = Pic(120, 110)
        quadruped(tmp, "front", None, CAT, 52, 92)
        img = tmp.done().resize((int(120 * 4 * sc), int(110 * 4 * sc)), Image.LANCZOS)
        base = p.done()
        base.alpha_composite(img, (int(size / 2 - img.width / 2), int(size / 2 - img.height / 2 + 10 * sc)))
        base.save(os.path.join(OUT, name + ".png"))
    bg = Image.new("RGBA", (432, 432), (120, 200, 240, 255))
    ImageDraw.Draw(bg).ellipse([432 * 0.15 - 432 * 0.35, 432 * 0.78, 432 * 0.85 + 432 * 0.35, 432 * 1.4], fill=(112, 186, 82, 255))
    bg.save(os.path.join(OUT, "icon_bg.png"))


def main():
    os.makedirs(OUT, exist_ok=True)
    build_ground_atlas()
    palette = [((236, 214, 170, 255), (196, 84, 66, 255)), ((180, 210, 230, 255), (90, 96, 120, 255)),
               ((240, 190, 170, 255), (120, 80, 70, 255)), ((210, 230, 180, 255), (180, 90, 60, 255)),
               ((250, 236, 210, 255), (80, 120, 160, 255))]
    for i, (w, r) in enumerate(palette):
        house(f"house{i}", w, r, seed=i)
    house("bakery", (252, 228, 196, 255), (150, 80, 60, 255), height=60, shop=True, seed=9)
    tree("tree_round", "round", 1)
    tree("tree_round2", "round", 2)
    tree("tree_fruit", "fruit", 3)
    tree("tree_pine", "pine", 4)
    bush("bush", 5)
    bush("bush_flowers", 6, True)
    bench()
    lamp()
    fr = []
    for f in range(2):
        img, anc = fountain(f)
        fr.append(img)
    sheet = Image.new("RGBA", (fr[0].width * 2, fr[0].height), (0, 0, 0, 0))
    for i, img in enumerate(fr):
        sheet.paste(img, (i * img.width, 0))
    save(sheet, "fountain", anc, {"fw": fr[0].width, "fh": fr[0].height, "cols": 2, "rows": 1})
    animal_sheet("cat", CAT, 100, 96, (50, 86))
    animal_sheet("dog", DOG, 120, 100, (58, 90))
    duck_sheet()
    for name, col in (("car_red", (220, 64, 60, 255)), ("car_blue", (60, 110, 220, 255)), ("car_yellow", (245, 196, 40, 255))):
        car(name + "_x", col, "x")
        car(name + "_y", col, "y")
    fish()
    snack()
    hearts()
    ui()
    icon()
    # the same data as a GDScript constant, so no JSON file has to be exported
    gd_dir = os.path.join(ROOT, "scripts", "generated")
    os.makedirs(gd_dir, exist_ok=True)
    with open(os.path.join(gd_dir, "art_meta.gd"), "w") as f:
        f.write("# Generated by tools/gen_art.py - do not edit.\nextends RefCounted\n\nconst META := ")
        f.write(json.dumps(META, indent=1, sort_keys=True))
        f.write("\n")
    print("wrote", len(META), "sprites to", OUT)


if __name__ == "__main__":
    main()
