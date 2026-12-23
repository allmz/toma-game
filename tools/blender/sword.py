"""Build Toma's in-game sword; glTF places the blade along local +Y."""
import sys
sys.dont_write_bytecode = True
from math import pi
from pathlib import Path

import bpy
sys.path.insert(0, str(Path(__file__).parent))
from apartment_props import box, cyl, mat, reset, sphere, srgb

OUT = Path(__file__).resolve().parents[2] / "assets/models/items/sword.glb"
reset()
steel = mat("Satin steel", srgb("a1b6c4"), .30, metal=.72)
edge = mat("Polished edges", srgb("e0eff7"), .22, metal=.82)
gold = mat("Brushed brass", srgb("cda567"), .32, metal=.72)
leather = mat("Ink blue leather", srgb("2e394a"), .63)
grip_band = mat("Leather seams", srgb("485264"), .58)
stone = mat("Smoky teal inlay", srgb("487c80"), .3)

cyl(.039, .174, (0, 0, .117), leather, verts=16)
for i in range(6):
    cyl(.0405, .006, (0, 0, .047+i*.027), grip_band, verts=16, bevel=.002)
sphere(.053, (0, 0, .03), gold, (.91, .80, .73))
box((.31, .077, .049), (0, 0, .214), gold, .014)
for side in (-1, 1):
    box((.079, .071, .045), (side*.129, 0, .218), gold, .013, rot=(0, side*pi/8, 0))
box((.122, .069, .055), (0, 0, .244), gold, .014)
sphere(.019, (0, -.04, .238), stone, (.97, .38, .97))

# diamond cross-section with a raised center ridge and swept point
vertices = []
for z, width, thickness in [( .242, .055, .017), (.294, .071, .018),
                            (.765, .056, .013), (.93, .036, .009), (1.036, .0005, .001)]:
    vertices.extend([(-width, 0, z), (0, -thickness, z),
                     (width, 0, z), (0, thickness, z)])
faces = [(i*4+j, i*4+(j+1)%4, (i+1)*4+(j+1)%4, (i+1)*4+j)
         for i in range(4) for j in range(4)]
faces += [(3, 2, 1, 0), (16, 17, 18, 19)]
data = bpy.data.meshes.new("Forged blade")
data.from_pydata(vertices, [], faces)
data.update()
blade = bpy.data.objects.new("Forged blade", data)
bpy.context.collection.objects.link(blade)
data.materials.append(steel)
data.materials.append(edge)
for poly in data.polygons:
    poly.material_index = int(poly.index % 4 in (1, 3))
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB")
