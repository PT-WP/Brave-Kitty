"""Builds the textures of the two branded shops in the game's toy style: the
companies' own marks and colours, redrawn puffy and rounded (sticker look).
Texts are the companies' own (see their web sites) - don't invent claims.
Data Reverse: blue #0062d9, crimson #c40049 only as a small accent.
TS Treppenlifte: blue #1738b1 -> #7685c9, navy #182449, yellow #f0b400.
Font: Baloo 2 (OFL)."""
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
import os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "brand")
BLUE, SKY, CRIMSON, INK = (0, 98, 217), (64, 156, 255), (196, 0, 73), (38, 44, 74)
TS_BLUE, TS_LIGHT, TS_NAVY, TS_YELLOW = (23, 56, 177), (98, 122, 226), (24, 36, 73), (255, 196, 30)
CREAM = (255, 251, 244)


def font(size, weight=800):
    f = ImageFont.truetype(os.path.join(HERE, "fonts", "Baloo2.ttf"), size)
    f.set_variation_by_axes([weight])
    return f


def vgrad(size, a, b):
    g = Image.new("RGB", (1, size[1]))
    for y in range(size[1]):
        t = y / max(1, size[1] - 1)
        g.putpixel((0, y), tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)))
    return g.resize(size)


def grow(mask, px):
    """Dilate (px > 0) or erode (px < 0) with round corners."""
    m = mask.filter(ImageFilter.GaussianBlur(abs(px)))
    lo = 20 if px > 0 else 235
    return m.point(lambda v: max(0, min(255, (v - lo) * 12 + 128)))


def soften(mask, r):
    """Rounds off sharp corners."""
    return mask.filter(ImageFilter.GaussianBlur(r)).point(lambda v: max(0, min(255, (v - 118) * 10)))


def puffy(mask, top, bottom, k=1.0, border=CREAM):
    """Inflated sticker: gradient fill, shine on top, darker lower edge, thick light border, soft shadow."""
    w, h = mask.size
    out = Image.new("RGBA", mask.size, (0, 0, 0, 0))
    rim = grow(mask, 9 * k)
    sh = ImageChops.offset(rim, 0, int(8 * k)).filter(ImageFilter.GaussianBlur(5 * k)).point(lambda v: int(v * 0.3))
    out.paste((40, 40, 90, 255), (0, 0), sh)
    layer = Image.new("RGBA", mask.size, border + (255,))
    out = Image.alpha_composite(out, Image.composite(layer, Image.new("RGBA", mask.size, (0, 0, 0, 0)), rim))
    body = vgrad(mask.size, top, bottom).convert("RGBA")
    d = int(6 * k)
    low = ImageChops.subtract(mask, ImageChops.offset(mask, 0, -d)).filter(ImageFilter.GaussianBlur(2.5 * k))
    body = Image.composite(Image.new("RGBA", mask.size, tuple(int(c * 0.72) for c in bottom) + (255,)), body, low.point(lambda v: int(v * 0.8)))
    core = grow(mask, -5 * k)
    hi = ImageChops.subtract(core, ImageChops.offset(core, 0, d)).filter(ImageFilter.GaussianBlur(1.5 * k))
    body = Image.composite(Image.new("RGBA", mask.size, (255, 255, 255, 255)), body, hi.point(lambda v: int(v * 0.6)))
    out.paste(body, (0, 0), mask)
    return out


def text_mask(t, f, pad=40):
    x0, y0, x1, y1 = f.getbbox(t)
    m = Image.new("L", (x1 - x0 + 2 * pad, y1 - y0 + 2 * pad), 0)
    ImageDraw.Draw(m).text((pad - x0, pad - y0), t, font=f, fill=255)
    return m


def padded(mask, pad=40):
    b = mask.getbbox()
    m = mask.crop(b)
    out = Image.new("L", (m.width + 2 * pad, m.height + 2 * pad), 0)
    out.paste(m, (pad, pad))
    return out


def paste_c(img, part, cx, cy, width=None, height=None):
    s = width / part.width if width else height / part.height if height else 1
    p = part.resize((int(part.width * s), int(part.height * s)), Image.LANCZOS)
    img.paste(p, (int(cx - p.width / 2), int(cy - p.height / 2)), p)


def clean_edges(im):
    """For cut-out (alpha scissor) textures: no soft shadow, light edge pixels."""
    a = im.split()[3].point(lambda v: max(0, min(255, int((v - 100) * 1.65))))
    solid = im.split()[3].point(lambda v: 255 if v > 200 else 0)
    out = Image.composite(im.convert("RGB"), Image.new("RGB", im.size, CREAM), solid)
    out.putalpha(a)
    return out


def trim(im):
    return im.crop(im.getbbox())


# ------------------------------------------------------------------ logos
def datareverse_logo():
    src = Image.open(os.path.join(HERE, "datareverse_logo_src.png")).convert("RGB")
    src = src.resize((src.width * 2, src.height * 2), Image.LANCZOS)
    # the mark is the only blue thing in the logo
    r, g, b = src.split()
    mark = ImageChops.subtract(b, r).point(lambda v: 255 if v > 90 else 0)
    mark = soften(padded(mark), 4)
    mark = puffy(mark, SKY, BLUE, 1.0)
    f = font(196)
    l1, l2 = (puffy(soften(text_mask(t, f), 2), (78, 86, 128), INK, 1.0) for t in ("DATA", "REVERSE"))
    mark = trim(mark)
    l1, l2 = trim(l1), trim(l2)
    H = 400
    s = H / mark.height
    mark = mark.resize((int(mark.width * s), H), Image.LANCZOS)
    out = Image.new("RGBA", (mark.width + 20 + l2.width, H + 10), (0, 0, 0, 0))
    out.alpha_composite(mark, (0, 0))
    out.alpha_composite(l1, (mark.width + 12, 200 - l1.height + 14))
    out.alpha_composite(l2, (mark.width + 12, 200))
    return trim(out)


def ts_logo():
    src = Image.open(os.path.join(HERE, "tstreppenlifte_logo_src.png")).convert("RGBA")
    a = src.split()[3]
    # opaque white inside the hexagon (wings, chair, stairs) is the drawing
    lum = Image.composite(src.convert("L"), Image.new("L", src.size, 255), a)
    ink = lum.point(lambda v: 255 if v < 190 else 0)
    cols = [ink.crop((x, 0, x + 1, int(ink.height * 0.7))).getbbox() is not None for x in range(ink.width)]
    x0 = cols.index(True)
    x1 = x0
    while cols[x1] or any(cols[x1:x1 + 12]):
        x1 += 1
    hexa = ink.crop((x0, 0, x1, int(ink.height * 0.75)))
    hexa = padded(hexa, 60)
    solid = Image.new("L", hexa.size, 0)
    w, h = hexa.size
    p = 60
    ImageDraw.Draw(solid).polygon([(w / 2, p), (w - p, p + (h - 2 * p) * 0.25), (w - p, p + (h - 2 * p) * 0.75),
                                   (w / 2, h - p), (p, p + (h - 2 * p) * 0.75), (p, p + (h - 2 * p) * 0.25)], fill=255)
    solid = soften(solid, 16)
    drawing = soften(ImageChops.subtract(grow(solid, -6), hexa), 2)
    drawing = grow(drawing, 2)
    badge = puffy(solid, TS_LIGHT, TS_BLUE, 1.6)
    badge.paste(CREAM + (255,), (0, 0), drawing)
    badge = trim(badge)
    ts = trim(puffy(soften(text_mask("TS", font(620), 60), 4), TS_LIGHT, TS_BLUE, 1.6))
    sub = trim(puffy(text_mask("TREPPENLIFTE", font(150)), TS_BLUE, TS_NAVY, 0.7))
    s = 560 / badge.height
    badge = badge.resize((int(badge.width * s), 560), Image.LANCZOS)
    s = 500 / ts.height
    ts = ts.resize((int(ts.width * s), 500), Image.LANCZOS)
    W = badge.width + ts.width + 10
    sub = sub.resize((W, int(sub.height * W / sub.width)), Image.LANCZOS)
    out = Image.new("RGBA", (W, 560 + sub.height), (0, 0, 0, 0))
    out.alpha_composite(badge, (0, 0))
    out.alpha_composite(ts, (badge.width + 10, 30))
    out.alpha_composite(sub, (0, 560))
    return out


# ------------------------------------------------------------------ pictures
def smile(d, x, y, s, col=(50, 42, 66)):
    for k in (-1, 1):
        d.ellipse([x + k * 46 * s - 15 * s, y - 20 * s, x + k * 46 * s + 15 * s, y + 20 * s], fill=col)
        d.ellipse([x + k * 46 * s - 3 * s, y - 14 * s, x + k * 46 * s + 9 * s, y - 2 * s], fill="white")
        d.ellipse([x + k * 84 * s - 20 * s, y + 16 * s, x + k * 84 * s + 20 * s, y + 40 * s], fill=(255, 158, 168))
    d.arc([x - 30 * s, y - 6 * s, x + 30 * s, y + 42 * s], 20, 160, fill=col, width=int(9 * s))


def soft_shadow(im, box, r):
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).ellipse(box, fill=90)
    im.paste((30, 40, 100), (0, 0), m.filter(ImageFilter.GaussianBlur(r)))


def happy_drive(im, cx, cy, s):
    """A hard disk with a face and a sticking plaster."""
    soft_shadow(im, [cx - 190 * s, cy + 150 * s, cx + 190 * s, cy + 215 * s], 12)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([cx - 160 * s, cy - 200 * s, cx + 160 * s, cy + 190 * s], 46 * s, fill=(150, 166, 200))
    d.rounded_rectangle([cx - 160 * s, cy - 200 * s, cx + 160 * s, cy + 172 * s], 46 * s, fill=(226, 234, 248))
    d.ellipse([cx - 122 * s, cy - 168 * s, cx + 122 * s, cy + 76 * s], fill=(190, 206, 234))
    d.ellipse([cx - 110 * s, cy - 162 * s, cx + 110 * s, cy + 58 * s], fill=(247, 250, 255))
    smile(d, cx, cy - 62 * s, 0.85 * s)
    d.rounded_rectangle([cx - 110 * s, cy + 104 * s, cx + 30 * s, cy + 132 * s], 14 * s, fill=(190, 206, 234))
    d.ellipse([cx + 72 * s, cy + 98 * s, cx + 112 * s, cy + 138 * s], fill=(122, 214, 150))
    pl = Image.new("RGBA", (int(190 * s), int(70 * s)), (0, 0, 0, 0))
    p = ImageDraw.Draw(pl)
    p.rounded_rectangle([0, 0, pl.width - 1, pl.height - 1], 34 * s, fill=(255, 205, 160, 255))
    p.rounded_rectangle([62 * s, 8 * s, 128 * s, 62 * s], 10 * s, fill=(255, 226, 196, 255))
    pl = pl.rotate(38, expand=True, resample=Image.BICUBIC)
    im.paste(pl, (int(cx + 50 * s), int(cy - 235 * s)), pl)


def happy_lift(im, cx, cy, s):
    """A smiling stair-lift chair on its rail."""
    d = ImageDraw.Draw(im)
    for i in range(5):  # stairs, rising to the right
        x = cx - 330 * s + i * 132 * s
        d.rounded_rectangle([x, cy + 190 * s - i * 62 * s, x + 150 * s, cy + 260 * s], 14 * s, fill=(206, 218, 250))
        d.rounded_rectangle([x, cy + 190 * s - i * 62 * s, x + 150 * s, cy + 214 * s - i * 62 * s], 12 * s, fill=(240, 244, 255))
    d.line([cx - 320 * s, cy + 190 * s, cx + 320 * s, cy - 110 * s], fill=TS_NAVY, width=int(22 * s))
    d.line([cx - 320 * s, cy + 184 * s, cx + 320 * s, cy - 116 * s], fill=(120, 140, 210), width=int(10 * s))
    d.rounded_rectangle([cx - 24 * s, cy - 10 * s, cx + 24 * s, cy + 60 * s], 12 * s, fill=TS_NAVY)
    d.rounded_rectangle([cx - 104 * s, cy - 250 * s, cx + 104 * s, cy + 6 * s], 54 * s, fill=(222, 160, 10))
    d.rounded_rectangle([cx - 104 * s, cy - 258 * s, cx + 104 * s, cy - 8 * s], 54 * s, fill=TS_YELLOW)
    smile(d, cx, cy - 160 * s, 0.85 * s)
    d.rounded_rectangle([cx - 130 * s, cy - 54 * s, cx + 130 * s, cy + 22 * s], 34 * s, fill=(222, 160, 10))
    d.rounded_rectangle([cx - 130 * s, cy - 62 * s, cx + 130 * s, cy + 8 * s], 34 * s, fill=(255, 214, 90))
    for k in (-1, 1):
        d.rounded_rectangle([cx + k * 128 * s - 22 * s, cy - 130 * s, cx + k * 128 * s + 22 * s, cy - 20 * s], 20 * s, fill=(255, 214, 90))


# ------------------------------------------------------------------ surfaces
W = H = 1024


def centered(d, y, t, f, fill, w=W):
    d.text((w / 2, y), t, font=f, fill=fill, anchor="mm")


def board_logo(logo, name):
    """Transparent logo for the inflated sign board (ShopFront)."""
    h = 360
    logo = clean_edges(logo.resize((int(logo.width * h / logo.height), h), Image.LANCZOS))
    logo.save(os.path.join(OUT, name + "_logo.png"))


def poster_a(logo, band, lines, f_lines, accent, name, logo_w):
    im = Image.new("RGB", (W, H), CREAM)
    paste_c(im, logo, W / 2, 270, width=logo_w)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([60, 520, W - 60, 520 + 78 * len(band) + 50], 60, fill=tuple(int(c * 0.75) for c in accent))
    d.rounded_rectangle([60, 508, W - 60, 508 + 78 * len(band) + 50], 60, fill=accent)
    for i, (t, c) in enumerate(band):
        centered(d, 508 + 25 + 44 + i * 78, t, font(84 if len(band) == 1 else 72), c)
    for i, t in enumerate(lines):
        centered(d, 810 + i * 84 if len(lines) > 1 else 845, t, font(f_lines, 700), INK)
    im.save(os.path.join(OUT, name + "_window_a.png"))


def poster_b(top, bottom, lines, sub, picture, accent, name):
    im = vgrad((W, H), top, bottom)
    d = ImageDraw.Draw(im)
    for x, y, r in [(130, 560, 60), (900, 480, 90), (860, 900, 46), (110, 900, 84)]:  # soft bubbles
        d.ellipse([x - r, y - r, x + r, y + r], fill=tuple(min(255, c + 22) for c in im.getpixel((x, y))))
    for i, t in enumerate(lines):
        centered(d, 105 + i * 108, t, font(112), "white")
    picture(im, W / 2, 640, 0.98)
    centered(d, 940, sub, font(66, 700), accent)
    im.save(os.path.join(OUT, name + "_window_b.png"))


def door(logo, col, name, logo_w):
    DW, DH = 800, 1020
    im = vgrad((DW, DH), (206, 234, 250), (176, 212, 238))
    d = ImageDraw.Draw(im)
    for x in (-60, 330, 640):  # cartoon reflections
        d.polygon([(x + 150, 0), (x + 230, 0), (x - 120, DH), (x - 200, DH)], fill=(224, 243, 253))
    dark = tuple(int(c * 0.8) for c in col)
    dl, dr, tr = 180, DW - 180, 130
    for b in ([0, 0, DW, 30], [0, DH - 30, DW, DH], [0, 0, 30, DH], [DW - 30, 0, DW, DH], [0, tr, DW, tr + 26],
              [dl - 14, tr, dl + 14, DH], [dr - 14, tr, dr + 14, DH]):
        d.rectangle(b, fill=CREAM)
    d.rounded_rectangle([dl + 14, tr + 26, dr - 14, DH - 20], 34, outline=dark, width=30)
    d.rounded_rectangle([dl + 14, tr + 26, dr - 14, DH - 26], 34, outline=col, width=24)
    d.rectangle([dl + 40, DH - 190, dr - 40, DH - 46], fill=col)
    d.rounded_rectangle([dr - 92, 560, dr - 62, 730], 15, fill=(255, 205, 90))
    d.rounded_rectangle([dl + 54, 300, dr - 54, 490], 40, fill=CREAM)
    paste_c(im, logo, DW / 2, 395, width=logo_w)
    im.save(os.path.join(OUT, name + "_door.png"))


if __name__ == "__main__":
    dr_logo = datareverse_logo()
    t_logo = ts_logo()
    board_logo(dr_logo, "datareverse")
    board_logo(t_logo, "tstreppenlifte")
    poster_a(dr_logo, [("DATENRETTUNG", "white")], ["Festplatte · SSD · RAID", "Handy · USB-Stick · Server"], 64, BLUE, "datareverse", 860)
    poster_a(t_logo, [("Ihr Treppenlift-Anbieter", "white"), ("vor Ort", TS_YELLOW)], ["Einbau · Wartung · Reparatur"], 66, TS_BLUE, "tstreppenlifte", 640)
    poster_b(SKY, BLUE, ["Wir retten da,", "wo andere", "aufgeben!"], "Professionelle Datenrettung", happy_drive, "white", "datareverse")
    poster_b(TS_LIGHT, TS_BLUE, ["Treppenlifte", "für jede", "Wohnsituation"], "Erstberatung", happy_lift, TS_YELLOW, "tstreppenlifte")
    door(dr_logo, BLUE, "datareverse", 305)
    door(t_logo, TS_BLUE, "tstreppenlifte", 230)
    print("ok")
