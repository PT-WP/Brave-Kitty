#!/usr/bin/env python3
"""Draws the shop names for the toy sign boards (ShopFront) in German and
English to assets/signs/. Names and translations are read from the game code.

Run:  python3 tools/gen_signs.py
"""
import os
import re
import gen_brand as gb

ROOT = os.path.join(gb.HERE, "..")
OUT = os.path.join(ROOT, "assets", "signs")
front = open(os.path.join(ROOT, "scripts", "world", "shop_front.gd"), encoding="utf-8").read()
texts = open(os.path.join(ROOT, "scripts", "autoload", "translations.gd"), encoding="utf-8").read()

for name, file, col in re.findall(r'"([^"]+)": \["(\w+)", Color\("(\w{6})"\)', front):
    english = re.search(r'\t"%s": "([^"]+)"' % re.escape(name), texts).group(1)
    c = tuple(int(col[i:i + 2], 16) for i in (0, 2, 4))
    top, bottom = tuple(int(v * 0.88) for v in c), tuple(int(v * 0.62) for v in c)
    for lang, text in (("de", name), ("en", english)):
        words = text.split(" ") if len(text) > 9 else [text]  # long names on two lines
        lines = [gb.trim(gb.puffy(gb.soften(gb.text_mask(w, gb.font(150)), 2), top, bottom, 0.9)) for w in words]
        gap = -14
        w, h = max(l.width for l in lines), sum(l.height for l in lines) + gap * (len(lines) - 1)
        im = gb.Image.new("RGBA", (w, h), (0, 0, 0, 0))
        y = 0
        for l in lines:
            im.alpha_composite(l, ((w - l.width) // 2, y))
            y += l.height + gap
        gb.clean_edges(im).save(os.path.join(OUT, "%s_%s.png" % (file, lang)))
print("ok")
