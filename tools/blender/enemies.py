"""Враги (Blender): таракан. python3 enemies.py → assets/models/enemies/*.glb
Таракан смотрит в -Y Blender (= +Z в Godot), длина ~0.36 м. Ноги и усы — отдельные объекты (анимируются в Godot)."""
import bpy, math, sys, os
sys.path.insert(0, os.path.dirname(__file__))
import apartment_props as K
from apartment_props import mat, srgb, sphere, cyl, reset
K.OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "enemies")
os.makedirs(K.OUT, exist_ok=True)

def named(o, n):
    o.name = n; return o

def cockroach():
    reset()
    shell = mat("roach_shell", srgb("5a2e14"), 0.18, coat=0.9)
    dark = mat("roach_dark", srgb("2a160b"), 0.35, coat=0.4)
    eye = mat("roach_eye", srgb("0a0a0a"), 0.1, coat=1.0)
    named(sphere(0.1, (0, 0.05, 0.07), shell, (0.85, 1.7, 0.45)), "body")
    named(sphere(0.06, (0, -0.15, 0.065), dark, (1.1, 0.8, 0.6)), "head")
    for x in (-0.035, 0.035):
        named(sphere(0.014, (x, -0.2, 0.08), eye), "eye")
    # «мультяшные» белые глаза
    for x in (-0.03, 0.03):
        named(sphere(0.022, (x, -0.19, 0.105), mat("white_eye", srgb("ffffff"), 0.3)), "eyewhite")
        named(sphere(0.011, (x, -0.207, 0.108), eye), "pupil")
    # усы
    for i, x in enumerate((-1, 1)):
        o = cyl(0.004, 0.32, (x * 0.07, -0.33, 0.12), dark, verts=6, rot=(math.radians(70), 0, x * math.radians(25)))
        named(o, "antenna_%d" % i)
    # ноги: 3 пары
    for i, y in enumerate((-0.06, 0.04, 0.14)):
        for side in (-1, 1):
            o = cyl(0.007, 0.2, (side * 0.13, y, 0.04), dark, verts=6, rot=(0, side * math.radians(70), 0))
            named(o, "leg_%d_%s" % (i, "L" if side < 0 else "R"))
    K.export("cockroach")

cockroach()
print("ALL DONE")
