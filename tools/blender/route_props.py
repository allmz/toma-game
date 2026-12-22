"""Build the scenery meshes and mechanical bosses for the city routes."""
from pathlib import Path
from math import pi
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
argv = sys.argv[:]
model_dir = Path(__file__).resolve().parents[2] / "assets/models"
sys.argv = [__file__, str(model_dir / "routes")]
import apartment_props as prop
from apartment_props import box, cyl, sphere, torus, mat, srgb
sys.argv = argv

prop.JOIN = True


def paint(name, color, emission=0.0):
    return mat(name, srgb(color), emit=emission)


def office():
    oak, cream, teal = paint("oak", "a07958"), paint("ivory", "e2e2d6"), paint("teal", "285d5e")
    box((2.35, 1.0, .12), (0, 0, 1.02), oak)
    box((2.2, .14, .84), (0, .34, .52), teal)
    for x in (-1.06, 1.06):
        box((.18, .85, .94), (x, 0, .49), teal)
    box((.59, .1, .38), (.58, -.18, 1.35), cream, rot=(.08, 0, 0))
    box((.1, .12, .28), (.58, -.18, 1.14), teal)
    for z in (1.1, 1.13, 1.16):
        box((.34, .25, .02), (-.55, .15, z), cream, rot=(0, 0, z))


def lecture():
    oak, blue = paint("maple", "d8ae68"), paint("blue steel", "234b6d")
    box((2.65, .54, .1), (0, .14, .92), oak)
    box((2.5, .10, .52), (0, .35, .59), oak)
    for x in (-1.16, 1.16):
        for y in (-.33, .34):
            cyl(.037, .91, (x, y, .455), blue, verts=12)
    for x in (-.65, .65):
        box((.54, .40, .10), (x, -.32, .56), blue)
        box((.53, .08, .46), (x, -.54, .77), blue)


def mall():
    shell, glass, apricot = paint("shell", "f1e4d7"), paint("glass", "253d50"), paint("apricot", "ec875b")
    box((2.3, 1.15, .18), (0, 0, .09), shell)
    box((2.3, .93, 1.5), (0, 0, .93), glass)
    box((2.4, 1.17, .17), (0, 0, 1.76), apricot)
    for x in (-1.1, 0, 1.1):
        box((.08, 1.11, 1.68), (x, 0, .9), shell)
    for z in (.53, 1.16):
        box((2.25, .83, .055), (0, 0, z), shell)
        for x in (-.78, -.26, .26, .78):
            box((.29, .31, .22), (x, -.34, z + .12), apricot if x > 0 else shell)


def pc():
    case, blue = paint("case", "202535"), paint("blue LED", "49d0ec", .7)
    box((2.2, .91, .10), (0, 0, .81), case)
    for x in (-.96, .96):
        box((.14, .86, .77), (x, 0, .41), case)
    for x in (-.51, .51):
        box((.81, .1, .47), (x, -.07, 1.17), case)
        box((.70, .018, .37), (x, -.127, 1.18), blue)
        box((.14, .18, .28), (x, -.02, .99), case)
        box((.5, .21, .045), (x, -.29, .89), case)
        for dx in (-.12, 0, .12):
            box((.07, .10, .015), (x + dx, -.30, .916), blue)


def court():
    grey, white, orange = paint("steel", "2d4256"), paint("backboard", "f1f0e8"), paint("rim", "e45d34")
    cyl(.073, 3.48, (0, .54, 1.74), grey, verts=12)
    box((1.7, .13, 1.0), (0, .19, 3.03), white)
    box((.60, .03, .38), (0, .11, 2.92), orange)
    torus(.28, .035, (0, -.18, 2.73), orange)


def slot():
    shell, gold, screen = paint("cabinet", "392151"), paint("gold", "edba4b", .16), paint("screen", "e4d0ff", .65)
    box((1.24, .87, .4), (0, 0, .2), gold)
    box((1.2, .72, 1.55), (0, .035, 1.08), shell)
    box((1.02, .08, .49), (0, -.36, 1.29), gold)
    for x in (-.31, 0, .31):
        box((.23, .06, .3), (x, -.41, 1.29), screen)
    box((1.18, .87, .26), (0, 0, 1.93), gold)
    cyl(.04, .42, (.68, -.05, 1.14), gold, verts=12, rot=(.42, 0, 0))
    sphere(.10, (.68, -.13, 1.38), screen)


def bar():
    wood, bronze, teal = paint("walnut", "54332b"), paint("bronze", "be8553"), paint("bottle turquoise", "53d2c7")
    box((2.6, .8, .97), (0, 0, .485), wood)
    box((2.76, .92, .11), (0, 0, 1.02), bronze)
    for x in (-1.0, -.6, .6, 1.0):
        box((.25, .036, .73), (x, -.41, .47), bronze)
        cyl(.075, .27, (x, .22, 1.21), teal, verts=12)
        cyl(.032, .1, (x, .22, 1.39), bronze, verts=12)


def speaker():
    black, trim, cone = paint("cabinet", "232635"), paint("edge", "556776"), paint("speaker", "151823")
    for z in (.44, 1.28, 2.04):
        box((.85, .65, .79), (0, 0, z), black)
        cyl(.26, .08, (0, -.345, z), trim, verts=20, rot=(pi / 2, 0, 0))
        cyl(.21, .05, (0, -.39, z), cone, verts=20, rot=(pi / 2, 0, 0))


def vaka():
    mint, black, orange = paint("mint body", "67cbb1"), paint("mouthpiece", "24313b"), paint("charge", "ff914a", 1.2)
    box((1.02, .56, 1.75), (0, 0, .875), mint, .22)
    box((.70, .42, .38), (0, .04, 1.84), black, .11)
    box((.60, .036, .27), (0, -.29, .61), black, .01)
    for x in (-.18, 0, .18):
        box((.079, .046, .145), (x, -.31, .61), orange)


def cloud():
    white, blue = paint("cloud", "fbf5e9"), paint("lower cloud", "b8d4eb")
    for x, y, z, radius in [(-.95, .18, .30, .75), (.87, -.17, .32, .75), (0, .13, .48, .97), (0, -.53, .27, .72)]:
        sphere(radius, (x, y, z), white, (1.2, .84, .53))
    sphere(1.28, (0, 0, .16), blue, (1.35, .81, .35))


def angel_wings():
    ivory, gold = paint("feather", "fff5df"), paint("edge", "e8ba58", .18)
    for side in (-1, 1):
        for i in range(5):
            x = side * (.37 + i * .145)
            feather = sphere(.27, (x, .19 + i * .06, .21 + i * .115), ivory, (.57, .29, 1.60))
            feather.rotation_euler.y = side * (.35 + i * .075)
        wing_base = sphere(.29, (side * .32, .16, .38), gold, (.77, .35, .46))
        wing_base.rotation_euler.y = side * .45


def angel_halo():
    torus(.19, .022, (0, 0, 0), paint("halo gold", "f8cb68", .45))


def pointer():
    handle, wood = paint("grip", "314e60"), paint("wood", "bf8b54")
    cyl(.045, .23, (0, 0, .115), handle, verts=12)
    cyl(.021, .72, (0, 0, .55), wood, verts=12, r2=.008)


def nunchaku():
    handles, link = paint("handles", "624436"), paint("link", "b9d0d9")
    for x, z in [(0, .18), (.15, .33)]:
        cyl(.047, .36, (x, 0, z), handles, verts=12)
        cyl(.051, .045, (x, 0, z + .16), link, verts=12)
    for x, z in [(.034, .39), (.077, .43), (.121, .47)]:
        torus(.029, .008, (x, 0, z), link, rot=(pi / 2, 0, 0))


def microphone():
    handle, grille = paint("handle", "202331"), paint("silver grille", "aebbc4")
    cyl(.038, .24, (0, 0, .12), handle, verts=16)
    sphere(.056, (0, 0, .26), grille, (1, 1, 1.17))
    torus(.053, .007, (0, 0, .26), handle)


selected = set(sys.argv[sys.argv.index("--") + 1:]) if "--" in sys.argv else set()
for build in (office, lecture, mall, pc, court, slot, bar, speaker, vaka, cloud, angel_wings, angel_halo):
    if selected and build.__name__ not in selected:
        continue
    prop.reset()
    build()
    prop.export(build.__name__)

prop.OUT = str(model_dir / "items")
for build in (pointer, nunchaku, microphone):
    if selected and build.__name__ not in selected:
        continue
    prop.reset()
    build()
    prop.export(build.__name__)
