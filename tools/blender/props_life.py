"""«Живые» пропсы двора (Blender): цветущая яблоня, яблоня с яблоками, сирень, клумба-покрышка,
бельевая верёвка, цветные балконы с цветами, кондиционер, тарелка, коты.
python3 props_life.py → assets/models/life/<name>.glb. Фасад смотрит в -Y Blender (= +Z Godot)."""
import bpy, math, sys, os, random
sys.path.insert(0, os.path.dirname(__file__))
import apartment_props as K
from apartment_props import mat, srgb, box, cyl, torus, reset

K.OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "life")
os.makedirs(K.OUT, exist_ok=True)
K.JOIN = True
R = random.Random(21)

BARK = lambda: mat("bark", srgb("6b4b33"), 0.9)
LEAF = [lambda: mat("leaf_a", srgb("5ea04a"), 0.7, sheen=0.3), lambda: mat("leaf_b", srgb("78b955"), 0.7, sheen=0.3),
        lambda: mat("leaf_c", srgb("4a8a3e"), 0.7, sheen=0.3)]
BLOSSOM = [lambda: mat("blossom_pink", srgb("ffb3cf"), 0.6, sheen=0.6), lambda: mat("blossom_light", srgb("ffe3ee"), 0.6, sheen=0.6)]
LILAC = [lambda: mat("lilac_a", srgb("b58cf0"), 0.6, sheen=0.5)]
LEAF1 = [lambda: mat("leaf_a", srgb("5ea04a"), 0.7, sheen=0.3)]
LEAF2 = [lambda: mat("leaf_a", srgb("5ea04a"), 0.7, sheen=0.3), lambda: mat("leaf_b", srgb("78b955"), 0.7, sheen=0.3)]
APPLE = lambda: mat("apple_red", srgb("e0302e"), 0.35, coat=0.6)
TIRE = lambda: mat("tire", srgb("2a2a2e"), 0.85)
SOIL = lambda: mat("soil", srgb("5a3d28"), 0.95)
METAL = lambda: mat("metal_pole", srgb("8b9096"), 0.4, metal=0.7)
ROPE = lambda: mat("rope", srgb("eeeeee"), 0.8)
WHITE = lambda: mat("white_plastic", srgb("f1f1ee"), 0.4)
GREY = lambda: mat("grey_plastic", srgb("b8bcc0"), 0.5)
CONCRETE = lambda: mat("concrete_slab", srgb("c9c4b8"), 0.85)


def sphere(r, loc, m, scale=(1, 1, 1)):
    """Низкополигональный шар: мелочь размножается сотнями — каждый треугольник на счету."""
    seg = 8 if r < 0.15 else (12 if r < 0.5 else 16)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=seg, ring_count=max(4, seg // 2))
    o = bpy.context.object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return K.finish(o, m)


def export(name):
    K.export(name)
    print("exported", name)


def crown(z, spread, n, mats, size=(0.8, 1.4), squash=0.85):
    for i in range(n):
        a = R.uniform(0, math.tau)
        r = R.uniform(0.2, spread)
        zz = z + R.uniform(-0.8, 1.2)
        sphere(R.uniform(*size), (math.cos(a) * r, math.sin(a) * r, zz), R.choice(mats)(), (1, 1, squash))


def trunk(h, r=0.2):
    b = BARK()
    cyl(r, h, (0, 0, h / 2), b, verts=12, r2=r * 0.65)
    for i in range(4):
        a = i * 1.7 + R.uniform(0, 0.6)
        cyl(0.07, 1.6, (math.cos(a) * 0.45, math.sin(a) * 0.45, h * 0.85), b, verts=8,
            rot=(math.cos(a) * 0.9, math.sin(a) * 0.9, 0))


def blossom_tree():
    """Яблоня в цвету (как весной в Алматы) — розово-белая крона."""
    reset()
    trunk(3.0, 0.22)
    crown(4.2, 1.8, 18, BLOSSOM, (0.7, 1.25))
    crown(4.0, 1.4, 5, LEAF1, (0.6, 0.9))
    export("blossom_tree")


def apple_tree():
    reset()
    trunk(2.8, 0.2)
    crown(4.0, 1.8, 16, LEAF2, (0.75, 1.3))
    m = APPLE()
    for i in range(22):
        a = R.uniform(0, math.tau)
        r = R.uniform(1.2, 2.3)
        sphere(0.12, (math.cos(a) * r, math.sin(a) * r, R.uniform(3.2, 5.0)), m)
    export("apple_tree")


def lilac_bush():
    reset()
    crown(0.9, 0.9, 9, LEAF1, (0.45, 0.7), 0.9)
    for i in range(16):
        a = R.uniform(0, math.tau)
        r = R.uniform(0.4, 1.1)
        # гроздь сирени — вытянутый конус-шар
        sphere(R.uniform(0.18, 0.26), (math.cos(a) * r, math.sin(a) * r, R.uniform(1.0, 1.8)), R.choice(LILAC)(), (1, 1, 1.6))
    export("lilac_bush")


def tire_planter(color, name):
    """Покрышка, вкопанная наполовину и покрашенная — классика двора. Сверху земля (цветы ставит Godot)."""
    reset()
    paint = mat("tire_paint_" + color, srgb(color), 0.5)
    torus(0.42, 0.16, (0, 0, 0.12), paint)
    cyl(0.4, 0.2, (0, 0, 0.12), SOIL(), verts=24)
    # зубчики (покрышку часто режут «ромашкой»)
    for i in range(10):
        a = i / 10 * math.tau
        box((0.16, 0.06, 0.18), (math.cos(a) * 0.55, math.sin(a) * 0.55, 0.2), paint, 0.02, rot=(0, 0, a))
    export(name)


def laundry_line():
    """Две Т-стойки через 4 м, верёвки и бельё. Объекты «cloth_*» Godot покачивает ветром."""
    reset()
    m = METAL()
    for x in (-2.0, 2.0):
        cyl(0.05, 2.0, (x, 0, 1.0), m, verts=10)
        cyl(0.04, 1.2, (x, 0, 2.0), m, verts=8, rot=(math.pi / 2, 0, 0))
    rope = ROPE()
    for y in (-0.45, 0.0, 0.45):
        cyl(0.008, 4.0, (0, y, 1.98), rope, verts=6, rot=(0, math.pi / 2, 0))
    cols = ["ff6f91", "4ea8de", "ffd166", "f5f5f0", "06d6a0", "c77dff", "ff9f1c", "a0c4ff"]
    i = 0
    for y in (-0.45, 0.0, 0.45):
        x = -1.6
        while x < 1.6:
            w = R.uniform(0.35, 0.8)
            h = R.uniform(0.4, 0.9)
            box((w, 0.02, h), (x + w / 2, y, 1.98 - h / 2), mat("cloth_" + cols[i % len(cols)], srgb(cols[i % len(cols)]), 0.9, sheen=0.5), 0.005)
            bpy.context.object.name = "cloth_%d" % i
            i += 1
            x += w + R.uniform(0.1, 0.3)
    export("laundry_line")


def balcony(color, name, flowers=True, laundry=False):
    """Балкон с крашеным ограждением; origin у стены, выступ в -Y на 0.9 м (как yard/balcony)."""
    reset()
    paint = mat("balcony_" + color, srgb(color), 0.6)
    box((2.6, 0.9, 0.12), (0, -0.45, 0), CONCRETE(), 0.01)
    box((2.6, 0.05, 1.0), (0, -0.9, 0.55), paint, 0.01)
    for x in (-1.3, 1.3):
        box((0.05, 0.9, 1.0), (x, -0.45, 0.55), paint, 0.01)
    box((2.7, 0.12, 0.06), (0, -0.92, 1.07), WHITE(), 0.01)   # поручень
    if flowers:
        box((1.4, 0.22, 0.2), (0.2, -1.04, 0.92), mat("flowerbox", srgb("8a5a3c"), 0.7), 0.01)
        fc = {"ffb3c6": "ff3b5c", "9fe2bf": "ff7eb6", "ffe08a": "ff3b5c", "a9d6ff": "ffd23f"}.get(color, "ff7eb6")
        fm = mat("fl_" + fc, srgb(fc), 0.6)
        for k in range(9):
            sphere(0.08, (-0.4 + k * 0.15, -1.04 + R.uniform(-0.05, 0.05), 1.07 + R.uniform(0, 0.08)), fm)
        for k in range(6):
            sphere(0.09, (-0.35 + k * 0.22, -1.0, 1.02), LEAF[0](), (1, 1, 0.7))
    if laundry:
        cyl(0.005, 2.4, (0, -0.6, 1.5), ROPE(), rot=(0, math.pi / 2, 0))
        lm = mat("laundry_mix", srgb("ff6f91"), 0.9)
        for i in range(4):
            box((0.32, 0.02, 0.42), (-0.8 + i * 0.5, -0.6, 1.28), lm, 0.01)
    export(name)


def ac_unit():
    reset()
    box((0.8, 0.3, 0.55), (0, -0.15, 0), WHITE(), 0.03)
    cyl(0.2, 0.02, (0.12, -0.31, 0), GREY(), verts=24, rot=(math.pi / 2, 0, 0))
    for i in range(5):
        box((0.42, 0.01, 0.015), (0.12, -0.32, -0.16 + i * 0.08), GREY(), 0.0)
    export("ac_unit")


def sat_dish():
    reset()
    m = mat("dish_white", srgb("e9e9e6"), 0.35)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.35, location=(0, -0.35, 0), segments=24, ring_count=12)
    o = bpy.context.object
    o.scale = (1, 0.35, 1)
    bpy.ops.object.transform_apply(scale=True)
    K.finish(o, m)
    cyl(0.02, 0.4, (0, -0.2, -0.25), GREY(), verts=8, rot=(math.pi / 2, 0, 0))
    cyl(0.015, 0.45, (0, -0.55, 0), GREY(), verts=8, rot=(math.pi / 2, 0, 0))
    export("sat_dish")


def cat(fur, name, sleeping=False):
    reset()
    m = mat("fur_" + fur, srgb(fur), 0.9, sheen=0.8)
    white = mat("fur_white", srgb("f7f3ea"), 0.9, sheen=0.8)
    eye = mat("cat_eye", srgb("9be15d"), 0.2, coat=1.0)
    pink = mat("cat_nose", srgb("ff8fa3"), 0.5)
    if sleeping:
        sphere(0.2, (0, 0, 0.12), m, (1.3, 1.0, 0.6))
        sphere(0.11, (-0.2, -0.08, 0.14), m, (1, 1, 0.85))
        for s in (-1, 1):
            bpy.ops.mesh.primitive_cone_add(radius1=0.04, depth=0.08, location=(-0.24 + s * 0.04, -0.1, 0.24))
            K.finish(bpy.context.object, m)
        torus(0.2, 0.035, (0.05, 0, 0.06), m)
    else:
        sphere(0.16, (0, 0, 0.17), m, (1, 1.2, 1.15))
        sphere(0.1, (0, -0.1, 0.12), white, (1, 0.8, 1.0))   # грудка
        sphere(0.12, (0, -0.06, 0.42), m)
        for s in (-1, 1):
            bpy.ops.mesh.primitive_cone_add(radius1=0.05, depth=0.1, location=(s * 0.07, -0.05, 0.55), rotation=(0, s * 0.3, 0))
            K.finish(bpy.context.object, m)
            sphere(0.022, (s * 0.045, -0.165, 0.45), eye)
            sphere(0.035, (s * 0.05, -0.14, 0.05), white, (1, 1.4, 0.7))   # лапки
        sphere(0.015, (0, -0.18, 0.41), pink)
        # хвост дугой
        pts = 10
        for i in range(pts):
            t = i / (pts - 1)
            sphere(0.03, (0.12 + math.sin(t * 2.5) * 0.12, 0.12 - t * 0.05, 0.03 + t * 0.25), m)
    export(name)


def pot_geranium():
    """Герань в горшке — на каждом подоконнике подъезда."""
    reset()
    pot = mat("terracotta", srgb("c0663f"), 0.7)
    cyl(0.09, 0.16, (0, 0, 0.08), pot, verts=16, r2=0.12)
    cyl(0.11, 0.02, (0, 0, 0.165), SOIL_DARK(), verts=16)
    for i in range(9):
        a = R.uniform(0, math.tau)
        r = R.uniform(0.02, 0.12)
        sphere(R.uniform(0.05, 0.08), (math.cos(a) * r, math.sin(a) * r, R.uniform(0.2, 0.32)), LEAF[R.randrange(3)](), (1, 1, 0.6))
    red = mat("geranium_red", srgb("ff2e4d"), 0.6, sheen=0.4)
    for i in range(6):
        a = R.uniform(0, math.tau)
        r = R.uniform(0.0, 0.1)
        sphere(0.045, (math.cos(a) * r, math.sin(a) * r, R.uniform(0.33, 0.42)), red)
    export("pot_geranium")


def pot_aloe():
    reset()
    pot = mat("pot_blue", srgb("4a7fd1"), 0.4, coat=0.5)
    cyl(0.1, 0.15, (0, 0, 0.075), pot, verts=16, r2=0.12)
    leaf = mat("aloe", srgb("6fae6a"), 0.5)
    for i in range(9):
        a = i / 9 * math.tau
        bpy.ops.mesh.primitive_cone_add(radius1=0.03, depth=0.3, location=(math.cos(a) * 0.05, math.sin(a) * 0.05, 0.3),
                                        rotation=(math.sin(a) * 0.5, -math.cos(a) * 0.5, 0), vertices=6)
        K.finish(bpy.context.object, leaf)
    export("pot_aloe")


SOIL_DARK = lambda: mat("soil", srgb("5a3d28"), 0.95)


if __name__ == "__main__":
    pot_geranium()
    pot_aloe()
    blossom_tree()
    apple_tree()
    lilac_bush()
    for c, n in [("ffcc29", "tire_yellow"), ("ff5d73", "tire_pink"), ("4ea8de", "tire_blue"), ("f4f4f0", "tire_white")]:
        tire_planter(c, n)
    laundry_line()
    balcony("ffb3c6", "balcony_pink", True, False)
    balcony("9fe2bf", "balcony_mint", True, True)
    balcony("ffe08a", "balcony_sun", True, False)
    balcony("a9d6ff", "balcony_sky", False, True)
    balcony("f2f0ea", "balcony_white", True, False)
    ac_unit()
    sat_dish()
    cat("f28c28", "cat_orange")
    cat("2d2a2e", "cat_black")
    cat("c9c2b6", "cat_sleep", True)
