"""Предметы инвентаря (Blender): изолента, гвозди, болты, труба, семки, ключи, вака, оружие.
python3 items.py → assets/models/items/<id>.glb. Размеры «игровые» — крупнее реальных, чтобы было видно."""
import bpy, math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
import apartment_props as K
from apartment_props import mat, srgb, reset
from people import prim, limb, part

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "items")


def save(name, objs, pivot=(0, 0, 0)):
    part(name, objs, pivot)
    K.OUT = OUT
    os.makedirs(OUT, exist_ok=True)
    K.export(name)


def tape():
    reset()
    blue = mat("tape_blue", srgb("1f5fd1"), 0.35, coat=0.5)
    core = mat("tape_core", srgb("d9c9a8"), 0.8)
    o = [prim("cyl", (0, 0, 0.06), (0.14, 0.14, 0.05), m=blue, seg=36, bevel=0.01)]
    o.append(prim("cyl", (0, 0, 0.06), (0.085, 0.085, 0.052), m=core, seg=36))
    o.append(prim("cyl", (0, 0, 0.06), (0.075, 0.075, 0.06), m=mat("hole", srgb("2a2a2a"), 0.9), seg=36))
    o.append(prim("cube", (0.16, 0.0, 0.06), (0.05, 0.002, 0.045), rot=(0, 0, math.radians(15)), m=blue))
    save("tape", o)


def nails():
    reset()
    steel = mat("nail_steel", srgb("9aa3ad"), 0.35, metal=0.9)
    box = mat("nail_box", srgb("c8902e"), 0.7)
    o = [prim("cube", (0, 0, 0.05), (0.13, 0.08, 0.05), m=box, bevel=0.008)]
    for i in range(9):
        x = -0.09 + (i % 3) * 0.09
        y = -0.04 + (i // 3) * 0.04
        ang = math.radians(-20 + (i * 17) % 40)
        o.append(prim("cyl", (x, y, 0.15), (0.006, 0.006, 0.08), rot=(ang, ang * 0.5, 0), m=steel, seg=8))
        o.append(prim("cyl", (x + math.sin(ang * 0.5) * 0.08, y - math.sin(ang) * 0.08, 0.23), (0.016, 0.016, 0.004), rot=(ang, ang * 0.5, 0), m=steel, seg=12))
    save("nails", o)


def bolts():
    reset()
    steel = mat("bolt_steel", srgb("7d8894"), 0.3, metal=1.0)
    o = []
    for i, (x, y, r) in enumerate([(-0.07, 0, 20), (0.06, 0.03, -35), (0.0, -0.06, 70)]):
        o.append(prim("cyl", (x, y, 0.025), (0.035, 0.035, 0.022), rot=(0, 0, math.radians(r)), m=steel, seg=6, bevel=0.004))
        o.append(prim("cyl", (x + math.cos(math.radians(r)) * 0.09, y + math.sin(math.radians(r)) * 0.09, 0.02), (0.016, 0.016, 0.09),
                      rot=(0, math.radians(90), math.radians(r)), m=steel, seg=12))
    save("bolts", o)


def pipe_part():
    reset()
    iron = mat("pipe_iron", srgb("6f6a66"), 0.55, metal=0.8)
    rust = mat("pipe_rust", srgb("8a4b2a"), 0.9)
    o = [prim("cyl", (0, 0, 0.05), (0.045, 0.045, 0.32), rot=(0, math.radians(90), 0), m=iron, seg=20)]
    o.append(prim("cyl", (0.3, 0, 0.05), (0.058, 0.058, 0.04), rot=(0, math.radians(90), 0), m=rust, seg=6, bevel=0.005))
    o.append(prim("cyl", (-0.12, 0, 0.05), (0.047, 0.047, 0.06), rot=(0, math.radians(90), 0), m=rust, seg=20))
    save("pipe_part", o)


def seeds():
    reset()
    bag = mat("seeds_bag", srgb("e8c53a"), 0.4, coat=0.4)
    band = mat("seeds_band", srgb("2c7a2a"), 0.5)
    seed = mat("seed", srgb("1f1f1f"), 0.4)
    o = [prim("cube", (0, 0, 0.13), (0.09, 0.035, 0.13), m=bag, bevel=0.03, sub=1)]
    o.append(prim("cube", (0, -0.037, 0.12), (0.07, 0.004, 0.035), m=band))
    o.append(prim("sphere", (0.0, -0.038, 0.17), (0.035, 0.004, 0.035), m=mat("sun", srgb("f39a1c"), 0.5)))
    for i in range(5):
        o.append(prim("sphere", (-0.11 + i * 0.05, -0.08, 0.008), (0.012, 0.007, 0.004), rot=(0, 0, i), m=seed, seg=10, rings=6))
    save("seeds", o)


def keys():
    reset()
    brass = mat("key_brass", srgb("d4a84a"), 0.3, metal=0.9)
    ring = mat("key_ring", srgb("b8bcc2"), 0.25, metal=1.0)
    o = [prim("torus", (0, 0, 0.01), (0.07, 0.07, 0.07), m=ring, minor=0.08)]
    for i, a in enumerate([-25, 20]):
        r = math.radians(a)
        cx, cy = math.sin(r) * 0.13, -math.cos(r) * 0.13 - 0.04
        o.append(prim("cyl", (math.sin(r) * 0.06, -math.cos(r) * 0.06 - 0.03, 0.01), (0.04, 0.04, 0.006), m=brass, seg=24))
        o.append(prim("cube", (cx, cy, 0.01), (0.012, 0.08, 0.005), rot=(0, 0, r), m=brass))
        for t in range(3):
            o.append(prim("cube", (cx + math.cos(r) * 0.016, cy - 0.02 - t * 0.02, 0.01), (0.008, 0.006, 0.005), rot=(0, 0, r), m=brass))
    save("keys", o)


def vaka():
    reset()
    body = mat("vaka_body", srgb("7b4bff"), 0.25, coat=0.8)
    glass = mat("vaka_glass", srgb("ff5fa2"), 0.1, coat=1.0)
    tip = mat("vaka_tip", srgb("202020"), 0.4)
    o = [prim("cube", (0, 0, 0.09), (0.05, 0.022, 0.09), m=body, bevel=0.015)]
    o.append(prim("cube", (0, -0.002, 0.2), (0.042, 0.02, 0.03), m=glass, bevel=0.01))
    o.append(prim("cube", (0, 0, 0.245), (0.018, 0.012, 0.02), m=tip, bevel=0.006))
    o.append(prim("cube", (0, -0.023, 0.06), (0.03, 0.002, 0.012), m=mat("screen", srgb("101010"), 0.2)))
    save("vaka", o)


def weapon(name, kind):
    reset()
    wood = mat("stick_wood", srgb("8a5a2f"), 0.75)
    tapem = mat("tape_blue", srgb("1f5fd1"), 0.35, coat=0.5)
    steel = mat("nail_steel", srgb("9aa3ad"), 0.35, metal=0.9)
    iron = mat("pipe_iron", srgb("6f6a66"), 0.5, metal=0.85)
    o = []
    if kind in ("stick", "nail_stick"):
        o += limb((0, 0, 0), (0, 0, 1.0), 0.035, 0.03, wood)
        o.append(prim("cyl", (0, 0, 0.1), (0.04, 0.04, 0.1), m=tapem, seg=16))
        if kind == "nail_stick":
            for i in range(10):
                z = 0.6 + (i // 2) * 0.08
                a = math.radians(i * 77)
                o.append(prim("cyl", (math.cos(a) * 0.05, math.sin(a) * 0.05, z), (0.005, 0.005, 0.05), rot=(math.sin(a) * math.radians(90), -math.cos(a) * math.radians(90), 0), m=steel, seg=6))
            o.append(prim("cyl", (0, 0, 0.55), (0.037, 0.037, 0.04), m=tapem, seg=16))
    else:
        o.append(prim("cyl", (0, 0, 0.5), (0.04, 0.04, 0.5), m=iron, seg=20))
        o.append(prim("cyl", (0, 0, 0.13), (0.045, 0.045, 0.13), m=tapem, seg=20))
        o.append(prim("cyl", (0, 0, 0.98), (0.055, 0.055, 0.035), m=iron, seg=6, bevel=0.005))
    save(name, o)


if __name__ == "__main__":
    tape(); nails(); bolts(); pipe_part(); seeds(); keys(); vaka()
    weapon("stick", "stick"); weapon("nail_stick", "nail_stick"); weapon("pipe", "pipe")
    print("ITEMS DONE")
