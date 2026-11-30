"""Мебель v2 для «Квартиры» — НАСТОЯЩИЕ размеры (метры), больше деталей.
Запуск:  python3 apartment_v2.py [out_dir]   → assets/models/apartment2/<name>.glb
Оси Blender: X — ширина, Y — глубина, Z — высота; низ на z=0, центр по XY.
Фасад смотрит в -Y Blender → в Godot это +Z (после экспорта Y-up)."""
import bpy, math, sys, os, random
sys.path.insert(0, os.path.dirname(__file__))
import apartment_props as K
from apartment_props import mat, srgb, box, cyl, sphere, torus, cushion, reset

K.OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "apartment2")
os.makedirs(K.OUT, exist_ok=True)
export = K.export
R = random.Random(3)

OAK = lambda: mat("oak", srgb("c8955e"), 0.45, coat=0.25)
WALNUT = lambda: mat("walnut", srgb("6a4428"), 0.4, coat=0.3)
WHITE = lambda: mat("white", srgb("f3f1ec"), 0.35)
CREAM = lambda: mat("cream", srgb("efe3cf"), 0.5)
PINK = lambda: mat("pink_fabric", srgb("f2a7bd"), 0.85, sheen=0.9)
LILAC = lambda: mat("lilac_fabric", srgb("c9b3e6"), 0.85, sheen=0.9)
MINT = lambda: mat("mint", srgb("a9dcc6"), 0.5)
GREY_F = lambda: mat("grey_fabric", srgb("9a96a0"), 0.9, sheen=0.6)
BLACK = lambda: mat("black", srgb("202024"), 0.45)
CHROME = lambda: mat("chrome", srgb("dfe2e7"), 0.12, metal=1.0)
BRASS = lambda: mat("brass", srgb("d8b25a"), 0.25, metal=1.0)
CERAMIC = lambda: mat("ceramic", srgb("fbfbf8"), 0.08, coat=0.7)
GLASS = lambda: mat("glass", srgb("bfe3ff"), 0.03, coat=1.0)
GREEN = lambda: mat("leaf", srgb("4c9a52"), 0.55, sheen=0.4)
GREEN2 = lambda: mat("leaf2", srgb("6cbf5e"), 0.55, sheen=0.4)
TERRA = lambda: mat("terracotta", srgb("c96f45"), 0.7)
LEATHER = lambda: mat("leatherette", srgb("7a3b2a"), 0.55, coat=0.2)
SCREEN = lambda: mat("screen", srgb("1a2233"), 0.1, coat=1.0, emit=0.0)
LAMP = lambda: mat("lamp_glow", srgb("fff0c8"), 0.3, emit=4.0)
RED = lambda: mat("red", srgb("e2514c"), 0.5)
YELLOW = lambda: mat("yellow", srgb("f2c94c"), 0.5)
BLUE = lambda: mat("blue", srgb("5b8def"), 0.5)
BOOKS = [lambda c=c: mat("book_" + c, srgb(c), 0.7) for c in ("e2514c", "5b8def", "f2c94c", "6cbf5e", "b07ad6", "f08a5d", "2f3b52")]


def books_row(x0, y, z, length, h=0.24, depth=0.16):
    x = x0
    while x < x0 + length - 0.03:
        w = R.uniform(0.025, 0.05)
        hh = h * R.uniform(0.75, 1.0)
        tilt = R.uniform(-0.04, 0.04) if R.random() < 0.2 else 0
        box((w, depth, hh), (x + w / 2, y, z + hh / 2), R.choice(BOOKS)(), 0.004, rot=(0, tilt, 0))
        x += w + 0.002


def leaves(cx, cy, z, n=10, spread=0.22, size=0.16, m=None):
    for i in range(n):
        a = i * 2.4 + R.random()
        r = spread * R.uniform(0.2, 1.0)
        sphere(size * R.uniform(0.7, 1.2), (cx + math.cos(a) * r, cy + math.sin(a) * r, z + R.uniform(0, spread * 1.6)),
               (m or R.choice([GREEN, GREEN2]))(), (1.0, 0.55, 0.3))


# ================================================================ кровать (босс) — части

def bed_parts():
    W, L = 1.8, 2.1
    reset()   # каркас: деревянная рама с ножками
    box((W + 0.1, L + 0.06, 0.22), (0, 0, 0.24), WALNUT(), 0.03)
    for x in (-W / 2, W / 2):
        for y in (-L / 2, L / 2):
            cyl(0.04, 0.14, (x, y, 0.07), WALNUT())
    export("bed_frame")
    reset()   # матрас
    box((W - 0.04, L - 0.06, 0.22), (0, 0, 0.11), mat("mattress", srgb("f6f3ee"), 0.85, sheen=0.5), 0.06, 4)
    export("bed_mattress")
    reset()   # одеяло: свисает по бокам, покрывает 3/4 длины
    cushion((W + 0.16, L * 0.72, 0.12), (0, 0, 0.06), PINK(), 0.12)
    for x in (-(W / 2 + 0.06), W / 2 + 0.06):
        box((0.05, L * 0.72, 0.3), (x, 0, -0.1), PINK(), 0.02, 3, 1)
    for i in range(5):   # складки
        cushion((W * 0.9, 0.12, 0.05), (0, -L * 0.3 + i * 0.28, 0.12), PINK(), 0.4)
    export("bed_blanket")
    reset()
    cushion((0.62, 0.42, 0.16), (0, 0, 0.08), mat("pillow", srgb("fff8f2"), 0.9, sheen=0.8), 0.35)
    export("bed_pillow")
    reset()   # изголовье: мягкое, стёжка «капитоне»
    box((W + 0.2, 0.12, 1.15), (0, 0, 0.575), WALNUT(), 0.03)
    cushion((W + 0.05, 0.12, 0.85), (0, -0.08, 0.68), LILAC(), 0.15)
    for ix in range(6):
        for iz in range(3):
            sphere(0.025, (-W / 2 + 0.2 + ix * (W - 0.35) / 5, -0.15, 0.4 + iz * 0.27), BRASS())
    export("bed_headboard")


# ================================================================ спальня

def nightstand():
    reset()
    box((0.45, 0.4, 0.5), (0, 0, 0.3), WHITE(), 0.015)
    for i in range(2):
        box((0.41, 0.02, 0.2), (0, -0.2, 0.17 + i * 0.23), CREAM(), 0.01)
        cyl(0.012, 0.06, (0, -0.22, 0.17 + i * 0.23), BRASS(), rot=(math.pi / 2, 0, 0))
    for x in (-0.18, 0.18):
        for y in (-0.15, 0.15):
            cyl(0.015, 0.06, (x, y, 0.03), BRASS())
    export("nightstand")


def table_lamp():
    reset()
    cyl(0.07, 0.03, (0, 0, 0.015), BRASS())
    cyl(0.01, 0.25, (0, 0, 0.14), BRASS())
    cyl(0.14, 0.18, (0, 0, 0.33), mat("shade", srgb("fff1dc"), 0.6, emit=1.5), r2=0.09)
    export("table_lamp")


def desk():
    reset()
    W, D, H = 1.2, 0.6, 0.75
    box((W, D, 0.035), (0, 0, H - 0.0175), OAK(), 0.008)
    box((0.4, D - 0.04, H - 0.04), (W / 2 - 0.21, 0, (H - 0.04) / 2), WHITE(), 0.01)
    for i in range(3):
        box((0.36, 0.02, 0.2), (W / 2 - 0.21, -D / 2, 0.12 + i * 0.23), CREAM(), 0.008)
    for x in (-W / 2 + 0.03,):
        for y in (-D / 2 + 0.03, D / 2 - 0.03):
            box((0.04, 0.04, H - 0.035), (x, y, (H - 0.035) / 2), WHITE(), 0.008)
    # ноутбук
    box((0.34, 0.24, 0.018), (-0.1, 0.02, H + 0.009), mat("alu", srgb("c9ccd2"), 0.3, metal=0.8), 0.005)
    box((0.34, 0.012, 0.23), (-0.1, 0.14, H + 0.12), mat("alu", srgb("c9ccd2"), 0.3, metal=0.8), 0.005, rot=(-0.25, 0, 0))
    box((0.31, 0.004, 0.2), (-0.1, 0.13, H + 0.12), mat("screen_on", srgb("7fb8ff"), 0.1, emit=1.2), 0.0, rot=(-0.25, 0, 0))
    # кружка, стопка книг, растение
    cyl(0.04, 0.09, (0.25, -0.1, H + 0.045), mat("mug", srgb("ff8fb1"), 0.3, coat=0.5))
    torus(0.03, 0.008, (0.29, -0.1, H + 0.05), mat("mug", srgb("ff8fb1"), 0.3, coat=0.5), rot=(math.pi / 2, 0, 0))
    for i in range(3):
        box((0.22, 0.16, 0.035), (0.45, 0.12, H + 0.02 + i * 0.037), R.choice(BOOKS)(), 0.004, rot=(0, 0, R.uniform(-0.2, 0.2)))
    cyl(0.06, 0.1, (-0.48, 0.18, H + 0.05), TERRA(), r2=0.05)
    leaves(-0.48, 0.18, H + 0.12, 7, 0.08, 0.06)
    export("desk")


def office_chair():
    reset()
    for i in range(5):
        a = i * 2 * math.pi / 5
        box((0.3, 0.04, 0.03), (math.cos(a) * 0.15, math.sin(a) * 0.15, 0.06), BLACK(), 0.01, rot=(0, 0, a))
        sphere(0.03, (math.cos(a) * 0.3, math.sin(a) * 0.3, 0.03), BLACK())
    cyl(0.025, 0.35, (0, 0, 0.25), CHROME())
    cushion((0.48, 0.46, 0.08), (0, 0, 0.46), PINK(), 0.2)
    cushion((0.46, 0.08, 0.5), (0, 0.24, 0.78), PINK(), 0.2, rot=(-0.12, 0, 0))
    export("office_chair")


def wardrobe():
    reset()
    W, D, H = 1.2, 0.6, 2.1
    box((W, D, H - 0.08), (0, 0, H / 2 + 0.04), WHITE(), 0.015)
    box((W + 0.04, D + 0.03, 0.04), (0, 0, H - 0.02), OAK(), 0.01)
    box((W - 0.04, D - 0.02, 0.08), (0, 0, 0.04), OAK(), 0.01)
    box((W / 2 - 0.03, 0.02, H - 0.2), (-W / 4, -D / 2, H / 2 + 0.02), CREAM(), 0.01)
    box((W / 2 - 0.03, 0.02, H - 0.2), (W / 4, -D / 2, H / 2 + 0.02), CREAM(), 0.01)
    box((W / 2 - 0.18, 0.01, H - 0.5), (W / 4, -D / 2 - 0.012, H / 2 + 0.05), mat("mirror", srgb("e8f2ff"), 0.02, metal=1.0), 0.0)
    for x in (-0.04, 0.04):
        box((0.015, 0.03, 0.3), (x, -D / 2 - 0.03, H / 2 + 0.05), BRASS(), 0.005)
    # на шкафу коробки
    box((0.4, 0.35, 0.25), (-0.25, 0, H + 0.125), mat("cardboard", srgb("c9a06b"), 0.85), 0.01)
    box((0.3, 0.3, 0.18), (0.25, 0.05, H + 0.09), mat("hatbox", srgb("f2a7bd"), 0.6), 0.02)
    export("wardrobe")


def wall_shelf():
    reset()
    box((1.0, 0.24, 0.03), (0, 0, 0.015), OAK(), 0.006)
    for x in (-0.4, 0.4):
        box((0.02, 0.15, 0.12), (x, 0.04, -0.05), BRASS(), 0.003)
    books_row(-0.48, 0.0, 0.03, 0.55)
    cyl(0.06, 0.1, (0.25, 0.0, 0.08), TERRA(), r2=0.05)
    leaves(0.25, 0.0, 0.15, 6, 0.08, 0.07)
    sphere(0.06, (0.42, 0.0, 0.09), mat("snowglobe", srgb("dff4ff"), 0.05, coat=1.0))
    export("wall_shelf")


def rug():
    reset()
    cyl(1.1, 0.012, (0, 0, 0.006), mat("rug_out", srgb("f6d0dc"), 0.95, sheen=1.0), verts=64)
    cyl(0.85, 0.014, (0, 0, 0.007), mat("rug_mid", srgb("fff4f7"), 0.95, sheen=1.0), verts=64)
    cyl(0.5, 0.016, (0, 0, 0.008), mat("rug_in", srgb("d9b9ec"), 0.95, sheen=1.0), verts=64)
    export("rug")


def floor_lamp():
    reset()
    cyl(0.16, 0.03, (0, 0, 0.015), BLACK())
    cyl(0.012, 1.45, (0, 0, 0.74), BLACK())
    cyl(0.22, 0.26, (0, 0, 1.55), mat("shade2", srgb("fbe6c9"), 0.6, emit=1.8), r2=0.16)
    export("floor_lamp")


def clothes_pile():
    reset()
    for i, (c, s) in enumerate([("5b8def", 0.45), ("f2a7bd", 0.4), ("2f3b52", 0.38), ("f3f1ec", 0.3)]):
        cushion((s, s * 0.8, 0.08), (R.uniform(-0.1, 0.1), R.uniform(-0.1, 0.1), 0.04 + i * 0.06),
                mat("cloth_" + c, srgb(c), 0.9, sheen=0.6), 0.5, rot=(0, 0, R.uniform(0, 3)))
    export("clothes_pile")


def plush_bear():
    reset()
    F = mat("plush", srgb("c99a6b"), 0.95, sheen=1.0)
    sphere(0.13, (0, 0, 0.13), F, (1, 0.9, 1.05))
    sphere(0.1, (0, -0.02, 0.32), F)
    for x in (-0.07, 0.07):
        sphere(0.035, (x, 0, 0.41), F)
        sphere(0.05, (x * 1.6, -0.06, 0.05), F)
        sphere(0.045, (x * 1.9, -0.02, 0.18), F)
        sphere(0.012, (x * 0.45, -0.1, 0.34), BLACK())
    sphere(0.035, (0, -0.1, 0.3), mat("plush_snout", srgb("ecd2b4"), 0.95, sheen=1.0))
    export("plush_bear")


def radiator():
    reset()
    for i in range(10):
        box((0.07, 0.08, 0.55), (-0.35 + i * 0.078, 0, 0.375), WHITE(), 0.02)
    cyl(0.015, 0.8, (0, 0, 0.62), WHITE(), rot=(0, math.pi / 2, 0))
    cyl(0.015, 0.8, (0, 0, 0.13), WHITE(), rot=(0, math.pi / 2, 0))
    export("radiator")


def window():
    """Пластиковое окно 1.4×1.5 с подоконником; ставится в проём стены. Origin — низ проёма."""
    reset()
    W, H, F = 1.4, 1.5, 0.07
    for x in (-W / 2 + F / 2, 0, W / 2 - F / 2):
        box((F, 0.1, H), (x, 0, H / 2), WHITE(), 0.008)
    for z in (F / 2, H - F / 2):
        box((W, 0.1, F), (0, 0, z), WHITE(), 0.008)
    box((W + 0.2, 0.3, 0.04), (0, -0.16, -0.02), WHITE(), 0.01)   # подоконник
    for x in (-0.03, 0.03):
        box((0.012, 0.03, 0.12), (x, -0.06, H / 2), WHITE(), 0.004)
    # горшки на подоконнике
    for x in (-0.45, 0.45):
        cyl(0.07, 0.12, (x, -0.18, 0.06), TERRA(), r2=0.055)
        leaves(x, -0.18, 0.14, 6, 0.08, 0.07)
    export("window")


def curtain():
    """Штора 0.8×2.6 со складками, верх — на z=2.6."""
    reset()
    m = mat("curtain", srgb("ffd3df"), 0.85, sheen=0.9)
    n = 7
    for i in range(n):
        x = -0.4 + i * 0.8 / (n - 1)
        cyl(0.07, 2.55, (x, 0.03 * (i % 2), 1.3), m, verts=16)
    export("curtain")


def curtain_rod():
    reset()
    cyl(0.015, 2.6, (0, 0, 0), BRASS(), rot=(0, math.pi / 2, 0))
    for x in (-1.3, 1.3):
        sphere(0.03, (x, 0, 0), BRASS())
    export("curtain_rod")


def ceiling_lamp():
    reset()
    cyl(0.08, 0.04, (0, 0, -0.02), WHITE())
    sphere(0.28, (0, 0, -0.08), LAMP(), (1, 1, 0.35))
    export("ceiling_lamp")


def poster(name, c1, c2, c3):
    reset()
    box((0.6, 0.02, 0.85), (0, 0, 0), WHITE(), 0.004)
    box((0.54, 0.01, 0.79), (0, -0.011, 0), mat(name + "_bg", srgb(c1), 0.7), 0.0)
    sphere(0.16, (0, -0.02, 0.12), mat(name + "_a", srgb(c2), 0.6), (1, 0.08, 1))
    box((0.4, 0.008, 0.06), (0, -0.02, -0.18), mat(name + "_b", srgb(c3), 0.6), 0.0)
    box((0.3, 0.008, 0.03), (0, -0.02, -0.26), mat(name + "_b", srgb(c3), 0.6), 0.0)
    export(name)


def wall_clock():
    reset()
    cyl(0.17, 0.04, (0, 0, 0), WHITE(), rot=(math.pi / 2, 0, 0), verts=48)
    cyl(0.15, 0.045, (0, 0, 0), CREAM(), rot=(math.pi / 2, 0, 0), verts=48)
    box((0.01, 0.01, 0.1), (0, -0.03, 0.04), BLACK(), 0.0)
    box((0.08, 0.01, 0.01), (0.03, -0.03, 0), BLACK(), 0.0)
    export("wall_clock")


def laundry_basket():
    reset()
    cyl(0.22, 0.45, (0, 0, 0.225), mat("wicker", srgb("d6b483"), 0.8), r2=0.25, verts=24)
    cushion((0.35, 0.3, 0.1), (0, 0, 0.45), mat("cloth_blue", srgb("5b8def"), 0.9), 0.5)
    export("laundry_basket")


# ================================================================ прихожая

def front_door():
    """Советская дверь, обитая дерматином с гвоздиками. 0.9×2.05, рама вокруг. Origin — низ по центру."""
    reset()
    W, H = 0.9, 2.05
    for x in (-W / 2 - 0.05, W / 2 + 0.05):
        box((0.1, 0.12, H + 0.1), (x, 0, (H + 0.1) / 2), WALNUT(), 0.01)
    box((W + 0.2, 0.12, 0.1), (0, 0, H + 0.05), WALNUT(), 0.01)
    box((W, 0.06, H), (0, 0, H / 2), LEATHER(), 0.02, 3)
    for ix in range(5):
        for iz in range(9):
            sphere(0.012, (-W / 2 + 0.1 + ix * (W - 0.2) / 4, -0.035, 0.15 + iz * (H - 0.3) / 8), BRASS())
    cyl(0.025, 0.1, (W / 2 - 0.12, -0.07, 1.0), BRASS(), rot=(0, math.pi / 2, 0))
    cyl(0.015, 0.02, (0, -0.035, 1.55), BRASS(), rot=(math.pi / 2, 0, 0))   # глазок
    export("front_door")


def shoe_rack():
    reset()
    for z in (0.05, 0.25, 0.45):
        box((0.8, 0.3, 0.02), (0, 0, z), WHITE(), 0.005)
    for x in (-0.39, 0.39):
        box((0.02, 0.3, 0.47), (x, 0, 0.235), WHITE(), 0.005)
    cols = ["f3f1ec", "2f3b52", "e2514c", "f2a7bd", "202024", "c9a06b"]
    for row, z in enumerate((0.06, 0.26)):
        for i in range(3):
            c = mat("shoe_" + cols[(row * 3 + i) % 6], srgb(cols[(row * 3 + i) % 6]), 0.5)
            for s in (-0.045, 0.045):
                cushion((0.08, 0.26, 0.08), (-0.26 + i * 0.26 + s, 0, z + 0.05), c, 0.3)
    # кроссовки сверху
    for s in (-0.06, 0.06):
        cushion((0.1, 0.28, 0.1), (0.15 + s, 0, 0.52), mat("sneaker", srgb("fbfbfb"), 0.5), 0.3)
    export("shoe_rack")


def coat_hooks():
    """Вешалка на стене: планка с крючками и куртками. Origin — центр планки, вешается на высоте 1.75."""
    reset()
    box((1.0, 0.03, 0.1), (0, 0, 0), WALNUT(), 0.01)
    for i, c in enumerate(["5a4a3a", "2f3b52", "f2a7bd"]):
        x = -0.32 + i * 0.32
        cyl(0.01, 0.08, (x, -0.04, 0), BRASS(), rot=(math.pi / 2, 0, 0))
        m = mat("coat_" + c, srgb(c), 0.85, sheen=0.5)
        cushion((0.38, 0.14, 0.9), (x, -0.1, -0.48), m, 0.25)
        cushion((0.26, 0.12, 0.16), (x, -0.08, -0.02), m, 0.4)
    export("coat_hooks")


def wall_mirror():
    reset()
    box((0.62, 0.03, 1.22), (0, 0, 0), BRASS(), 0.02)
    box((0.56, 0.01, 1.16), (0, -0.02, 0), mat("mirror", srgb("e8f2ff"), 0.02, metal=1.0), 0.0)
    export("wall_mirror")


def pouf():
    reset()
    cushion((0.5, 0.5, 0.42), (0, 0, 0.21), mat("velvet_mint", srgb("8fd1b5"), 0.8, sheen=1.0), 0.3)
    export("pouf")


def doormat():
    reset()
    box((0.8, 0.5, 0.015), (0, 0, 0.0075), mat("doormat", srgb("8a6b4a"), 0.95), 0.005)
    export("doormat")


def electric_box():
    reset()
    box((0.35, 0.12, 0.45), (0, 0, 0), mat("grey_paint", srgb("c7c9c4"), 0.6), 0.01)
    box((0.3, 0.01, 0.4), (0, -0.065, 0), mat("grey_paint2", srgb("b4b6b1"), 0.6), 0.005)
    export("electric_box")


# ================================================================ ванная

def bathtub():
    reset()
    W, D, H = 1.7, 0.72, 0.55
    o = box((W, D, H), (0, 0, H / 2), CERAMIC(), 0.06, 4)
    inner = box((W - 0.12, D - 0.12, H), (0, 0, H / 2 + 0.06), CERAMIC(), 0.08, 4)
    m = o.modifiers.new("hole", "BOOLEAN"); m.object = inner; m.operation = 'DIFFERENCE'
    bpy.context.view_layer.objects.active = o
    for mod in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(inner)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
    box((W - 0.16, D - 0.16, 0.02), (0, 0, H * 0.55), mat("water", srgb("9fd8ff"), 0.05, coat=1.0), 0.0)
    cyl(0.02, 0.2, (W / 2 - 0.12, 0.25, H + 0.1), CHROME())
    cyl(0.018, 0.15, (W / 2 - 0.12, 0.18, H + 0.2), CHROME(), rot=(math.pi / 2, 0, 0))
    sphere(0.06, (-W / 2 + 0.2, 0.1, H * 0.6), YELLOW(), (1, 0.8, 0.8))   # уточка
    export("bathtub")


def toilet():
    reset()
    cyl(0.14, 0.38, (0, 0.05, 0.19), CERAMIC(), r2=0.17)
    sphere(0.22, (0, -0.02, 0.38), CERAMIC(), (0.85, 1.1, 0.35))
    box((0.4, 0.18, 0.38), (0, 0.24, 0.6), CERAMIC(), 0.04)
    box((0.36, 0.42, 0.03), (0, 0.0, 0.47), mat("seat", srgb("f6f1ea"), 0.3), 0.02)
    cyl(0.02, 0.01, (0, 0.24, 0.8), CHROME())
    export("toilet")


def sink():
    reset()
    cyl(0.09, 0.8, (0, 0.05, 0.4), CERAMIC(), r2=0.07)
    box((0.58, 0.45, 0.16), (0, 0, 0.82), CERAMIC(), 0.06, 4)
    cyl(0.018, 0.16, (0, 0.17, 0.97), CHROME())
    cyl(0.014, 0.12, (0, 0.11, 1.04), CHROME(), rot=(math.pi / 2, 0, 0))
    export("sink")


def mirror_cabinet():
    reset()
    box((0.6, 0.14, 0.7), (0, 0, 0), WHITE(), 0.01)
    box((0.56, 0.01, 0.66), (0, -0.075, 0), mat("mirror", srgb("e8f2ff"), 0.02, metal=1.0), 0.0)
    box((0.6, 0.1, 0.04), (0, -0.05, -0.37), WHITE(), 0.008)
    for i, c in enumerate(("f2a7bd", "5b8def", "f3f1ec", "f2c94c")):
        cyl(0.025, 0.12 + 0.03 * (i % 2), (-0.2 + i * 0.13, -0.06, -0.29), mat("bottle_" + c, srgb(c), 0.3, coat=0.5))
    export("mirror_cabinet")


def washing_machine():
    reset()
    box((0.6, 0.55, 0.85), (0, 0, 0.425), WHITE(), 0.03)
    cyl(0.2, 0.03, (0, -0.28, 0.45), CHROME(), rot=(math.pi / 2, 0, 0))
    cyl(0.16, 0.035, (0, -0.28, 0.45), GLASS(), rot=(math.pi / 2, 0, 0))
    box((0.56, 0.02, 0.1), (0, -0.28, 0.78), mat("panel", srgb("d9dbe0"), 0.4), 0.005)
    cyl(0.03, 0.03, (0.18, -0.29, 0.78), CHROME(), rot=(math.pi / 2, 0, 0))
    box((0.3, 0.25, 0.12), (0, 0, 0.91), mat("towels", srgb("a9dcc6"), 0.9, sheen=0.6), 0.04, 3, 1)
    export("washing_machine")


def towel_rail():
    reset()
    for x in (-0.25, 0.25):
        cyl(0.015, 0.7, (x, 0, 0.35), CHROME())
    for z in (0.1, 0.3, 0.5, 0.68):
        cyl(0.012, 0.5, (0, 0, z), CHROME(), rot=(0, math.pi / 2, 0))
    box((0.45, 0.06, 0.45), (0, -0.04, 0.38), mat("towel_pink", srgb("f2a7bd"), 0.9, sheen=0.7), 0.02, 3, 1)
    export("towel_rail")


def bath_mat():
    reset()
    box((0.7, 0.45, 0.02), (0, 0, 0.01), mat("bathmat", srgb("8fd1b5"), 0.95, sheen=1.0), 0.008, 3, 1)
    export("bath_mat")


# ================================================================ кухня

def counter_run(L=2.4, sink_at=0.6, name="counter"):
    """Нижние шкафы со столешницей, раковиной. Длина по X, фасад в -Y. Глубина 0.6, высота 0.9."""
    reset()
    D, H = 0.6, 0.9
    box((L, D - 0.05, H - 0.14), (0, 0.025, 0.1 + (H - 0.14) / 2), mat("cab_mint", srgb("a9dcc6"), 0.45), 0.008)
    box((L, D - 0.1, 0.1), (0, 0.05, 0.05), BLACK(), 0.005)
    n = int(L / 0.6)
    for i in range(n):
        x = -L / 2 + 0.3 + i * 0.6
        box((0.58, 0.02, H - 0.18), (x, -D / 2 + 0.02, 0.1 + (H - 0.18) / 2), mat("cab_front", srgb("bfe7d4"), 0.4), 0.008)
        box((0.14, 0.02, 0.015), (x, -D / 2, H - 0.2), CHROME(), 0.004)
    box((L + 0.02, D + 0.02, 0.04), (0, 0, H - 0.02), mat("countertop", srgb("e9e2d6"), 0.35, coat=0.3), 0.006)
    sx = -L / 2 + sink_at
    box((0.5, 0.4, 0.02), (sx, 0, H + 0.002), CHROME(), 0.02)
    cyl(0.018, 0.3, (sx, 0.22, H + 0.15), CHROME())
    cyl(0.014, 0.18, (sx, 0.14, H + 0.29), CHROME(), rot=(math.pi / 2, 0, 0))
    # мелочи на столешнице
    box((0.4, 0.28, 0.02), (sx + 0.7, 0.05, H + 0.01), OAK(), 0.006)   # доска
    sphere(0.035, (sx + 0.75, 0.05, H + 0.05), RED())
    cyl(0.08, 0.2, (L / 2 - 0.25, 0.1, H + 0.1), mat("kettle", srgb("f26a7c"), 0.25, coat=0.6), r2=0.06)
    torus(0.06, 0.012, (L / 2 - 0.25, 0.18, H + 0.17), BLACK(), rot=(math.pi / 2, 0, 0))
    export(name)


def stove():
    reset()
    box((0.5, 0.6, 0.85), (0, 0, 0.425), WHITE(), 0.02)
    box((0.42, 0.02, 0.42), (0, -0.3, 0.4), mat("oven_glass", srgb("2a2a30"), 0.1, coat=1.0), 0.01)
    box((0.4, 0.04, 0.02), (0, -0.33, 0.66), CHROME(), 0.005)
    box((0.5, 0.6, 0.02), (0, 0, 0.86), mat("stove_top", srgb("e6e6e8"), 0.3), 0.01)
    for x in (-0.12, 0.12):
        for y in (-0.12, 0.12):
            cyl(0.07, 0.025, (x, y, 0.88), BLACK())
            cyl(0.03, 0.03, (x, y, 0.89), mat("burner", srgb("3a3a40"), 0.4))
    for i in range(4):
        cyl(0.02, 0.03, (-0.18 + i * 0.12, -0.31, 0.78), BLACK(), rot=(math.pi / 2, 0, 0))
    cyl(0.12, 0.14, (0.12, 0.12, 0.96), mat("pot", srgb("e2514c"), 0.3, coat=0.5))
    export("stove")


def upper_cabinets(L=2.4):
    reset()
    D, H = 0.32, 0.7
    box((L, D, H), (0, 0, H / 2), mat("cab_mint", srgb("a9dcc6"), 0.45), 0.008)
    for i in range(int(L / 0.6)):
        x = -L / 2 + 0.3 + i * 0.6
        box((0.58, 0.02, H - 0.04), (x, -D / 2, H / 2), mat("cab_front", srgb("bfe7d4"), 0.4), 0.008)
        box((0.015, 0.02, 0.14), (x + 0.22, -D / 2 - 0.015, 0.12), CHROME(), 0.004)
    export("upper_cabinets")


def fridge():
    reset()
    box((0.6, 0.65, 1.85), (0, 0, 0.925), WHITE(), 0.04)
    box((0.58, 0.02, 0.012), (0, -0.33, 1.25), mat("gap", srgb("b9bcc2"), 0.4), 0.0)
    for z in (0.9, 1.45):
        box((0.02, 0.04, 0.35), (0.24, -0.35, z), CHROME(), 0.008)
    for i in range(7):   # магнитики
        c = R.choice(BOOKS)()
        box((0.06, 0.012, 0.05), (R.uniform(-0.22, 0.15), -0.333, R.uniform(1.35, 1.75)), c, 0.004)
    box((0.12, 0.012, 0.16), (-0.1, -0.333, 1.0), mat("photo", srgb("ffd3df"), 0.5), 0.002)
    export("fridge")


def kitchen_table():
    reset()
    box((1.1, 0.75, 0.04), (0, 0, 0.73), OAK(), 0.01)
    for x in (-0.48, 0.48):
        for y in (-0.31, 0.31):
            cyl(0.025, 0.71, (x, y, 0.355), OAK(), r2=0.018)
    box((0.9, 0.55, 0.004), (0, 0, 0.752), mat("tablecloth", srgb("ffe1e8"), 0.9, sheen=0.5), 0.0)
    cyl(0.14, 0.06, (0, 0, 0.78), CERAMIC())
    for i, c in enumerate((RED, YELLOW, GREEN2)):
        sphere(0.045, (-0.05 + i * 0.05, (i % 2) * 0.04, 0.82), c())
    for x in (-0.3, 0.3):
        cyl(0.1, 0.012, (x, -0.2, 0.76), CERAMIC())
    export("kitchen_table")


def chair():
    reset()
    box((0.42, 0.42, 0.04), (0, 0, 0.45), OAK(), 0.01)
    for x in (-0.18, 0.18):
        for y in (-0.18, 0.18):
            cyl(0.018, 0.45, (x, y, 0.225), OAK())
    for x in (-0.18, 0.18):
        cyl(0.016, 0.45, (x, 0.19, 0.7), OAK())
    box((0.4, 0.03, 0.12), (0, 0.19, 0.86), OAK(), 0.01)
    cushion((0.38, 0.38, 0.05), (0, 0, 0.49), PINK(), 0.3)
    export("chair")


def microwave():
    reset()
    box((0.48, 0.36, 0.28), (0, 0, 0.14), WHITE(), 0.015)
    box((0.3, 0.01, 0.2), (-0.06, -0.18, 0.14), mat("oven_glass", srgb("2a2a30"), 0.1, coat=1.0), 0.0)
    box((0.08, 0.01, 0.2), (0.17, -0.18, 0.14), mat("panel", srgb("d9dbe0"), 0.4), 0.0)
    export("microwave")


def pendant_lamp():
    reset()
    cyl(0.005, 0.8, (0, 0, -0.4), BLACK())
    cyl(0.2, 0.18, (0, 0, -0.88), mat("pendant", srgb("f2c94c"), 0.4), r2=0.04)
    sphere(0.06, (0, 0, -0.95), LAMP())
    export("pendant_lamp")


# ================================================================ подъезд

def mailboxes():
    reset()
    box((1.0, 0.25, 0.7), (0, 0, 0), mat("mailbox", srgb("4a6f8a"), 0.5, metal=0.4), 0.01)
    for ix in range(4):
        for iz in range(3):
            box((0.2, 0.01, 0.16), (-0.36 + ix * 0.24, -0.13, -0.22 + iz * 0.22), mat("mailbox_door", srgb("5a83a3"), 0.4, metal=0.4), 0.004)
    export("mailboxes")


if __name__ == "__main__":
    for fn in (bed_parts, nightstand, table_lamp, desk, office_chair, wardrobe, wall_shelf, rug, floor_lamp,
               clothes_pile, plush_bear, radiator, window, curtain, curtain_rod, ceiling_lamp, wall_clock,
               laundry_basket, front_door, shoe_rack, coat_hooks, wall_mirror, pouf, doormat, electric_box,
               bathtub, toilet, sink, mirror_cabinet, washing_machine, towel_rail, bath_mat,
               lambda: counter_run(2.4, 0.6, "counter"), stove, lambda: upper_cabinets(2.4), fridge,
               kitchen_table, chair, microwave, pendant_lamp, mailboxes):
        fn()
    poster("poster_1", "ffd3df", "f26a7c", "5b8def")
    poster("poster_2", "cfe6ff", "f2c94c", "e2514c")
    poster("poster_3", "e9dcff", "6cbf5e", "2f3b52")
    print("ALL DONE")
