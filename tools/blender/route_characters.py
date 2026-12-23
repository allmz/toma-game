"""Build the location-specific enemy character meshes and wardrobe props."""
import sys
from pathlib import Path

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from apartment_props import box, cyl, mat, reset, sphere, srgb

OUTPUT = Path(__file__).resolve().parents[2] / "assets/models/enemies"
PROFILES = {
    "courtyard_local": ("6a5143", "da9c50", "3d4b59", "be916f", "beanie", "bag"),
    "repair_worker": ("526c73", "e9a842", "2c3641", "9c6a4e", "helmet", "vest"),
    "loan_clerk": ("75465b", "e3b67b", "33283b", "bd8a69", "glasses", "tie"),
    "campus_student": ("385f89", "efe4ca", "465272", "be916f", "hair", "bag"),
    "mall_guard": ("314956", "4ed6c3", "26353c", "b89574", "cap", "vest"),
    "club_player": ("523a76", "a7f07d", "2d213f", "89674e", "headset", "hood"),
    "court_referee": ("eae9df", "222b33", "434a55", "ce9e70", "cap", "stripes"),
    "casino_host": ("69334e", "f9ca63", "2d213a", "a97962", "visor", "tie"),
    "karaoke_guest": ("883f63", "f2b86b", "484267", "b47d66", "glasses", "jacket"),
    "stage_crew": ("273b52", "ec8a4e", "202d44", "a47859", "headset", "vest"),
    "consultant": ("995b82", "ffdb9c", "59304d", "d6a984", "hair", "jacket"),
    "cyber_champion": ("594291", "40e3cc", "2d294c", "bd906e", "headset", "hood"),
    "bartender": ("324a47", "efd199", "2b3640", "99765d", "hair", "apron"),
}


def color(name, value, rough=.58, glow=0.0):
    return mat(name, srgb(value), rough, emit=glow)


def group(name, at):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = at
    bpy.context.view_layer.update()
    return obj


def parent(obj, anchor):
    obj.parent = anchor
    obj.matrix_parent_inverse = anchor.matrix_world.inverted()
    return obj


def export(name):
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT / (name + ".glb")), export_format="GLB")


def person(name, profile):
    reset()
    fabric, accent, lower, skin, cap, uniform = profile
    shirt = color("Jacket fabric", fabric)
    trim = color("Trim and details", accent)
    pants = color("Trousers", lower)
    face = color("Skin", skin)
    dark = color("Hair and boot leather", "25202a")
    ivory = color("Shirt collar", "efe8d7")
    for side, suffix in [(-1, "Left"), (1, "Right")]:
        x = side * .118
        leg = group("Leg" + suffix, (x, 0, .82))
        parent(box((.18, .23, .63), (x, 0, .48), pants, .044), leg)
        parent(box((.19, .34, .14), (x, -.053, .12), dark, .045), leg)
        x = side * .28
        arm = group("Arm" + suffix, (x, .005, 1.31))
        parent(box((.145, .185, .43), (x, 0, 1.09), shirt, .044), arm)
        parent(cyl(.072, .08, (x, 0, .905), trim, verts=12, bevel=.007), arm)
        parent(sphere(.074, (x, -.035, .835), face, (.83, .87, 1.1)), arm)
    box((.42, .25, .43), (0, 0, 1.135), shirt, .072)
    box((.35, .255, .08), (0, 0, .89), dark, .026)
    cyl(.075, .13, (0, 0, 1.40), face, verts=14)
    sphere(.17, (0, -.004, 1.58), face, (.89, .83, 1.03))
    sphere(.046, (0, -.145, 1.58), face, (.69, .9, 1))
    for x in [-.056, .056]:
        box((.035, .017, .019), (x, -.137, 1.612), dark, .004)
    if uniform == "tie":
        box((.18, .028, .13), (0, -.126, 1.29), ivory, .014)
        box((.045, .037, .26), (0, -.151, 1.18), trim, .009)
        box((.12, .052, .12), (-.115, -.136, 1.12), pants, .018)
    elif uniform == "vest":
        box((.355, .066, .31), (0, -.133, 1.137), dark, .055)
        for x in [-.102, .102]:
            box((.045, .021, .27), (x, -.176, 1.156), trim, .007)
        box((.22, .03, .055), (0, -.175, 1.19), ivory, .010)
    elif uniform == "bag":
        box((.36, .19, .40), (0, .20, 1.155), trim, .065)
        for x in [-.14, .14]:
            box((.05, .044, .37), (x, -.125, 1.159), dark, .018)
    elif uniform == "hood":
        sphere(.185, (0, .035, 1.55), dark, (1.02, .91, 1.13))
        box((.064, .032, .36), (0, -.139, 1.105), trim, .008)
    elif uniform == "stripes":
        for x in [-.12, 0, .12]:
            box((.044, .027, .32), (x, -.133, 1.14), trim, .008)
        box((.10, .105, .12), (.24, -.105, .89), trim, .025)
    elif uniform == "apron":
        box((.32, .035, .65), (0, -.13, 1.042), ivory, .026)
        box((.22, .041, .14), (0, -.152, .97), trim, .018)
    else:
        for side in [-1, 1]:
            box((.075, .038, .245), (side*.072, -.13, 1.19), trim, .019,
                rot=(0, side*.24, 0))
    if cap in ("beanie", "helmet", "cap"):
        sphere(.164, (0, 0, 1.688), trim, (1.03, .88, .50 if cap == "cap" else .64))
        if cap in ("cap", "helmet"):
            box((.30, .22, .037), (0, -.071, 1.659), shirt, .019)
        if cap == "helmet":
            box((.11, .07, .051), (0, -.129, 1.705), ivory, .012)
    else:
        sphere(.158, (0, .033, 1.683), dark, (1.0, .89, .58))
    if cap == "visor":
        box((.32, .085, .062), (0, -.111, 1.641), trim, .023)
    if cap == "headset":
        for x in [-.158, .158]:
            sphere(.074, (x, -.008, 1.61), trim, (.62, .98, 1.05))
        box((.07, .09, .026), (.101, -.136, 1.545), trim, .011)
    if cap == "glasses":
        for x in [-.066, .066]:
            box((.112, .026, .052), (x, -.138, 1.614), dark, .011)
            box((.084, .012, .036), (x, -.152, 1.614), trim, .009)
    export(name)


def spirit(name, arch=False, sky=False):
    reset()
    base = color("Ceramic armor" if sky else "Smoke basalt", "e6dfcf" if sky else "293a53")
    trim = color("Rim gold" if sky else "Aqua embers", "f9bd65" if sky else "68e3d5", glow=.42)
    dark = color("Face mask", "404053" if sky else "142331")
    orb = color("Core light", "f9e9aa" if sky else "85effa", glow=1.45)
    sphere(.34, (0, 0, .90), base, (1.10, .70, 1.75))
    sphere(.20, (0, 0, 1.55), base, (1.0, .9, 1.15))
    box((.26, .09, .15), (0, -.15, 1.58), dark, .036)
    for x in (-.072, .072):
        box((.065, .03, .027), (x, -.206, 1.605), orb, .009)
    sphere(.094, (0, -.245, 1.10), orb, (1.0, .39, 1.0))
    for side, suffix in [(-1, "Left"), (1, "Right")]:
        anchor = group("Arm" + suffix, (side*.32, 0, 1.26))
        parent(sphere(.22, (side*.44, .0, 1.09), trim, (.56, .64, 1.38)), anchor)
        for i in range(4):
            feather = sphere(.32, (side*(.34 + .10*i), .16, 1.38 - i*.17), base if i%2 else trim,
                             (.43, .29, 1.4))
            feather.rotation_euler.y = side * (.55 + i*.13)
    if sky:
        bpy.ops.mesh.primitive_torus_add(location=(0, .08, 1.9 if arch else 1.82),
                                        major_segments=32, minor_segments=8,
                                        major_radius=.37 if arch else .27,
                                        minor_radius=.025)
        bpy.context.object.data.materials.append(orb)
    export(name)


def accessory(name, tone, style):
    reset()
    trim = color("Colored costume trim", tone, .45)
    metal = color("Stage gold", "ecc479", .4)
    dark = color("Black enamel", "263046", .52)
    if style == "bow":
        for side in [-1, 1]:
            box((.13, .065, .090), (side*.064, -.020, .064), trim, .017,
                rot=(0, side*.27, 0))
        box((.07, .072, .070), (0, -.027, .06), metal, .014)
    elif style == "band":
        cyl(.104, .065, (0, 0, .036), trim, verts=24, bevel=.009)
        box((.23, .035, .031), (0, -.034, .066), metal, .006)
    else:
        for side in [-1, 1]:
            box((.24, .065, .145), (side*.12, -.037, .049), trim, .029,
                rot=(0, side*.28, 0))
        sphere(.056, (0, -.085, .059), metal, (1, .55, 1))
        box((.034, .044, .165), (0, -.071, -.045), dark, .012)
    export(name)


OUTPUT.mkdir(parents=True, exist_ok=True)
for key, values in PROFILES.items():
    person(key, values)
spirit("mountain_shade")
spirit("sky_sentinel", sky=True)
spirit("sky_archangel", arch=True, sky=True)
accessory("symbat_badge", "46c9d6", "bow")
accessory("aruzhan_band", "ef7255", "band")
accessory("amina_stage_trim", "80d1de", "collar")
