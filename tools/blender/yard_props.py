"""Двор (Blender): Жигули, лавочка, мусорка, фонарь, деревья, кусты, детская площадка, гараж, балкон.
Запуск: python3 yard_props.py → assets/models/yard/*.glb  (размеры — настоящие, метры; фасад в -Y Blender = +Z Godot)."""
import bpy, math, sys, os, random
sys.path.insert(0, os.path.dirname(__file__))
import apartment_props as K
from apartment_props import mat, srgb, box, cyl, sphere, torus, cushion, reset
K.OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "yard")
os.makedirs(K.OUT, exist_ok=True)
export = K.export
K.JOIN = True
R = random.Random(5)

BLACK = lambda: mat("black", srgb("1d1d20"), 0.5)
TIRE = lambda: mat("tire", srgb("222225"), 0.85)
CHROME = lambda: mat("chrome", srgb("dfe2e7"), 0.15, metal=1.0)
GLASS = lambda: mat("car_glass", srgb("8fb3c9"), 0.05, coat=1.0)
WOOD = lambda: mat("bench_wood", srgb("b9783f"), 0.6)
GREEN_PAINT = lambda: mat("green_paint", srgb("3f8a55"), 0.5, metal=0.3)
GREY_METAL = lambda: mat("grey_metal", srgb("8d9196"), 0.45, metal=0.6)
BARK = lambda: mat("bark", srgb("6b4b33"), 0.9)
BIRCH = lambda: mat("birch_bark", srgb("ece8df"), 0.8)
LEAF = [lambda: mat("leaf_a", srgb("5ea04a"), 0.7, sheen=0.3), lambda: mat("leaf_b", srgb("78b955"), 0.7, sheen=0.3),
        lambda: mat("leaf_c", srgb("4a8a3e"), 0.7, sheen=0.3)]
RED = lambda: mat("red", srgb("e2514c"), 0.45)
YELLOW = lambda: mat("yellow", srgb("f2c94c"), 0.45)
BLUE = lambda: mat("blue", srgb("4f86e8"), 0.45)
WHITE = lambda: mat("white", srgb("f3f1ec"), 0.4)


def lada(color="e8e2d0", name="lada"):
    """ВАЗ-2107: угловатый седан 4.1×1.62×1.44. Перед — в -Y."""
    reset()
    body = mat("lada_" + color, srgb(color), 0.25, coat=0.8)
    L, W = 4.1, 1.62
    box((W, L, 0.62), (0, 0, 0.55), body, 0.05, 3)                       # нижний кузов
    box((W - 0.06, 2.0, 0.5), (0, 0.25, 1.1), body, 0.05, 3)              # салон
    # стёкла
    box((W - 0.12, 0.05, 0.4), (0, -0.76, 1.1), GLASS(), 0.01, rot=(math.radians(-25), 0, 0))
    box((W - 0.12, 0.05, 0.38), (0, 1.26, 1.1), GLASS(), 0.01, rot=(math.radians(22), 0, 0))
    for x in (-W / 2 + 0.02, W / 2 - 0.02):
        box((0.03, 1.8, 0.36), (x, 0.25, 1.12), GLASS(), 0.005)
    # капот/багажник-грани, решётка, фары
    box((1.3, 0.05, 0.18), (0, -L / 2, 0.62), CHROME(), 0.01)
    for x in (-0.6, 0.6):
        box((0.3, 0.04, 0.16), (x, -L / 2 - 0.01, 0.62), mat("headlight", srgb("fff6dc"), 0.1, emit=0.4), 0.01)
        box((0.28, 0.04, 0.12), (x, L / 2 + 0.01, 0.62), mat("taillight", srgb("d0302a"), 0.2), 0.01)
    box((W + 0.04, 0.12, 0.14), (0, -L / 2 - 0.02, 0.36), CHROME(), 0.03)   # бамперы
    box((W + 0.04, 0.12, 0.14), (0, L / 2 + 0.02, 0.36), CHROME(), 0.03)
    for y in (-1.25, 1.3):
        for x in (-W / 2 + 0.02, W / 2 - 0.02):
            cyl(0.3, 0.2, (x, y, 0.3), TIRE(), rot=(0, math.pi / 2, 0))
            cyl(0.17, 0.21, (x, y, 0.3), CHROME(), rot=(0, math.pi / 2, 0))
    box((0.6, 0.02, 0.12), (0, -L / 2 - 0.03, 0.22), WHITE(), 0.0)          # номер
    export(name)


def bench():
    reset()
    for x in (-0.8, 0.8):
        box((0.08, 0.5, 0.42), (x, 0, 0.21), GREY_METAL(), 0.01)
        box((0.08, 0.06, 0.5), (x, 0.22, 0.65), GREY_METAL(), 0.01)
    for i in range(3):
        box((1.9, 0.12, 0.04), (0, -0.16 + i * 0.14, 0.44), WOOD(), 0.01)
    for i in range(2):
        box((1.9, 0.04, 0.12), (0, 0.25, 0.62 + i * 0.16), WOOD(), 0.01)
    export("bench")


def trash_container():
    reset()
    box((1.3, 1.0, 1.1), (0, 0, 0.65), GREEN_PAINT(), 0.03)
    box((1.34, 1.04, 0.06), (0, 0, 1.22), mat("lid", srgb("2f6e43"), 0.5, metal=0.3), 0.02)
    for x in (-0.5, 0.5):
        for y in (-0.35, 0.35):
            cyl(0.08, 0.06, (x, y, 0.08), TIRE(), rot=(0, math.pi / 2, 0))
    cushion((0.5, 0.4, 0.25), (0.2, 0.1, 1.35), mat("trash_bag", srgb("2a2a2e"), 0.4, coat=0.5), 0.4)
    export("trash_container")


def streetlamp():
    reset()
    cyl(0.12, 0.4, (0, 0, 0.2), GREY_METAL(), r2=0.09)
    cyl(0.07, 6.5, (0, 0, 3.6), GREY_METAL(), r2=0.05)
    cyl(0.04, 1.4, (0, -0.65, 6.85), GREY_METAL(), rot=(math.radians(80), 0, 0))
    box((0.35, 0.6, 0.15), (0, -1.3, 6.9), GREY_METAL(), 0.04)
    box((0.3, 0.5, 0.03), (0, -1.3, 6.81), mat("lamp_lens", srgb("fff1d6"), 0.2, emit=1.5), 0.01)
    export("streetlamp")


def tree(kind="round", name="tree", h=7.0):
    reset()
    trunk = BIRCH() if kind == "birch" else BARK()
    cyl(0.22 if kind != "birch" else 0.16, h * 0.6, (0, 0, h * 0.3), trunk, verts=12, r2=0.14 if kind != "birch" else 0.1)
    if kind == "birch":
        for i in range(10):   # чёрные полоски берёзы
            box((0.33, 0.33, 0.04), (0, 0, 0.5 + i * 0.35), mat("birch_dark", srgb("2b2b2b"), 0.8), 0.0,
                rot=(0, 0, R.uniform(0, 3)))
    n = 14 if kind != "poplar" else 18
    for i in range(n):
        a = R.uniform(0, math.tau)
        r = R.uniform(0.2, 1.8 if kind != "poplar" else 1.0)
        z = h * R.uniform(0.55, 1.0) if kind != "poplar" else h * R.uniform(0.35, 1.05)
        s = R.uniform(0.9, 1.6)
        sphere(s, (math.cos(a) * r, math.sin(a) * r, z), R.choice(LEAF)(), (1, 1, 0.85))
    # пара веток
    for i in range(3):
        a = i * 2.1
        cyl(0.06, 1.4, (math.cos(a) * 0.4, math.sin(a) * 0.4, h * 0.55), trunk, verts=8,
            rot=(math.cos(a) * 0.8, math.sin(a) * 0.8, 0))
    export(name)


def bush():
    reset()
    for i in range(7):
        sphere(R.uniform(0.4, 0.65), (R.uniform(-0.6, 0.6), R.uniform(-0.4, 0.4), R.uniform(0.35, 0.6)), R.choice(LEAF)(), (1, 1, 0.8))
    export("bush")


def slide():
    """Горка: башня 1.2×1.2, площадка на 1.5 м, скат в -Y, лесенка сзади."""
    reset()
    for x in (-0.55, 0.55):
        for y in (-0.55, 0.55):
            cyl(0.05, 2.6, (x, y, 1.3), BLUE())
    box((1.2, 1.2, 0.08), (0, 0, 1.5), RED(), 0.02)
    # крыша-домик
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=1.0, depth=0.7, location=(0, 0, 2.95), rotation=(0, 0, math.pi / 4))
    K.finish(bpy.context.object, YELLOW(), 0.02)
    # ограждение
    for x in (-0.6, 0.6):
        box((0.04, 1.2, 0.5), (x, 0, 1.8), YELLOW(), 0.01)
    # скат
    box((0.6, 2.6, 0.06), (0, -1.55, 0.78), mat("slide_steel", srgb("dfe2e7"), 0.15, metal=0.9), 0.02, rot=(math.radians(-33), 0, 0))
    for x in (-0.32, 0.32):
        box((0.04, 2.6, 0.18), (x, -1.55, 0.84), RED(), 0.01, rot=(math.radians(-33), 0, 0))
    # лесенка
    for i in range(5):
        box((0.5, 0.04, 0.04), (0, 0.85 + i * 0.05, 0.3 + i * 0.3), YELLOW(), 0.01)
    for x in (-0.25, 0.25):
        box((0.05, 0.05, 1.7), (x, 0.95, 0.8), BLUE(), 0.01, rot=(math.radians(15), 0, 0))
    export("slide")


def swing_frame():
    reset()
    for x in (-1.2, 1.2):
        for y in (-0.6, 0.6):
            cyl(0.05, 2.6, (x, y * 0.6, 1.25), BLUE(), rot=(y * 0.4, 0, 0))
    cyl(0.06, 2.5, (0, 0, 2.45), BLUE(), rot=(0, math.pi / 2, 0))
    export("swing_frame")


def swing_seat():
    """Сиденье на цепях; origin — точка подвеса (крутится в Godot)."""
    reset()
    for x in (-0.25, 0.25):
        cyl(0.01, 1.85, (x, 0, -0.93), GREY_METAL(), verts=6)
    box((0.6, 0.3, 0.05), (0, 0, -1.85), RED(), 0.02)
    export("swing_seat")


def sandbox():
    reset()
    for x, y, w, d in ((0, -1.4, 2.9, 0.12), (0, 1.4, 2.9, 0.12), (-1.4, 0, 0.12, 2.9), (1.4, 0, 0.12, 2.9)):
        box((w, d, 0.3), (x, y, 0.15), WOOD(), 0.02)
    box((2.7, 2.7, 0.2), (0, 0, 0.1), mat("sand", srgb("e8cf92"), 0.95), 0.02, 3, 1)
    cyl(0.1, 0.12, (0.5, 0.3, 0.26), RED(), r2=0.13)   # ведёрко
    box((0.05, 0.3, 0.02), (-0.4, -0.2, 0.22), BLUE(), 0.005)   # совочек
    export("sandbox")


def carousel():
    reset()
    cyl(1.0, 0.08, (0, 0, 0.3), mat("carousel_top", srgb("f2a7bd"), 0.5), verts=32)
    cyl(0.08, 0.3, (0, 0, 0.15), GREY_METAL())
    for i in range(4):
        a = i * math.pi / 2
        cyl(0.03, 0.9, (math.cos(a) * 0.8, math.sin(a) * 0.8, 0.75), YELLOW())
    torus(0.8, 0.03, (0, 0, 1.2), YELLOW())
    export("carousel")


def garage(color="4c7fa0", name="garage"):
    """Металлический гараж 3×6×2.5, ворота смотрят в -Y. Можно запрыгнуть на крышу."""
    reset()
    m = mat("garage_" + color, srgb(color), 0.5, metal=0.4)
    box((3.0, 6.0, 2.5), (0, 0, 1.25), m, 0.02)
    box((3.1, 6.2, 0.06), (0, 0.05, 2.53), mat("roof_tar", srgb("3a3a3c"), 0.85), 0.01)
    box((2.6, 0.04, 2.1), (0, -3.01, 1.05), mat("garage_door_" + color, srgb(color), 0.45, metal=0.5), 0.01)
    box((0.02, 0.05, 2.0), (0, -3.04, 1.05), BLACK(), 0.0)
    cyl(0.04, 0.12, (0.3, -3.06, 1.0), CHROME(), rot=(math.pi / 2, 0, 0))
    box((0.5, 0.02, 0.3), (-0.8, -3.04, 1.8), mat("rust", srgb("8a4b25"), 0.9), 0.0)
    export(name)


def balcony():
    """Балкон хрущёвки: плита + ограждение; origin — у стены, по центру. Выступ в -Y на 0.9 м."""
    reset()
    box((2.6, 0.9, 0.12), (0, -0.45, 0), mat("concrete_slab", srgb("b9b5ab"), 0.85), 0.01)
    box((2.6, 0.05, 1.0), (0, -0.9, 0.55), mat("balcony_panel", srgb("dcd4c2"), 0.7), 0.01)
    for x in (-1.3, 1.3):
        box((0.05, 0.9, 1.0), (x, -0.45, 0.55), mat("balcony_panel", srgb("dcd4c2"), 0.7), 0.01)
    if R.random() < 0.6:   # бельё на верёвке
        cyl(0.005, 2.4, (0, -0.6, 1.4), BLACK(), rot=(0, math.pi / 2, 0))
        for i, c in enumerate(("f2a7bd", "5b8def", "f3f1ec", "f2c94c")):
            box((0.3, 0.02, 0.4), (-0.8 + i * 0.5, -0.6, 1.2), mat("laundry_" + c, srgb(c), 0.9), 0.01)
    export("balcony")


def entrance_canopy():
    reset()
    box((2.4, 1.6, 0.12), (0, -0.8, 0), mat("concrete_slab", srgb("b9b5ab"), 0.85), 0.01)
    box((2.2, 0.1, 2.15), (0, -0.05, -1.25), mat("entrance_door", srgb("6b4a30"), 0.5), 0.01)   # дверь подъезда
    box((0.15, 0.05, 0.25), (0.6, -0.12, -1.0), mat("intercom", srgb("9aa0a6"), 0.4, metal=0.6), 0.01)
    export("entrance_canopy")


def window_frame():
    """Окно хрущёвки 1.4×1.5: деревянная рама + стекло; origin — центр окна, лицо в -Y."""
    reset()
    box((1.4, 0.06, 1.5), (0, 0.02, 0), mat("win_glass", srgb("6f8ea6"), 0.05, coat=1.0), 0.0)
    for x in (-0.7, 0, 0.7):
        box((0.06, 0.08, 1.5), (x, -0.01, 0), WHITE(), 0.005)
    for z in (-0.75, 0.75, 0.25):
        box((1.4, 0.08, 0.06), (0, -0.01, z), WHITE(), 0.005)
    box((1.55, 0.18, 0.05), (0, -0.07, -0.78), WHITE(), 0.005)
    export("window_frame")


def fence_segment():
    reset()
    for x in (-1.0, 1.0):
        cyl(0.03, 0.9, (x, 0, 0.45), GREEN_PAINT())
    for z in (0.3, 0.75):
        cyl(0.02, 2.0, (0, 0, z), GREEN_PAINT(), rot=(0, math.pi / 2, 0))
    for i in range(9):
        cyl(0.012, 0.6, (-0.8 + i * 0.2, 0, 0.5), GREEN_PAINT())
    export("fence_segment")


def pipe_support():
    """П-образная опора теплотрассы, высота h параметр в Godot масштабом по Y. Здесь 1 м."""
    reset()
    for x in (-0.4, 0.4):
        box((0.15, 0.15, 1.0), (x, 0, 0.5), mat("concrete_post", srgb("a8a49b"), 0.85), 0.01)
    box((1.0, 0.2, 0.12), (0, 0, 1.0), mat("concrete_post", srgb("a8a49b"), 0.85), 0.01)
    export("pipe_support")


if __name__ == "__main__":
    lada("e8e2d0", "lada"); lada("c0392b", "lada_red"); lada("2e6db4", "lada_blue")
    bench(); trash_container(); streetlamp()
    tree("round", "tree_round", 7.5); tree("birch", "tree_birch", 8.0); tree("poplar", "tree_poplar", 10.0); bush()
    slide(); swing_frame(); swing_seat(); sandbox(); carousel()
    garage("4c7fa0", "garage_blue"); garage("8b9a5b", "garage_green"); garage("9a6b4c", "garage_brown")
    balcony(); entrance_canopy(); window_frame(); fence_segment(); pipe_support()
    print("ALL DONE")
