"""NPC/враги из частей (Blender): «пацан» (гопник в спортивке) и «апашка».
python3 people.py → assets/models/people/*.glb, плюс bueno.glb в assets/models/items/.
Модель смотрит в -Y Blender (= +Z в Godot), ноги на z=0. Каждая часть — отдельный объект с
точкой вращения в суставе и иерархией hips → torso → head / upper_arm → forearm, hips → thigh → shin.
Анимация — процедурно в Godot (scripts/characters/puppet.gd)."""
import bpy, math, sys, os
from mathutils import Vector
sys.path.insert(0, os.path.dirname(__file__))
import apartment_props as K
from apartment_props import mat, srgb, reset

ROOT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models")


def _sel(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def prim(kind, loc, scale=(1, 1, 1), rot=(0, 0, 0), m=None, sub=0, **kw):
    if kind == "sphere":
        bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=loc, rotation=rot, segments=kw.get("seg", 24), ring_count=kw.get("rings", 14))
    elif kind == "cyl":
        bpy.ops.mesh.primitive_cylinder_add(radius=1, depth=2, location=loc, rotation=rot, vertices=kw.get("seg", 20))
    elif kind == "cone":
        bpy.ops.mesh.primitive_cone_add(radius1=1, radius2=kw.get("r2", 0.5), depth=2, location=loc, rotation=rot, vertices=kw.get("seg", 24))
    elif kind == "cube":
        bpy.ops.mesh.primitive_cube_add(size=2, location=loc, rotation=rot)
    elif kind == "torus":
        bpy.ops.mesh.primitive_torus_add(major_radius=1, minor_radius=kw.get("minor", 0.2), location=loc, rotation=rot)
    o = bpy.context.object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True, rotation=True, location=False)
    if kw.get("bevel"):
        b = o.modifiers.new("bv", "BEVEL"); b.width = kw["bevel"]; b.segments = 3
    if sub:
        s = o.modifiers.new("sub", "SUBSURF"); s.levels = sub; s.render_levels = sub
    if m:
        o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    if kind in ("cone", "cyl", "cube"):
        _sel([o]); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
    return o


def limb(a, b, r1, r2, m, seg=18):
    """Конус между точками a и b (усечённый цилиндр — рука/нога)."""
    a = Vector(a); b = Vector(b)
    d = b - a
    mid = (a + b) / 2
    bpy.ops.mesh.primitive_cone_add(radius1=r1, radius2=r2, depth=d.length, location=mid, vertices=seg)
    o = bpy.context.object
    o.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()
    bpy.ops.object.transform_apply(rotation=True)
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    # закруглённые концы
    caps = [prim("sphere", tuple(a), (r1, r1, r1), m=m), prim("sphere", tuple(b), (r2, r2, r2), m=m)]
    return [o] + caps


def part(name, objs, pivot, parent=None):
    flat = []
    for o in objs:
        flat += o if isinstance(o, list) else [o]
    for o in flat:
        _sel([o]); bpy.ops.object.convert(target='MESH')   # применяем модификаторы
    _sel(flat)
    bpy.ops.object.join()
    o = bpy.context.object
    o.name = name
    bpy.context.scene.cursor.location = pivot
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    if parent:
        o.parent = parent
        o.matrix_parent_inverse = parent.matrix_world.inverted()
    return o


def face(skin, hc, s=1.0, female=False, glasses=False):
    """Голова с лицом. hc — центр головы. Возвращает список объектов."""
    eye_w = mat("eye_white", srgb("f4f1ec"), 0.25, coat=0.6)
    iris = mat("iris_brown", srgb("3a2314"), 0.15, coat=1.0)
    brow = mat("brow", srgb("2a1d16"), 0.8)
    lip = mat("lip_f" if female else "lip_m", srgb("b7706a" if female else "9e6758"), 0.5)
    x, y, z = hc
    o = [prim("sphere", hc, (0.098 * s, 0.108 * s, 0.122 * s), m=skin)]
    o.append(prim("sphere", (x, y - 0.03 * s, z - 0.06 * s), (0.075 * s, 0.075 * s, 0.065 * s), m=skin))   # челюсть
    o.append(prim("sphere", (x, y - 0.107 * s, z - 0.005 * s), (0.018 * s, 0.025 * s, 0.03 * s), m=skin))  # нос
    for sx in (-1, 1):
        o.append(prim("sphere", (x + sx * 0.098 * s, y + 0.005, z), (0.016 * s, 0.025 * s, 0.032 * s), m=skin))  # уши
        ex = x + sx * 0.038 * s
        o.append(prim("sphere", (ex, y - 0.088 * s, z + 0.022 * s), (0.017 * s, 0.01 * s, 0.012 * s), m=eye_w))
        o.append(prim("sphere", (ex, y - 0.097 * s, z + 0.022 * s), (0.008 * s, 0.004 * s, 0.008 * s), m=iris))
        o.append(prim("cube", (ex, y - 0.097 * s, z + 0.046 * s), (0.022 * s, 0.005 * s, 0.004 * s),
                      rot=(0, sx * math.radians(-8), 0), m=brow, bevel=0.002))
    o.append(prim("sphere", (x, y - 0.093 * s, z - 0.05 * s), (0.026 * s, 0.008 * s, 0.007 * s), m=lip))
    if glasses:
        frame = mat("glasses", srgb("3b2a20"), 0.3, coat=0.6)
        for sx in (-1, 1):
            o.append(prim("torus", (x + sx * 0.038 * s, y - 0.103 * s, z + 0.022 * s), (0.024 * s, 0.024 * s, 0.024 * s),
                          rot=(math.radians(90), 0, 0), m=frame, minor=0.12))
        o.append(prim("cube", (x, y - 0.104 * s, z + 0.026 * s), (0.012 * s, 0.003, 0.003), m=frame))
    return o


# ------------------------------------------------------------------ пацан

def patsan(name, jacket_hex, stripe_hex="f2f2f2", cap=True):
    reset()
    skin = mat("skin_m", srgb("d9a988"), 0.55, sheen=0.3)
    jacket = mat("tracksuit_" + jacket_hex, srgb(jacket_hex), 0.55, sheen=0.25)
    stripe = mat("stripe", srgb(stripe_hex), 0.5)
    pants = mat("pants_" + jacket_hex, srgb(jacket_hex), 0.6, sheen=0.25)
    shoe = mat("sneaker", srgb("e8e6e2"), 0.4)
    sole = mat("sole", srgb("2b2b2b"), 0.6)
    capm = mat("cap", srgb("17171a"), 0.7, sheen=0.3)
    hair = mat("buzz", srgb("2a1f18"), 0.9)

    hips_c = (0, 0, 0.97)
    hips = part("hips", [prim("sphere", hips_c, (0.158, 0.105, 0.1), m=pants)], hips_c)

    # торс: талия → грудь → плечи, куртка «олимпийка» с белым кантом и молнией
    t = [prim("cone", (0, 0, 1.23), (0.16, 0.105, 0.2), m=jacket, r2=1.22, seg=40)]
    t.append(prim("sphere", (0, 0.005, 1.42), (0.215, 0.12, 0.09), m=jacket, sub=0))
    t.append(prim("sphere", (0, -0.02, 1.33), (0.18, 0.11, 0.11), m=jacket))   # грудь
    t.append(prim("sphere", (0, 0, 1.1), (0.163, 0.108, 0.07), m=jacket))   # низ куртки
    t.append(prim("cube", (0, -0.128, 1.25), (0.006, 0.004, 0.17), m=stripe))   # молния
    t.append(prim("torus", (0, 0.0, 1.475), (0.075, 0.068, 0.06), m=jacket, minor=0.35))   # воротник
    t.append(prim("cyl", (0, 0, 1.515), (0.052, 0.052, 0.05), m=skin))   # шея
    for sx in (-1, 1):   # канты по бокам
        t.append(prim("cube", (sx * 0.162, 0, 1.24), (0.004, 0.012, 0.19), m=stripe))
    torso = part("torso", t, (0, 0, 1.06), hips)

    # голова
    hc = (0, -0.01, 1.655)
    h = face(skin, hc)
    h.append(prim("sphere", (hc[0], hc[1] + 0.025, hc[2] + 0.03), (0.1, 0.098, 0.104), m=hair))   # «ёжик»
    if cap:
        h.append(prim("sphere", (hc[0], hc[1] + 0.012, hc[2] + 0.07), (0.106, 0.112, 0.07), m=capm))
        h.append(prim("cylinder" if False else "cyl", (hc[0], hc[1] - 0.13, hc[2] + 0.072), (0.075, 0.07, 0.013),
                      rot=(math.radians(-8), 0, 0), m=capm, bevel=0.002))
        h.append(prim("sphere", (hc[0], hc[1] + 0.012, hc[2] + 0.14), (0.012, 0.012, 0.008), m=capm))
    head = part("head", h, (0, 0, 1.53), torso)

    for side, sx in (("L", -1), ("R", 1)):
        sh = (sx * 0.2, 0.0, 1.415)
        el = (sx * 0.225, 0.01, 1.14)
        wr = (sx * 0.23, -0.01, 0.89)
        ua = limb(sh, el, 0.066, 0.056, jacket)
        ua.append(prim("cube", (sx * 0.262, 0.0, 1.28), (0.004, 0.012, 0.13), rot=(0, sx * math.radians(-5), 0), m=stripe))
        upper = part("upper_arm_" + side, ua, sh, torso)
        fa = limb(el, (wr[0], wr[1], wr[2] + 0.03), 0.055, 0.045, jacket)
        fa.append(prim("torus", (wr[0], wr[1], wr[2] + 0.03), (0.04, 0.04, 0.03), m=stripe, minor=0.3))   # манжет
        fa.append(prim("sphere", (wr[0], wr[1] - 0.01, wr[2] - 0.045), (0.035, 0.045, 0.055), m=skin))   # кулак
        fa.append(prim("sphere", (wr[0] - sx * 0.025, wr[1] - 0.03, wr[2] - 0.03), (0.014, 0.014, 0.022), m=skin))   # большой палец
        part("forearm_" + side, fa, el, upper)

        hp = (sx * 0.095, 0, 0.93)
        kn = (sx * 0.1, -0.01, 0.5)
        an = (sx * 0.1, 0.0, 0.09)
        th = limb(hp, kn, 0.09, 0.07, pants)
        th.append(prim("cube", (sx * 0.175, 0, 0.72), (0.004, 0.012, 0.2), m=stripe))
        thigh = part("thigh_" + side, th, hp, hips)
        sn = limb(kn, an, 0.069, 0.058, pants)
        sn.append(prim("cube", (sx * 0.1, -0.045, 0.055), (0.052, 0.13, 0.045), m=shoe, bevel=0.02, sub=1))
        sn.append(prim("cube", (sx * 0.1, -0.045, 0.012), (0.056, 0.138, 0.012), m=sole, bevel=0.008))
        for i in range(3):
            sn.append(prim("cube", (sx * 0.1 + sx * 0.053, -0.06 + i * 0.025, 0.05), (0.002, 0.004, 0.022),
                           rot=(math.radians(25), 0, 0), m=sole))
        part("shin_" + side, sn, kn, thigh)
    export_people(name)


# ------------------------------------------------------------------ апашка

def apashka():
    reset()
    skin = mat("skin_old", srgb("c99a7c"), 0.6, sheen=0.3)
    dress = mat("dress", srgb("2f5f8f"), 0.8, sheen=0.25)
    flower = mat("dress_dots", srgb("f0d27a"), 0.7)
    vest = mat("velvet_vest", srgb("6e1f2e"), 0.75, sheen=0.25)
    gold = mat("gold_trim", srgb("d9a441"), 0.3, metal=0.9)
    scarf = mat("oramal", srgb("b8323a"), 0.85, sheen=0.25)
    scarf_p = mat("oramal_pattern", srgb("f3e3b0"), 0.8)
    stock = mat("stocking", srgb("8a6f5d"), 0.6)
    slip = mat("slipper", srgb("2f7fd8"), 0.7, sheen=0.25)
    hairm = mat("grey_hair", srgb("b9b4ad"), 0.8)

    hips_c = (0, 0, 0.86)
    hh = [prim("sphere", hips_c, (0.2, 0.15, 0.13), m=dress)]
    # юбка до щиколоток (часть таза)
    hh.append(prim("cone", (0, 0, 0.5), (0.31, 0.25, 0.37), m=dress, r2=0.62, seg=48))
    import random
    random.seed(4)
    hh.append(prim("torus", (0, 0, 0.16), (0.31, 0.25, 0.25), m=flower, minor=0.05))
    hh.append(prim("torus", (0, 0, 0.2), (0.3, 0.243, 0.2), m=flower, minor=0.025))
    hips = part("hips", hh, hips_c)

    t = [prim("cone", (0, 0, 1.08), (0.17, 0.125, 0.17), m=dress, r2=1.1, seg=40)]
    t.append(prim("sphere", (0, -0.01, 1.13), (0.17, 0.125, 0.11), m=dress))
    # жилетка-камзол с золотой тесьмой
    t.append(prim("sphere", (0, 0.01, 1.1), (0.218, 0.17, 0.2), m=vest, seg=40, rings=20))
    for sx in (-1, 1):
        t.append(prim("cube", (sx * 0.04, -0.17, 1.1), (0.006, 0.012, 0.12), m=gold))
    t.append(prim("torus", (0, 0.01, 0.97), (0.192, 0.148, 0.08), m=gold, minor=0.06))
    t.append(prim("sphere", (0, 0.01, 1.255), (0.19, 0.125, 0.055), m=dress))
    t.append(prim("cyl", (0, 0.0, 1.32), (0.05, 0.05, 0.05), m=skin))
    torso = part("torso", t, (0, 0, 0.92), hips)

    hc = (0, -0.005, 1.44)
    h = face(skin, hc, 0.98, female=True, glasses=True)
    h.append(prim("sphere", (hc[0], hc[1] + 0.03, hc[2] + 0.03), (0.1, 0.1, 0.11), m=hairm))
    # орамал (платок) поверх головы, узел под подбородком сзади — треугольник на спине
    h.append(prim("sphere", (hc[0], hc[1] + 0.045, hc[2] + 0.035), (0.113, 0.108, 0.12), m=scarf))
    h.append(prim("cone", (hc[0], hc[1] + 0.1, hc[2] - 0.1), (0.1, 0.03, 0.09), rot=(math.radians(-15), 0, 0), m=scarf, r2=0.2, seg=4))
    for i in range(14):
        a = i / 14 * math.tau
        h.append(prim("sphere", (hc[0] + math.cos(a) * 0.1, hc[1] + 0.045 + math.sin(a) * 0.1, hc[2] - 0.02), (0.01, 0.01, 0.01), m=scarf_p, seg=8, rings=6))
    head = part("head", h, (0, 0, 1.33), torso)

    for side, sx in (("L", -1), ("R", 1)):
        sh = (sx * 0.2, 0.01, 1.25)
        el = (sx * 0.23, 0.02, 1.0)
        wr = (sx * 0.24, 0.0, 0.79)
        ua = limb(sh, el, 0.06, 0.05, dress)
        upper = part("upper_arm_" + side, ua, sh, torso)
        fa = limb(el, (wr[0], wr[1], wr[2] + 0.03), 0.048, 0.034, skin)
        fa.append(prim("torus", (el[0], el[1], el[2] - 0.03), (0.05, 0.05, 0.03), m=dress, minor=0.3))
        fa.append(prim("sphere", (wr[0], wr[1] - 0.01, wr[2] - 0.035), (0.035, 0.045, 0.05), m=skin))
        fa.append(prim("torus", (wr[0], wr[1], wr[2] + 0.02), (0.035, 0.035, 0.02), m=gold, minor=0.25))   # браслет
        part("forearm_" + side, fa, el, upper)

        hp = (sx * 0.09, 0, 0.82)
        kn = (sx * 0.095, -0.01, 0.45)
        an = (sx * 0.095, 0.0, 0.08)
        thigh = part("thigh_" + side, limb(hp, kn, 0.08, 0.062, stock), hp, hips)
        sn = limb(kn, an, 0.06, 0.042, stock)
        sn.append(prim("cube", (sx * 0.095, -0.035, 0.035), (0.055, 0.12, 0.03), m=slip, bevel=0.015, sub=1))
        sn.append(prim("sphere", (sx * 0.095, -0.12, 0.055), (0.04, 0.03, 0.02), m=mat("pompom", srgb("f5f5f5"), 0.95, sheen=0.25)))
        part("shin_" + side, sn, kn, thigh)
    export_people("apashka")


def export_people(name):
    K.OUT = os.path.join(ROOT, "people")
    os.makedirs(K.OUT, exist_ok=True)
    K.export(name)


# ------------------------------------------------------------------ Kinder-Bueno-подобный батончик (без логотипов)

def bueno():
    reset()
    milk = mat("milk_choc", srgb("8a5530"), 0.3, coat=0.5)
    dark = mat("dark_choc", srgb("3a2114"), 0.25, coat=0.6)
    wafer = mat("wafer", srgb("e3b77b"), 0.75)
    cream = mat("hazelnut_cream", srgb("f3e7d3"), 0.5)
    wrap = mat("wrapper", srgb("fbfbfb"), 0.25, coat=0.8)
    band = mat("wrapper_band", srgb("e8722a"), 0.3, coat=0.7)
    objs = []
    L, W, H = 0.42, 0.12, 0.08
    # 4 «горбика» в шоколаде
    for i in range(4):
        x = -L / 2 + L / 8 + i * L / 4 - 0.03
        objs.append(prim("sphere", (x, 0, H * 0.55), (L / 8.6, W / 2, H * 0.55), m=milk, seg=24))
    objs.append(prim("cube", (-0.03, 0, H * 0.28), (L / 2 - 0.02, W / 2 - 0.003, H * 0.28), m=milk, bevel=0.015))
    # тёмные полоски-зигзаг
    for i in range(9):
        x = -L / 2 + 0.03 + i * (L - 0.1) / 8
        objs.append(prim("cyl", (x - 0.03, 0, H * 1.0), (0.004, 0.004, W / 2 * 0.95), rot=(math.radians(90), 0, math.radians(30 if i % 2 else -30)), m=dark, seg=8))
    # откусанный торец: вафля + крем
    objs.append(prim("cube", (-L / 2 - 0.025, 0, H * 0.45), (0.01, W / 2 - 0.01, H * 0.38), m=wafer, bevel=0.004))
    objs.append(prim("cube", (-L / 2 - 0.032, 0, H * 0.45), (0.004, W / 2 - 0.025, H * 0.22), m=cream))
    # обёртка, наполовину снятая
    objs.append(prim("cube", (L / 2 - 0.02, 0, H * 0.5), (0.07, W / 2 + 0.008, H * 0.6), m=wrap, bevel=0.01))
    objs.append(prim("cube", (L / 2 - 0.02, 0, H * 0.5), (0.025, W / 2 + 0.01, H * 0.62), m=band, bevel=0.006))
    objs.append(prim("cube", (L / 2 + 0.06, 0, H * 0.5), (0.012, W / 2 + 0.02, H * 0.35), m=wrap, bevel=0.004))   # зубчатый шов
    part("bueno", objs, (0, 0, H * 0.5))
    K.OUT = os.path.join(ROOT, "items")
    os.makedirs(K.OUT, exist_ok=True)
    K.export("bueno")


if __name__ == "__main__":
    patsan("patsan_blue", "1f2f6b")
    patsan("patsan_black", "202124")
    patsan("patsan_red", "7a1d22")
    apashka()
    bueno()
    print("ALL DONE")
