"""Текстуры «живости»: цветы и травинки (атлас), рисунки мелом, мурал, крыло бабочки, пух.
python3 tools/textures_life.py → assets/textures/life/*.png"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "assets", "textures", "life")
FONT = os.path.join(ROOT, "assets", "fonts", "Unbounded.ttf")
os.makedirs(OUT, exist_ok=True)
R = random.Random(5)


def hexc(h, a=255):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


def font(size, w=800):
    f = ImageFont.truetype(FONT, size)
    f.set_variation_by_axes([w])
    return f


# ================================================================ цветы (атлас 4×2, клетка 256)

S = 2  # рисуем вдвое крупнее и уменьшаем — сглаживание
CELL = 256 * S


def blade(d, x0, y0, h, lean, w, col):
    """Травинка — изогнутый треугольник."""
    pts_l, pts_r = [], []
    for i in range(9):
        t = i / 8
        x = x0 + lean * t * t * h
        y = y0 - t * h
        ww = w * (1 - t)
        pts_l.append((x - ww, y))
        pts_r.append((x + ww, y))
    d.polygon(pts_l + pts_r[::-1], fill=col)


def stem(d, x0, y0, x1, y1, col, w=4):
    mx = (x0 + x1) / 2 + R.uniform(-10, 10) * S
    pts = []
    for i in range(9):
        t = i / 8
        x = (1 - t) ** 2 * x0 + 2 * (1 - t) * t * mx + t * t * x1
        y = (1 - t) ** 2 * y0 + 2 * (1 - t) * t * (y0 + y1) / 2 + t * t * y1
        pts.append((x, y))
    d.line(pts, fill=col, width=w * S)


def leaves(d, n=14, h=(90, 170), cols=("4e9b3a", "3d8530", "62b046")):
    for _ in range(n):
        x = CELL / 2 + R.uniform(-70, 70) * S
        blade(d, x, CELL - 4, R.uniform(*h) * S, R.uniform(-0.5, 0.5), R.uniform(5, 9) * S, hexc(R.choice(cols)))


def petals_round(d, cx, cy, r, n, col, center, pr=0.55):
    for i in range(n):
        a = i / n * math.tau
        px, py = cx + math.cos(a) * r * 0.7, cy + math.sin(a) * r * 0.7
        d.ellipse([px - r * pr, py - r * pr, px + r * pr, py + r * pr], fill=col)
    d.ellipse([cx - r * 0.38, cy - r * 0.38, cx + r * 0.38, cy + r * 0.38], fill=center)


def tulip(d, cx, cy, r, col, dark):
    d.ellipse([cx - r, cy - r * 1.1, cx + r, cy + r * 0.9], fill=col)
    d.polygon([(cx - r, cy - r * 0.2), (cx - r * 0.55, cy - r * 1.6), (cx - r * 0.1, cy - r * 0.6)], fill=col)
    d.polygon([(cx + r, cy - r * 0.2), (cx + r * 0.55, cy - r * 1.6), (cx + r * 0.1, cy - r * 0.6)], fill=col)
    d.polygon([(cx - r * 0.35, cy - r * 0.6), (cx, cy - r * 1.75), (cx + r * 0.35, cy - r * 0.6)], fill=dark)


def cell_grass():
    im = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    leaves(d, 34, (110, 230), ("5aa83e", "448f31", "6cbf4c", "3a7d2a", "88c95a"))
    return im


def cell_flowers(kind):
    im = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    leaves(d, 12, (70, 140))
    n = {"dand": 5, "puff": 4, "tulip_r": 4, "tulip_y": 4, "daisy": 6, "marigold": 6, "petunia": 6}[kind]
    for i in range(n):
        x = CELL / 2 + (i - (n - 1) / 2) * 34 * S + R.uniform(-10, 10) * S
        top = CELL - R.uniform(150, 215) * S
        stem(d, CELL / 2 + R.uniform(-30, 30) * S, CELL - 4, x, top, hexc("3f8a33"))
        r = R.uniform(17, 22) * S
        if kind == "dand":
            petals_round(d, x, top, r, 14, hexc("ffd21f"), hexc("f2a900"), 0.42)
        elif kind == "puff":
            for k in range(26):
                a = k / 26 * math.tau
                d.line([(x, top), (x + math.cos(a) * r * 1.2, top + math.sin(a) * r * 1.2)], fill=hexc("ffffff", 230), width=2 * S)
                d.ellipse([x + math.cos(a) * r * 1.2 - 3 * S, top + math.sin(a) * r * 1.2 - 3 * S,
                           x + math.cos(a) * r * 1.2 + 3 * S, top + math.sin(a) * r * 1.2 + 3 * S], fill=hexc("ffffff", 240))
            d.ellipse([x - 5 * S, top - 5 * S, x + 5 * S, top + 5 * S], fill=hexc("d9cfa0"))
        elif kind == "tulip_r":
            tulip(d, x, top, r * 0.9, hexc(R.choice(["e8333a", "ff4d6d", "d11f4a"])), hexc("b01530"))
        elif kind == "tulip_y":
            tulip(d, x, top, r * 0.9, hexc(R.choice(["ffc21a", "ff9a1f", "ffd84a"])), hexc("e07b00"))
        elif kind == "daisy":
            petals_round(d, x, top, r, 12, hexc("ffffff"), hexc("ffc928"), 0.38)
        elif kind == "marigold":
            petals_round(d, x, top, r, 10, hexc(R.choice(["ff8c1a", "ffa11f", "f2711c"])), hexc("c8500a"), 0.5)
            petals_round(d, x, top, r * 0.6, 8, hexc("ffb43a"), hexc("d8600a"), 0.5)
        elif kind == "petunia":
            petals_round(d, x, top, r, 5, hexc(R.choice(["c13fd9", "e05ab5", "8e5bf0", "ff6fae"])), hexc("fff2a8"), 0.62)
    return im


def flowers_atlas():
    cells = [cell_grass(), cell_flowers("dand"), cell_flowers("puff"), cell_flowers("tulip_r"),
             cell_flowers("tulip_y"), cell_flowers("daisy"), cell_flowers("marigold"), cell_flowers("petunia")]
    atlas = Image.new("RGBA", (CELL * 4, CELL * 2), (0, 0, 0, 0))
    for i, c in enumerate(cells):
        atlas.paste(c, ((i % 4) * CELL, (i // 4) * CELL))
    atlas = atlas.resize((1024, 512), Image.LANCZOS)
    # цвет под прозрачными пикселями = цвет соседей (без тёмной каймы на мипмапах)
    rgb = atlas.convert("RGB").filter(ImageFilter.MaxFilter(5))
    a = atlas.getchannel("A")
    base = Image.composite(atlas.convert("RGB"), rgb, a)
    base.putalpha(a)
    base.save(os.path.join(OUT, "flowers.png"))
    print("flowers")


# ================================================================ мел

def chalkify(im, col=(250, 250, 245)):
    """Белый рисунок → «мел»: зернистая прозрачность, слегка неровные края."""
    a = np.asarray(im.getchannel("A"), float) / 255
    h, w = a.shape
    grain = np.random.default_rng(3).random((h, w))
    blur = np.asarray(im.getchannel("A").filter(ImageFilter.GaussianBlur(1.2)), float) / 255
    alpha = np.clip(blur * (0.55 + 0.45 * grain) * 1.15, 0, 1) * (grain > 0.12)
    rgb = np.zeros((h, w, 3))
    rgb[:] = np.array(col) / 255
    c = np.asarray(im.convert("RGB"), float) / 255
    rgb = np.where(a[..., None] > 0.01, c, rgb)
    out = np.dstack([rgb, alpha * 0.92])
    return Image.fromarray((out * 255).astype(np.uint8), "RGBA")


def chalk_line(d, pts, col, w):
    jittered = [(x + R.uniform(-1.5, 1.5), y + R.uniform(-1.5, 1.5)) for x, y in pts]
    d.line(jittered, fill=col, width=w, joint="curve")


def hopscotch():
    W, H = 512, 1024
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = hexc("ffffff")
    s = 150
    rows = [[1], [2], [3], [4, 5], [6], [7, 8], [9], [10]]
    y = H - 30
    n = 1
    f = font(74)
    for row in rows:
        if len(row) == 1:
            x0 = W / 2 - s / 2
            chalk_line(d, [(x0, y), (x0 + s, y), (x0 + s, y - s * 0.72), (x0, y - s * 0.72), (x0, y)], c, 8)
            d.text((W / 2, y - s * 0.36), str(row[0]), font=f, fill=hexc(R.choice(["ffe066", "ff8fab", "8fd3ff", "b7f28a"])), anchor="mm")
        else:
            for k, num in enumerate(row):
                x0 = W / 2 - s + k * s
                chalk_line(d, [(x0, y), (x0 + s, y), (x0 + s, y - s * 0.72), (x0, y - s * 0.72), (x0, y)], c, 8)
                d.text((x0 + s / 2, y - s * 0.36), str(num), font=f, fill=hexc(R.choice(["ffe066", "ff8fab", "8fd3ff", "b7f28a"])), anchor="mm")
        y -= s * 0.72
    # «небо» — полукруг сверху
    d.arc([W / 2 - s / 2, y - s * 0.5, W / 2 + s / 2, y + s * 0.5], 180, 360, fill=c, width=8)
    chalkify(im).save(os.path.join(OUT, "chalk_hopscotch.png"))


def heart():
    W = 512
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pts = []
    for i in range(80):
        t = i / 79 * math.tau
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((W / 2 + x * 14, W / 2 - y * 14 - 10))
    d.polygon(pts, fill=hexc("ff7aa8", 120))
    chalk_line(d, pts + [pts[0]], hexc("ff5c93"), 12)
    d.text((W / 2, W / 2 - 20), "ТОМА", font=font(78), fill=hexc("ffffff"), anchor="mm")
    for k in range(3):  # три маленьких сердечка
        hx, hy = W / 2 + (k - 1) * 56, W / 2 + 62
        small = [(hx + 16 * math.sin(t) ** 3 * 1.3, hy - (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) * 1.3)
                 for t in [i / 39 * math.tau for i in range(40)]]
        d.polygon(small, fill=hexc("ffe066"))
    chalkify(im).save(os.path.join(OUT, "chalk_heart.png"))


def sun():
    W = 512
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = W / 2
    d.ellipse([c - 110, c - 110, c + 110, c + 110], fill=hexc("ffd84a", 150), outline=hexc("ffc21a"), width=12)
    for i in range(14):
        a = i / 14 * math.tau
        chalk_line(d, [(c + math.cos(a) * 140, c + math.sin(a) * 140), (c + math.cos(a) * 225, c + math.sin(a) * 225)], hexc("ffb52e"), 12)
    d.arc([c - 55, c - 30, c + 55, c + 60], 20, 160, fill=hexc("ffffff"), width=10)
    d.ellipse([c - 50, c - 45, c - 25, c - 20], fill=hexc("ffffff"))
    d.ellipse([c + 25, c - 45, c + 50, c - 20], fill=hexc("ffffff"))
    chalkify(im).save(os.path.join(OUT, "chalk_sun.png"))


def doodles():
    """Цветочки, звёзды, кот и надпись — всё в одном рисунке 1024×512."""
    W, H = 1024, 512
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i, (x, col) in enumerate([(110, "ff8fab"), (260, "8fd3ff"), (410, "ffe066")]):
        chalk_line(d, [(x, H - 40), (x + R.uniform(-10, 10), H - 220)], hexc("9be27a"), 9)
        chalk_line(d, [(x, H - 120), (x + 45, H - 150)], hexc("9be27a"), 8)
        for k in range(6):
            a = k / 6 * math.tau
            px, py = x + math.cos(a) * 42, H - 230 + math.sin(a) * 42
            d.ellipse([px - 26, py - 26, px + 26, py + 26], outline=hexc(col), width=9, fill=hexc(col, 90))
        d.ellipse([x - 18, H - 248, x + 18, H - 212], fill=hexc("ffffff"))
    # звёзды
    for (x, y, r) in [(560, 120, 50), (690, 220, 36), (600, 330, 30)]:
        pts = []
        for k in range(11):
            rr = r if k % 2 == 0 else r * 0.45
            a = -math.pi / 2 + k / 10 * math.tau
            pts.append((x + math.cos(a) * rr, y + math.sin(a) * rr))
        chalk_line(d, pts, hexc("ffe066"), 8)
    # котик
    cx, cy = 860, 300
    d.ellipse([cx - 90, cy - 40, cx + 90, cy + 130], outline=hexc("ffffff"), width=10)
    d.ellipse([cx - 65, cy - 150, cx + 65, cy - 20], outline=hexc("ffffff"), width=10)
    chalk_line(d, [(cx - 60, cy - 110), (cx - 55, cy - 185), (cx - 15, cy - 145)], hexc("ffffff"), 10)
    chalk_line(d, [(cx + 60, cy - 110), (cx + 55, cy - 185), (cx + 15, cy - 145)], hexc("ffffff"), 10)
    d.ellipse([cx - 35, cy - 100, cx - 15, cy - 80], fill=hexc("8fd3ff"))
    d.ellipse([cx + 15, cy - 100, cx + 35, cy - 80], fill=hexc("8fd3ff"))
    chalk_line(d, [(cx + 85, cy + 90), (cx + 150, cy + 40), (cx + 140, cy - 30)], hexc("ffffff"), 10)
    d.text((300, 60), "ДВОР ТОП", font=font(64), fill=hexc("8fd3ff"), anchor="mm")
    chalkify(im).save(os.path.join(OUT, "chalk_doodles.png"))


# ================================================================ мурал (торец/фасад дома)

def mural():
    W, H = 1024, 1024
    im = Image.new("RGBA", (W, H), hexc("7fc8ff"))
    d = ImageDraw.Draw(im)
    for y in range(H):  # небо: от бирюзового к персиковому
        t = y / H
        c0, c1 = np.array([64, 196, 232]), np.array([255, 196, 150])
        c = (c0 + (c1 - c0) * min(1, t * 1.4)).astype(int)
        d.line([(0, y), (W, y)], fill=tuple(c) + (255,))
    # солнце с кольцами
    for r, col in [(250, "ffe7a3"), (200, "ffd166"), (150, "ffb703")]:
        d.ellipse([W * 0.68 - r, 250 - r, W * 0.68 + r, 250 + r], fill=hexc(col))
    # горы со снегом
    def ridge(base, amp, col, snow, seed):
        rr = random.Random(seed)
        pts = [(0, H)]
        x = 0
        peaks = []
        while x <= W:
            y = base - rr.uniform(0.2, 1.0) * amp
            pts.append((x, y))
            peaks.append((x, y))
            x += rr.uniform(70, 140)
        pts.append((W, H))
        d.polygon(pts, fill=hexc(col))
        if snow:
            for i in range(1, len(peaks) - 1):
                px, py = peaks[i]
                if py < base - amp * 0.55:
                    lx, ly = peaks[i - 1]
                    rx, ry = peaks[i + 1]
                    k = 0.32
                    d.polygon([(px, py), (px + (lx - px) * k, py + (ly - py) * k + 14),
                               (px + (lx - px) * k * 0.5, py + (ly - py) * k * 0.5 + 30),
                               (px + (rx - px) * k * 0.5, py + (ry - py) * k * 0.5 + 24),
                               (px + (rx - px) * k, py + (ry - py) * k + 10)], fill=hexc("ffffff"))
    ridge(560, 300, "5b6fd6", True, 1)
    ridge(660, 170, "4b55b8", True, 2)
    ridge(780, 120, "38a169", False, 3)
    d.rectangle([0, 820, W, H], fill=hexc("2f855a"))
    # большое красное яблоко с листком
    ax, ay = 300, 690
    d.ellipse([ax - 185, ay - 165, ax + 45, ay + 165], fill=hexc("e63946"))
    d.ellipse([ax - 45, ay - 165, ax + 185, ay + 165], fill=hexc("e63946"))
    d.ellipse([ax - 150, ay - 60, ax + 150, ay + 175], fill=hexc("e63946"))
    d.ellipse([ax - 130, ay - 110, ax - 60, ay - 20], fill=hexc("ff8a8a"))
    d.line([(ax, ay - 150), (ax + 20, ay - 240)], fill=hexc("6b3e1f"), width=22)
    d.ellipse([ax + 20, ay - 270, ax + 150, ay - 200], fill=hexc("52b788"))
    # орнамент «кошкар мүйіз» по низу и верху
    def horns(y0, col):
        for x in range(32, W, 96):
            for side in (-1, 1):
                pts = []
                for k in range(40):
                    t = k / 39
                    a = t * math.pi * 1.6
                    r = 30 * (1 - t * 0.75)
                    pts.append((x + side * (12 + math.sin(a) * r), y0 - 8 - (1 - math.cos(a)) * r * 0.9))
                d.line(pts, fill=hexc(col), width=10, joint="curve")
            d.line([(x, y0), (x, y0 - 30)], fill=hexc(col), width=10)
    d.rectangle([0, H - 80, W, H], fill=hexc("1d3557"))
    horns(H - 18, "ffd166")
    d.rectangle([0, 0, W, 64], fill=hexc("1d3557"))
    d.text((W / 2, 32), "АЛМА  •  ДОМ  •  ДВОР", font=font(40), fill=hexc("ffd166"), anchor="mm")
    im.convert("RGB").save(os.path.join(OUT, "mural.png"))


# ================================================================ бабочка и пух

def butterfly():
    W = 128
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # одно крыло (правое): корень у левого края
    d.ellipse([4, 8, 120, 74], fill=hexc("ffffff"))
    d.ellipse([4, 60, 92, 122], fill=hexc("f0f0f0"))
    d.ellipse([70, 20, 100, 48], fill=hexc("303040"))
    d.ellipse([78, 27, 92, 41], fill=hexc("ffffff"))
    d.ellipse([40, 84, 62, 106], fill=hexc("303040"))
    im = im.filter(ImageFilter.SMOOTH)
    im.save(os.path.join(OUT, "butterfly_wing.png"))


def fluff():
    W = 64
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for k in range(18):
        a = k / 18 * math.tau
        d.line([(32, 32), (32 + math.cos(a) * 26, 32 + math.sin(a) * 26)], fill=(255, 255, 255, 180), width=2)
    d.ellipse([27, 27, 37, 37], fill=(255, 255, 250, 255))
    im = im.filter(ImageFilter.GaussianBlur(0.8))
    im.save(os.path.join(OUT, "fluff.png"))


def notices():
    """Доска объявлений в подъезде: пробка и разноцветные листочки."""
    W, H = 768, 512
    im = Image.new("RGBA", (W, H), hexc("c49563"))
    d = ImageDraw.Draw(im)
    rr = random.Random(9)
    for _ in range(3000):
        x, y = rr.randrange(W), rr.randrange(H)
        d.point((x, y), fill=hexc(rr.choice(["a87a4a", "d6a874", "b8885a"])))
    d.rectangle([0, 0, W - 1, H - 1], outline=hexc("6b4a2b"), width=18)
    notes = [("ПОТЕРЯЛСЯ\nКОТ МУРЗИК\nрыжий!", "fff59d", -4), ("ПРОДАМ\nГАРАЖ\nнедорого", "ffffff", 3),
             ("УБОРКА\nПОДЪЕЗДА\nв субботу!", "b3e5fc", -2), ("НЕ КУРИТЬ!", "ffcdd2", 5),
             ("ЗАПИСЬ\nНА ТАНЦЫ\nсамба!", "f8bbd0", -6), ("СВЕТ\nОТКЛЮЧАТ\nв 10:00", "dcedc8", 2)]
    f = ImageFont.truetype(os.path.join(ROOT, "assets", "fonts", "Rubik.ttf"), 30)
    f.set_variation_by_axes([700])
    pos = [(40, 40), (290, 30), (520, 50), (60, 290), (300, 270), (540, 300)]
    for (txt, col, ang), (x, y) in zip(notes, pos):
        note = Image.new("RGBA", (210, 180), hexc(col))
        nd = ImageDraw.Draw(note)
        nd.multiline_text((105, 90), txt, font=f, fill=hexc("2b2b2b"), anchor="mm", align="center", spacing=6)
        note = note.rotate(ang, expand=True, resample=Image.BICUBIC)
        im.paste(note, (x, y), note)
        d.ellipse([x + 95, y + 2, x + 115, y + 22], fill=hexc(rr.choice(["e53935", "1e88e5", "43a047"])))
    im.convert("RGB").save(os.path.join(OUT, "notices.png"))


if __name__ == "__main__":
    notices()
    flowers_atlas()
    hopscotch(); heart(); sun(); doodles()
    mural(); butterfly(); fluff()
    print("done")
