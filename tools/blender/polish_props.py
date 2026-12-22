"""Generate low-poly scenery and wearable props for Toma."""
from math import pi, sin, cos
from pathlib import Path
import sys

directory = Path(__file__).resolve().parents[2] / "assets/models/scenery"
arguments = sys.argv[:]
sys.argv = [__file__, str(directory)]
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from apartment_props import box, cyl, sphere, mat, srgb, torus
import apartment_props

sys.argv = arguments
apartment_props.JOIN = True


def paint(name, color, emission=0.0):
    return mat(name, srgb(color), emit=emission)


def planter():
    clay = paint("porcelain", "ded5c1")
    earth = paint("soil", "45382c")
    light = paint("leaf green", "63a56c")
    dark = paint("leaf shade", "327557")
    cyl(.31, .45, (0, 0, .225), clay, verts=14, r2=.37)
    cyl(.335, .025, (0, 0, .455), earth, verts=14)
    for i in range(6):
        angle = i * pi / 3
        leaf = sphere(.34, (cos(angle) * .20, sin(angle) * .20, .80 + (i % 2) * .11),
                      light if i % 2 else dark, (.43, .18, 1.15))
        leaf.rotation_euler.y = .70
        leaf.rotation_euler.z = angle


def bench():
    light = paint("wood", "b27644")
    metal = paint("painted steel", "293e55")
    for i in range(4):
        box((2.56, .13, .075), (0, -.29 + .15 * i, .48), light)
    for i in range(3):
        box((2.56, .07, .13), (0, .29, .70 + .15 * i), light)
    for x in (-.96, .96):
        box((.1, .70, .08), (x, -.06, .41), metal)
        box((.1, .11, .38), (x, -.26, .19), metal)
        box((.1, .11, .95), (x, .29, .49), metal)


def chair_booth():
    fabric = paint("plum fabric", "6b335c")
    trim = paint("brass", "c28b53")
    black = paint("rubber base", "322534")
    box((2.5, .77, .20), (0, 0, .10), black, .045)
    box((2.5, .78, .31), (0, 0, .32), fabric, .075)
    box((2.55, .24, 1.05), (0, .33, .75), fabric, .09)
    for x in (-.89, -.29, .29, .89):
        box((.04, .012, .47), (x, .202, .86), trim, .005)


def filing_cabinet():
    shell = paint("enamel", "648993")
    pale = paint("drawer fronts", "b7cbd0")
    metal = paint("handles", "293c50")
    box((.92, .57, 1.4), (0, 0, .7), shell, .035)
    for row in range(3):
        z = .31 + row * .43
        box((.84, .06, .39), (0, -.30, z), pale, .015)
        box((.27, .075, .043), (0, -.36, z + .079), metal, .02)


def spruce():
    bark = paint("bark", "625044")
    light = paint("spruce tips", "376449")
    dark = paint("spruce needles", "26483d")
    cyl(.14, 1.0, (0, 0, .50), bark, verts=7)
    for i, (base, radius, height) in enumerate(((.65, 1.22, 1.65), (1.35, .93, 1.5), (2.05, .66, 1.42))):
        cone = cyl(radius, height, (0, 0, base + height / 2), dark if i < 2 else light,
                   verts=9, bevel=0.0, r2=.07)
        cone.rotation_euler.z = i * .27


def monitor_headset():
    dark = paint("headband", "19213c")
    teal = paint("indicator", "4bd1cc", .45)
    torus(.138, .020, (0, 0, .044), dark, rot=(pi / 2, 0, 0))
    for side in (-1, 1):
        x = side * .14
        cyl(.064, .065, (x, 0, 0), dark, verts=16, rot=(0, pi / 2, 0))
        cyl(.036, .068, (x + side * .009, 0, 0), teal, verts=16, rot=(0, pi / 2, 0))


def bartender_apron():
    linen = paint("canvas", "725351")
    cream = paint("canvas stitching", "c5a28d")
    box((.33, .034, .44), (0, -.155, -.115), linen, .028)
    box((.19, .019, .13), (0, -.179, -.24), cream, .021)
    box((.40, .037, .033), (0, -.155, .08), cream, .006)


for build in (planter, bench, chair_booth, filing_cabinet, spruce, monitor_headset, bartender_apron):
    apartment_props.reset()
    build()
    apartment_props.export(build.__name__)
