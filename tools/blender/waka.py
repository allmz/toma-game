"""Build and render the white WAKA soPro PA10000 for the game."""
import sys

sys.dont_write_bytecode = True
from math import pi
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from apartment_props import box, cyl, mat, reset, srgb

ROOT = Path(__file__).resolve().parents[2]
MODEL = ROOT / "assets/models/items/vaka.glb"
PREVIEW = Path(sys.argv[sys.argv.index("--") + 1]).resolve() if "--" in sys.argv else None

reset()
shell = mat("Pearl white shell", srgb("f4f5f7"), .28, coat=.25)
dark = mat("Graphite housing", srgb("202228"), .3)
black = mat("Glossy black mouthpiece", srgb("101216"), .23)
trim = mat("Graphite detail", srgb("454950"), .44)
blue = mat("Blue status indicators", srgb("344dff"), .28, emit=1.6)

box((.84, .596, 1.95), (0, 0, .975), dark, .075)
box((1.14, .30, 1.945), (0, .165, .975), shell, .12)
for side in (-1, 1):
    box((.255, .61, 1.94), (.458 * side, .002, .975), shell, .064)
box((.64, .087, 1.73), (0, -.296, .975), black, .045)
box((.575, .025, .88), (0, -.347, .72), dark, .025)
for index in range(-9, 10):
    x = index * .063
    bottom = max(-.39, (-.257 - x) / .54)
    top = min(.39, (.257 - x) / .54)
    if top - bottom < .03:
        continue
    center = (top + bottom) / 2
    box((.018, .009, (top - bottom) * 1.137), (x + center * .54, -.363, .72 + center),
        trim, .003, rot=(0, .495, 0))

cyl(.233, .019, (0, -.347, 1.48), trim, verts=40, rot=(pi / 2, 0, 0))
for side in (-1, 1):
    eye = cyl(.101, .021, (side * .089, -.362, 1.466), black, verts=24, rot=(pi / 2, 0, 0))
    eye.scale = (.60, 1.20, 1)
    eye.rotation_euler.y = side * .54
for side in (-1, 1):
    cyl(.026, .020, (side * .143, -.35, .22), blue, verts=16, rot=(pi / 2, 0, 0))

box((.64, .47, .14), (0, 0, 1.942), black, .06)
box((.49, .34, .30), (0, .015, 2.105), black, .056, rot=(.11, 0, 0))
box((.37, .12, .014), (0, 0, 2.261), dark, .006)


def mark(text, size, location, rotation, material):
    bpy.ops.object.text_add(location=location, rotation=rotation)
    obj = bpy.context.object
    obj.name = text
    obj.data.body = text
    obj.data.size = size
    obj.data.align_x = 'CENTER'
    obj.data.align_y = 'CENTER'
    obj.data.resolution_u = 5
    obj.data.materials.append(material)
    bpy.ops.object.convert(target='MESH')


front = (Matrix.Rotation(pi / 2, 4, 'X') @ Matrix.Rotation(-pi / 2, 4, 'Z')).to_euler()
back = (Matrix.Rotation(-pi / 2, 4, 'X') @ Matrix.Rotation(pi / 2, 4, 'Z')).to_euler()
mark("waka", .165, (-.468, -.309, 1.04), front, dark)
mark("10K", .093, (-.468, -.309, .704), front, trim)
mark("waka", .30, (.028, .319, 1.15), back, dark)

bpy.ops.export_scene.gltf(filepath=str(MODEL), export_format="GLB")

if PREVIEW:
    scene = bpy.context.scene
    floor = mat("Studio", srgb("344759"), .7)
    box((200, 200, .06), (0, 0, -.047), floor)
    scene.world = bpy.data.worlds.new("Studio environment")
    scene.world.color = (.26, .26, .26)

    def point_at(obj, position):
        obj.rotation_euler = (Vector(position) - obj.location).to_track_quat('-Z', 'Y').to_euler()

    for location, energy, size in [((-3, -4, 6), 440, 4),
                                    ((3, -1, 3), 190, 3),
                                    ((0, 3, 5), 400, 2)]:
        bpy.ops.object.light_add(type='AREA', location=location)
        light = bpy.context.object
        light.data.energy, light.data.shape, light.data.size = energy, 'DISK', size
        point_at(light, (0, 0, 1))

    bpy.ops.object.camera_add(location=(-3.4, -7.7, 3.0))
    camera = bpy.context.object
    camera.data.type = 'ORTHO'
    camera.data.ortho_scale = 3.02
    point_at(camera, (0, 0, 1.11))
    scene.camera = camera
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 900, 900
    scene.render.resolution_percentage = 100
    scene.render.filepath = str(PREVIEW)
    bpy.ops.render.render(write_still=True)
