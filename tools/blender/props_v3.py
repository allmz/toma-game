"""Новые пропсы (Blender): зал (диван, кресло, «стенка», ковёр на стену, телевизор…),
подъезд (перила, двери соседей, вёдра краски) и стройка/гаражи/улица (леса, бетонные кольца,
бетономешалка, забор, ларёк, остановка, плиты, поддоны).
python3 props_v3.py → assets/models/v3/<name>.glb. Фасад смотрит в -Y Blender (= +Z Godot)."""
import bpy, math, sys, os, random
sys.path.insert(0, os.path.dirname(__file__))
import apartment_props as K
from apartment_props import mat, srgb, box, cyl, sphere, torus, cushion, reset

K.OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "v3")
os.makedirs(K.OUT, exist_ok=True)
export = K.export
R = random.Random(7)

WALNUT = lambda: mat("walnut", srgb("6a4428"), 0.4, coat=0.3)
OAK = lambda: mat("oak", srgb("c8955e"), 0.45, coat=0.25)
VELVET = lambda: mat("velvet_brown", srgb("8a4b3a"), 0.85, sheen=0.9)
FABRIC = lambda: mat("sofa_fabric", srgb("b8875a"), 0.9, sheen=0.7)
GLASS = lambda: mat("glass", srgb("cfe9ff"), 0.03, coat=1.0)
CRYSTAL = lambda: mat("crystal", srgb("f4fbff"), 0.02, coat=1.0)
BLACK = lambda: mat("black", srgb("202024"), 0.45)
CHROME = lambda: mat("chrome", srgb("dfe2e7"), 0.12, metal=1.0)
SCREEN = lambda: mat("crt_screen", srgb("3a5a7a"), 0.05, coat=1.0, emit=0.6)
CONCRETE = lambda: mat("concrete_v3", srgb("7d7a73"), 0.95)
RUST = lambda: mat("rust_metal", srgb("8a5a3c"), 0.7, metal=0.4)
YELLOWP = lambda: mat("yellow_paint", srgb("f2b81c"), 0.5)
BLUEP = lambda: mat("blue_paint", srgb("2f6fd6"), 0.5)
GREENP = lambda: mat("green_paint", srgb("3f8f4a"), 0.55)
WHITEP = lambda: mat("white_paint", srgb("f2f0ea"), 0.4)
REDP = lambda: mat("red_paint", srgb("d8443b"), 0.5)
WOOD = lambda: mat("plank_wood", srgb("b88a55"), 0.8)
BRICK = lambda: mat("brick_v3", srgb("a8553c"), 0.9)
LEAF = lambda: mat("leaf", srgb("4c9a52"), 0.55, sheen=0.4)


# ================================================================ зал

def sofa():
    reset()
    f = FABRIC(); w = WALNUT()
    box((2.1, 0.85, 0.4), (0, 0, 0.32), f, 0.06)                  # сиденье-основание
    for i in range(3):
        cushion((0.66, 0.78, 0.16), (-0.68 + i * 0.68, -0.02, 0.58), f, 0.4)
        cushion((0.64, 0.2, 0.5), (-0.68 + i * 0.68, 0.36, 0.82), f, 0.45)
    box((2.16, 0.22, 0.62), (0, 0.42, 0.62), f, 0.06)             # спинка
    for x in (-1.1, 1.1):
        box((0.12, 0.9, 0.55), (x, 0, 0.45), w, 0.03)              # деревянные подлокотники
    for x in (-0.95, 0.95):
        for y in (-0.33, 0.33):
            cyl(0.03, 0.12, (x, y, 0.06), w, 12)
    export("sofa")


def armchair():
    reset()
    f = FABRIC(); w = WALNUT()
    box((0.85, 0.85, 0.36), (0, 0, 0.3), f, 0.06)
    cushion((0.66, 0.7, 0.16), (0, -0.02, 0.54), f, 0.4)
    box((0.85, 0.2, 0.62), (0, 0.38, 0.66), f, 0.06)
    for x in (-0.46, 0.46):
        box((0.1, 0.85, 0.5), (x, 0, 0.45), w, 0.03)
    export("armchair")


def coffee_table():
    reset()
    w = WALNUT()
    box((1.1, 0.6, 0.05), (0, 0, 0.45), w, 0.02)
    box((1.0, 0.5, 0.03), (0, 0, 0.12), w, 0.01)
    for x in (-0.48, 0.48):
        for y in (-0.24, 0.24):
            cyl(0.025, 0.45, (x, y, 0.22), w, 10)
    # газета и ваза с конфетами
    box((0.38, 0.28, 0.01), (-0.2, 0.05, 0.48), mat("newspaper", srgb("e8e2d2"), 0.8), 0.0, rot=(0, 0, 0.3))
    cyl(0.12, 0.06, (0.25, -0.05, 0.5), CRYSTAL(), 24)
    for i in range(5):
        sphere(0.025, (0.25 + math.cos(i * 1.3) * 0.06, -0.05 + math.sin(i * 1.3) * 0.06, 0.54), R.choice([REDP, YELLOWP, BLUEP])())
    export("coffee_table")


def sideboard():
    """«Стенка» 2.6 м: шкафы, стеклянные дверцы с хрусталём, телевизорная ниша."""
    reset()
    w = WALNUT(); g = GLASS(); c = CRYSTAL()
    box((2.6, 0.5, 2.2), (0, 0, 1.1), w, 0.02)
    # стеклянная витрина слева
    box((0.8, 0.02, 1.0), (-0.85, -0.26, 1.45), g, 0.0)
    for i in range(3):
        for j in range(2):
            cyl(0.05, 0.14, (-1.08 + i * 0.22, -0.12, 1.08 + j * 0.45), c, 16)
            sphere(0.05, (-1.08 + i * 0.22, -0.12, 1.2 + j * 0.45), c)
    # ниша (открытая) по центру — под книги
    box((0.85, 0.42, 0.62), (0.05, -0.06, 1.45), mat("niche", srgb("3e2a1a"), 0.6), 0.0)
    for i in range(14):
        box((0.04, 0.2, 0.26 + R.random() * 0.06), (-0.3 + i * 0.05, -0.1, 1.28), R.choice([REDP, BLUEP, YELLOWP, GREENP, WHITEP])(), 0.003)
    # ручки
    for x in (-0.85, 0.05, 0.9):
        for z in (0.45, 1.95):
            cyl(0.015, 0.06, (x, -0.27, z), mat("brass", srgb("d8b25a"), 0.25, metal=1.0), 10, rot=(math.radians(90), 0, 0))
    export("sideboard")


def wall_carpet():
    """Ковёр на стену: красный, с орнаментом. Лежит в плоскости XZ, лицом в -Y."""
    reset()
    base = mat("carpet_red", srgb("a8232f"), 0.95, sheen=0.6)
    gold = mat("carpet_gold", srgb("e0b04a"), 0.9, sheen=0.5)
    navy = mat("carpet_navy", srgb("1f2b55"), 0.9, sheen=0.5)
    cream = mat("carpet_cream", srgb("efe0c0"), 0.9, sheen=0.5)
    box((2.2, 0.03, 1.5), (0, 0, 0), base, 0.005)
    box((2.0, 0.035, 1.3), (0, 0, 0), navy, 0.0)
    box((1.8, 0.04, 1.1), (0, 0, 0), base, 0.0)
    # центральный медальон и ромбы
    for s, m in [(0.5, gold), (0.36, cream), (0.22, base), (0.1, gold)]:
        box((s, 0.045 + s * 0.001, s), (0, 0, 0), m, 0.0, rot=(0, math.radians(45), 0))
    for x in (-0.6, 0.6):
        for s, m in [(0.28, gold), (0.16, navy)]:
            box((s, 0.045, s), (x, 0, 0), m, 0.0, rot=(0, math.radians(45), 0))
    for i in range(12):
        box((0.06, 0.045, 0.06), (-0.88 + i * 0.16, 0, 0.6), gold, 0.0, rot=(0, math.radians(45), 0))
        box((0.06, 0.045, 0.06), (-0.88 + i * 0.16, 0, -0.6), gold, 0.0, rot=(0, math.radians(45), 0))
    for i in range(30):
        cyl(0.006, 0.08, (-1.08 + i * 0.075, 0, -0.79), cream, 6)
    export("wall_carpet")


def crt_tv():
    reset()
    body = mat("tv_body", srgb("3a3a40"), 0.5)
    box((0.62, 0.55, 0.5), (0, 0.05, 0.25), body, 0.05)
    box((0.5, 0.02, 0.38), (-0.03, -0.23, 0.27), SCREEN(), 0.02)
    for z in (0.15, 0.25, 0.35):
        cyl(0.02, 0.02, (0.25, -0.23, z), CHROME(), 12, rot=(math.radians(90), 0, 0))
    cyl(0.005, 0.4, (0.15, 0.1, 0.65), CHROME(), 6, rot=(0.4, 0.3, 0))      # антенна-«рожки»
    cyl(0.005, 0.4, (-0.15, 0.1, 0.65), CHROME(), 6, rot=(0.4, -0.3, 0))
    export("crt_tv")


def tv_stand():
    reset()
    w = WALNUT()
    box((0.9, 0.5, 0.55), (0, 0, 0.275), w, 0.02)
    box((0.86, 0.02, 0.22), (0, -0.25, 0.38), GLASS(), 0.0)
    export("tv_stand")


def chandelier():
    reset()
    b = mat("brass", srgb("d8b25a"), 0.25, metal=1.0)
    c = CRYSTAL()
    glow = mat("lamp_glow", srgb("fff0c8"), 0.3, emit=4.0)
    cyl(0.01, 0.5, (0, 0, -0.25), b, 8)
    torus(0.3, 0.015, (0, 0, -0.55), b)
    for i in range(6):
        a = i * math.pi / 3
        x, y = math.cos(a) * 0.3, math.sin(a) * 0.3
        sphere(0.06, (x, y, -0.5), glow)
        for k in range(3):
            sphere(0.022, (x * (0.6 + k * 0.15), y * (0.6 + k * 0.15), -0.62 - k * 0.05), c)
    export("chandelier")


def ficus():
    reset()
    pot = mat("terracotta", srgb("c96f45"), 0.7)
    cyl(0.18, 0.32, (0, 0, 0.16), pot, 20, r2=0.14)
    cyl(0.02, 0.9, (0, 0, 0.75), WALNUT(), 8)
    for i in range(22):
        a = i * 2.4
        r = 0.12 + R.random() * 0.25
        sphere(0.11, (math.cos(a) * r, math.sin(a) * r, 0.7 + R.random() * 0.7), LEAF(), (1.0, 0.5, 0.25))
    export("ficus")


def balcony_door():
    reset()
    wh = WHITEP()
    box((0.8, 0.08, 2.2), (0, 0, 1.1), wh, 0.01)
    box((0.62, 0.09, 1.2), (0, 0, 1.45), GLASS(), 0.0)
    box((0.62, 0.09, 0.5), (0, 0, 0.45), wh, 0.0)
    cyl(0.015, 0.12, (0.3, -0.07, 1.05), CHROME(), 10, rot=(math.radians(90), 0, 0))
    export("balcony_door")


# ================================================================ подъезд

def railing():
    """Перила марша длиной 3 м (вдоль X), высота 0.95. Наклон задаётся поворотом в Godot."""
    reset()
    metal = mat("rail_metal", srgb("4f5a4a"), 0.5, metal=0.6)
    wood = OAK()
    box((3.05, 0.07, 0.05), (0, 0, 0.95), wood, 0.02)
    for i in range(11):
        box((0.02, 0.02, 0.9), (-1.5 + i * 0.3, 0, 0.47), metal, 0.0)
    box((3.0, 0.02, 0.03), (0, 0, 0.1), metal, 0.0)
    export("railing")


def neighbor_door():
    reset()
    lea = mat("leatherette_dark", srgb("3b2a2a"), 0.6, coat=0.2)
    br = mat("brass", srgb("d8b25a"), 0.25, metal=1.0)
    box((0.95, 0.08, 2.1), (0, 0, 1.05), lea, 0.02)
    for x in (-0.3, 0, 0.3):
        for z in (0.5, 1.0, 1.5):
            sphere(0.018, (x, -0.045, z), br)
    cyl(0.02, 0.1, (0.36, -0.08, 1.0), br, 10, rot=(math.radians(90), 0, 0))
    cyl(0.02, 0.02, (0, -0.05, 1.6), mat("peephole", srgb("111111"), 0.2), 10, rot=(math.radians(90), 0, 0))
    export("neighbor_door")


def paint_buckets():
    reset()
    for i, (x, y, c) in enumerate([(0, 0, WHITEP), (0.32, 0.05, BLUEP), (0.15, 0.3, YELLOWP)]):
        cyl(0.14, 0.3, (x, y, 0.15), mat("bucket_" + str(i), srgb("d9d9d9"), 0.4, metal=0.5), 20)
        cyl(0.13, 0.01, (x, y, 0.3), c(), 20)
        torus(0.1, 0.006, (x, y, 0.38), CHROME(), (math.radians(90), 0, 0))
    box((0.6, 0.04, 0.02), (0.2, -0.25, 0.01), WOOD(), 0.0)
    box((0.12, 0.03, 0.4), (0.55, 0.1, 0.2), WOOD(), 0.0, rot=(0, 0.3, 0))
    export("paint_buckets")


# ================================================================ стройка и улица

def scaffold():
    """Строительные леса: секция 3×1.2×2 м с настилом наверху."""
    reset()
    pipe = mat("scaffold_pipe", srgb("c9cdd2"), 0.35, metal=0.8)
    plank = WOOD()
    for x in (-1.5, 1.5):
        for y in (-0.6, 0.6):
            cyl(0.03, 2.0, (x, y, 1.0), pipe, 10)
    for z in (0.05, 1.0, 1.95):
        for y in (-0.6, 0.6):
            cyl(0.025, 3.0, (0, y, z), pipe, 10, rot=(0, math.radians(90), 0))
    cyl(0.02, 3.3, (0, 0.6, 1.0), pipe, 8, rot=(0, math.radians(57), 0))
    for i in range(4):
        box((3.0, 0.28, 0.04), (0, -0.45 + i * 0.3, 2.0), plank, 0.005)
    export("scaffold")


def concrete_ring():
    reset()
    c = CONCRETE()
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.75, depth=1.0, location=(0, 0, 0.75), rotation=(math.radians(90), 0, 0))
    o = bpy.context.object
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.62, depth=1.2, location=(0, 0, 0.75), rotation=(math.radians(90), 0, 0))
    hole = bpy.context.object
    mod = o.modifiers.new("b", "BOOLEAN"); mod.object = hole; mod.operation = 'DIFFERENCE'
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier="b")
    bpy.data.objects.remove(hole)
    o.data.materials.append(c)
    for p in o.data.polygons:
        p.use_smooth = True
    export("concrete_ring")


def cement_mixer():
    reset()
    o = mat("mixer_orange", srgb("ef7b22"), 0.5)
    g = mat("mixer_grey", srgb("6b6f73"), 0.5, metal=0.4)
    cyl(0.45, 0.7, (0, 0.1, 0.95), o, 24, rot=(math.radians(60), 0, 0), r2=0.3)
    sphere(0.42, (0, -0.15, 0.8), o)
    box((0.15, 1.1, 0.12), (0, 0, 0.45), g, 0.02)
    for x in (-0.35, 0.35):
        cyl(0.2, 0.08, (x, 0.35, 0.2), BLACK(), 20, rot=(0, math.radians(90), 0))
    cyl(0.025, 0.7, (0, -0.55, 0.4), g, 8, rot=(math.radians(60), 0, 0))
    export("cement_mixer")


def site_fence():
    """Забор стройки: синие листы профнастила, секция 3 м × 2.2 м."""
    reset()
    b = mat("fence_blue", srgb("2f5fae"), 0.45, metal=0.5)
    post = mat("fence_post", srgb("5a5f66"), 0.5, metal=0.6)
    for i in range(15):
        box((0.2, 0.05 if i % 2 else 0.02, 2.2), (-1.4 + i * 0.2, 0, 1.1), b, 0.0)
    for x in (-1.5, 1.5):
        cyl(0.04, 2.3, (x, 0.05, 1.15), post, 10)
    box((3.0, 0.06, 0.15), (0, -0.04, 1.6), WHITEP(), 0.0)
    export("site_fence")


def kiosk():
    """Ларёк «Продукты 24»: 3×2.2×2.6, витрина спереди."""
    reset()
    wall = mat("kiosk_wall", srgb("f4f1e6"), 0.5)
    trim = REDP()
    box((3.0, 2.2, 2.5), (0, 0, 1.25), wall, 0.03)
    box((3.1, 2.3, 0.15), (0, 0, 2.55), trim, 0.02)
    box((2.4, 0.04, 1.0), (0, -1.11, 1.5), GLASS(), 0.0)
    box((0.5, 0.04, 0.35), (0, -1.12, 0.95), mat("kiosk_window", srgb("26303a"), 0.2), 0.0)
    box((3.1, 0.06, 0.45), (0, -1.15, 2.2), YELLOWP(), 0.01)       # вывеска
    for i in range(18):                                            # товары за стеклом
        x = -1.05 + (i % 9) * 0.26
        z = 1.2 + (i // 9) * 0.45
        box((0.12, 0.1, 0.22), (x, -0.95, z), R.choice([REDP, BLUEP, YELLOWP, GREENP, WHITEP])(), 0.01)
    export("kiosk")


def bus_stop():
    reset()
    metal = mat("stop_metal", srgb("3a6f9a"), 0.45, metal=0.6)
    box((4.0, 1.6, 0.08), (0, 0, 2.6), metal, 0.02)
    for x in (-1.9, 1.9):
        for y in (-0.7, 0.7):
            cyl(0.05, 2.6, (x, y, 1.3), metal, 10)
    box((3.9, 0.04, 2.2), (0, 0.75, 1.4), GLASS(), 0.0)
    box((2.8, 0.4, 0.06), (0, 0.4, 0.5), WOOD(), 0.01)
    box((0.9, 0.05, 0.5), (0, -0.82, 2.25), mat("stop_sign", srgb("2a8a3a"), 0.5), 0.01)
    export("bus_stop")


def pallet_blocks():
    reset()
    wood = WOOD()
    blk = mat("cinder", srgb("8f8c86"), 0.95)
    for i in range(3):
        box((1.2, 0.12, 0.02), (0, -0.4 + i * 0.4, 0.13), wood, 0.0)
        box((1.2, 0.1, 0.1), (0, -0.4 + i * 0.4, 0.05), wood, 0.0)
    for i in range(6):
        for j in range(2):
            box((0.39, 0.19, 0.19), (-0.4 + (i % 3) * 0.4, -0.2 + (i // 3) * 0.4, 0.24 + j * 0.2), blk, 0.01)
    export("pallet_blocks")


def rebar():
    reset()
    r = RUST()
    for i in range(9):
        cyl(0.012, 4.0, (0, -0.1 + (i % 3) * 0.1, 0.06 + (i // 3) * 0.05), r, 6, rot=(0, math.radians(90), 0))
    export("rebar")


def sand_pile():
    reset()
    s = mat("sand", srgb("d9b97a"), 1.0)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1.0, location=(0, 0, 0), segments=24, ring_count=12)
    o = bpy.context.object
    o.scale = (2.0, 1.6, 0.9)
    o.data.materials.append(s)
    for p in o.data.polygons:
        p.use_smooth = True
    bpy.ops.mesh.primitive_cube_add(size=10, location=(0, 0, -5))
    cut = bpy.context.object
    m = o.modifiers.new("b", "BOOLEAN"); m.object = cut; m.operation = 'DIFFERENCE'
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier="b")
    bpy.data.objects.remove(cut)
    export("sand_pile")


def crane():
    """Башенный кран (декорация, высота ~24 м)."""
    reset()
    y = mat("crane_yellow", srgb("f2b81c"), 0.5, metal=0.3)
    for z in range(12):
        for x, yy in [(-0.6, -0.6), (0.6, -0.6), (-0.6, 0.6), (0.6, 0.6)]:
            cyl(0.06, 2.0, (x, yy, z * 2 + 1), y, 8)
        cyl(0.03, 2.4, (0, -0.6, z * 2 + 1), y, 6, rot=(0, math.radians(35), 0))
    box((22.0, 1.0, 1.2), (6.0, 0, 24.6), y, 0.02)
    box((2.0, 1.6, 1.8), (0, 0, 23.4), WHITEP(), 0.05)
    box((3.0, 1.6, 1.6), (-4.0, 0, 24.4), CONCRETE(), 0.02)
    cyl(0.02, 12.0, (12.0, 0, 18.5), BLACK(), 6)
    box((1.2, 1.2, 0.8), (12.0, 0, 12.2), CONCRETE(), 0.02)
    export("crane")


def wood_planks():
    reset()
    w = WOOD()
    for i in range(6):
        box((3.0, 0.22, 0.05), (0, -0.25 + (i % 3) * 0.24, 0.025 + (i // 3) * 0.06), w, 0.005, rot=(0, 0, (R.random() - 0.5) * 0.05))
    export("wood_planks")


if __name__ == "__main__":
    for f in [sofa, armchair, coffee_table, sideboard, wall_carpet, crt_tv, tv_stand, chandelier, ficus, balcony_door,
              railing, neighbor_door, paint_buckets,
              scaffold, concrete_ring, cement_mixer, site_fence, kiosk, bus_stop, pallet_blocks, rebar, sand_pile, crane, wood_planks]:
        f()
    print("V3 DONE")
