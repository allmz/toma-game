"""Build the stylized Almaz model for the Heaven finale."""
import sys
sys.dont_write_bytecode = True

from math import cos, pi, sin, tau
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
from apartment_props import mat, reset, sphere, srgb

OUT = Path(__file__).resolve().parents[2] / "assets/models/routes/almaz_god.glb"
reset()

ivory = mat("Ivory silk", srgb("fff3df"), .53)
linen = mat("Cream pleats", srgb("e9d7ba"), .62)
lining = mat("Midnight blue", srgb("192b4c"), .55)
gold = mat("Hammered gold", srgb("d5a04c"), .35, metal=.65)
light = mat("Sunlight", srgb("ffd997"), .35, emit=1.7)
mask = mat("Pale bronze", srgb("d3a275"), .50, metal=.12)
blue = mat("Star sapphire", srgb("91d9ff"), .3, emit=.75)


def mesh(name, vertices, faces, material):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(material)
    return obj


def cloth(name, rings, material, count=64, folds=9):
    vertices = []
    for z, x, y, rx, ry, depth in rings:
        for index in range(count):
            angle = tau * index / count
            ripple = depth * (cos(folds * angle + z * .7) + .27 * sin(2 * folds * angle))
            vertices.append((x + (rx + ripple) * cos(angle), y + (ry + ripple) * sin(angle),
                             z + ripple * .24 * sin(3 * angle)))
    faces = [(row * count + i, row * count + (i + 1) % count,
              (row + 1) * count + (i + 1) % count, (row + 1) * count + i)
             for row in range(len(rings) - 1) for i in range(count)]
    faces.extend([tuple(reversed(range(count))),
                  tuple(range((len(rings) - 1) * count, len(rings) * count))])
    obj = mesh(name, vertices, faces, material)
    for face in obj.data.polygons[:-2]:
        face.use_smooth = True
    return obj


def cord(name, points, width, material, closed=False):
    data = bpy.data.curves.new(name, 'CURVE')
    data.dimensions = '3D'
    data.bevel_depth = width
    data.bevel_resolution = 3
    data.use_fill_caps = True
    spline = data.splines.new('POLY')
    spline.points.add(len(points) - 1)
    for point, location in zip(spline.points, points):
        point.co = (*location, 1)
    spline.use_cyclic_u = closed
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(material)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.convert(target='MESH')
    return bpy.context.object


def ellipse(name, x, y, z, rx, rz, width, material):
    points = [(x + rx * cos(a * tau / 96), y, z + rz * sin(a * tau / 96)) for a in range(96)]
    return cord(name, points, width, material, True)


cloth("Pleated robe", [
    (.05, 0, 0, .79, .44, .086), (.22, 0, .00, .68, .41, .071),
    (.78, 0, 0, .49, .34, .050), (1.26, 0, .02, .37, .29, .033),
    (1.64, 0, 0, .46, .32, .026), (1.96, 0, -.01, .58, .32, .021),
    (2.12, 0, -.01, .46, .26, .014), (2.23, 0, -.02, .19, .18, .003),
], ivory)
cloth("Gold embroidered hem", [
    (.065, 0, 0, .796, .449, .086), (.13, 0, 0, .762, .44, .079),
    (.15, 0, 0, .749, .427, .078),
], gold)
cloth("Brocade collar", [(2.03, 0, -.03, .42, .29, .007),
                          (2.19, 0, -.04, .26, .22, .006),
                          (2.29, 0, -.04, .18, .17, .004)], gold)
cloth("Waist trim", [(1.22, 0, .02, .387, .306, .024),
                     (1.36, 0, .02, .41, .31, .026)], gold)
cloth("Veil and cowl", [(2.11, 0, -.12, .35, .26, .01),
                        (2.32, 0, -.16, .42, .30, .018),
                        (2.64, 0, -.16, .38, .29, .015),
                        (2.85, 0, -.14, .25, .19, .015),
                        (2.97, 0, -.16, .04, .05, .009)], lining)
cloth("Face", [(2.24, 0, .11, .10, .093, 0), (2.37, 0, .14, .186, .15, 0),
               (2.56, 0, .13, .204, .17, 0), (2.68, 0, .11, .177, .15, 0),
               (2.77, 0, .08, .08, .09, 0)], mask, folds=1)
sphere(.073, (0, .301, 2.49), mask, (.62, .66, 1.14))
for side in (-1, 1):
    cord("Closed collar edge", [
        (side * .33, .115, 2.14), (side * .30, .24, 2.38),
        (side * .29, .25, 2.61), (side * .19, .24, 2.81), (0, .20, 2.92),
    ], .021, gold)
    sphere(.056, (side * .094, .299, 2.54), light, (1.0, .25, .24))
    cloth("Bell sleeve", [(1.02, side * .88, .15, .188, .159, .018),
                         (1.19, side * .79, .06, .233, .18, .043),
                         (1.53, side * .67, -.03, .23, .20, .037),
                         (1.85, side * .54, -.045, .221, .22, .028),
                         (2.05, side * .47, -.052, .174, .17, .015)], linen, folds=6)
    cloth("Sleeve border", [(1.00, side * .89, .15, .184, .159, .017),
                            (1.08, side * .85, .127, .203, .169, .027)], gold, folds=6)
    hand = sphere(.114, (side * .93, .198, .969), mask, (.59, .86, 1.29))
    hand.rotation_euler.y = -side * .47
    cord("Stole", [(side * .28, .249, 2.12), (side * .198, .335, 1.90),
                   (side * .176, .340, 1.63), (side * .212, .327, 1.34),
                   (side * .260, .365, .88), (side * .355, .433, .22)], .045, gold)

ellipse("Medallion", 0, .354, 1.77, .142, .142, .026, gold)
sphere(.073, (0, .362, 1.77), blue, (1.07, .34, 1.07))
ellipse("Outer aureole", 0, -.49, 2.57, .89, .89, .024, light)
ellipse("Inner aureole", 0, -.49, 2.57, .77, .77, .009, gold)
for i in range(12):
    angle = tau * i / 12
    dx, dz = cos(angle), sin(angle)
    a, b = .916, (1.14 if i % 3 == 0 else 1.045)
    cord("Solar ray", [(a * dx, -.49, 2.57 + a * dz), (b * dx, -.49, 2.57 + b * dz)],
         .020 if i % 3 == 0 else .011, light)

bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB")
