"""Генератор мебели для уровня «Квартира» (Blender, запускать: python3 apartment_props.py [out_dir]).
Каждый предмет строится в размер игровой коллизии (ширина X, глубина Y, высота Z в Blender),
низ на z=0, центр по XY. Экспорт: <out_dir>/<name>.glb (Y-up для Godot)."""
import bpy, math, sys, os
from mathutils import Vector

OUT = sys.argv[1] if len(sys.argv) > 1 else "/home/claude/toma-game/assets/models/apartment"
PREVIEW = os.environ.get("PREVIEW")
os.makedirs(OUT, exist_ok=True)

MATS = {}
def mat(name, color, rough=0.6, metal=0.0, sheen=0.0, emit=0.0, coat=0.0):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if sheen: b.inputs["Sheen Weight"].default_value = sheen
    if coat: b.inputs["Coat Weight"].default_value = coat
    if emit:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = emit
    MATS[name] = m
    return m

def srgb(h):
    h = h.lstrip("#"); c = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)

WOOD = lambda: mat("wood_walnut", srgb("5a3a24"), 0.42, coat=0.3)
WOOD_L = lambda: mat("wood_oak", srgb("b98a5a"), 0.5, coat=0.2)
WHITE = lambda: mat("white_paint", srgb("f2efe9"), 0.35)
CERAMIC = lambda: mat("ceramic", srgb("fbfbf8"), 0.08, coat=0.6)
CHROME = lambda: mat("chrome", srgb("d8dadf"), 0.12, metal=1.0)
BLACK = lambda: mat("black_matte", srgb("1c1c1f"), 0.5)
GLASS = lambda: mat("glass_blue", srgb("a8d4ff"), 0.05, coat=1.0)
FABRIC_PINK = lambda: mat("fabric_pink", srgb("e07a98"), 0.9, sheen=0.8)
FABRIC_WHITE = lambda: mat("fabric_white", srgb("f4f1ee"), 0.85, sheen=0.6)
FABRIC_GREY = lambda: mat("fabric_grey", srgb("8f8a92"), 0.9, sheen=0.6)
STEEL = lambda: mat("steel", srgb("b9bcc2"), 0.3, metal=0.9)
GREEN = lambda: mat("plant_green", srgb("3f8f4a"), 0.6, sheen=0.3)
TERRACOTTA = lambda: mat("terracotta", srgb("c0663f"), 0.7)
SCREEN = lambda: mat("screen", srgb("10131a"), 0.15, coat=1.0)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()

def finish(o, m, bevel=0.0, segs=3, sub=0, smooth=True):
    if bevel > 0:
        b = o.modifiers.new("bevel", "BEVEL"); b.width = bevel; b.segments = segs
        b.limit_method = 'ANGLE'
    if sub:
        s = o.modifiers.new("sub", "SUBSURF"); s.levels = sub; s.render_levels = sub
    if m:
        o.data.materials.append(m)
    if smooth:
        for p in o.data.polygons: p.use_smooth = True
    return o

def box(size, loc, m, bevel=0.02, segs=3, sub=0, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    o = bpy.context.object
    o.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, m, bevel, segs, sub)

def cyl(r, h, loc, m, verts=32, rot=(0, 0, 0), bevel=0.01, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=h, location=loc, rotation=rot, vertices=verts)
    else:
        bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=h, location=loc, rotation=rot, vertices=verts)
    return finish(bpy.context.object, m, bevel, 2)

def sphere(r, loc, m, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=32, ring_count=16)
    o = bpy.context.object; o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, m)

def torus(R, r, loc, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot, major_segments=48, minor_segments=12)
    return finish(bpy.context.object, m)

def cushion(size, loc, m, puff=0.3, rot=(0, 0, 0)):
    o = box(size, loc, m, bevel=min(size) * 0.25, segs=3, sub=2, rot=rot)
    c = o.modifiers.new("puff", "CAST"); c.factor = puff; c.cast_type = 'SPHERE'
    return o

JOIN = False          # склеивать все меши в один объект (меньше узлов и отрисовок в Godot)
KEEP_SEPARATE = ("cloth_",)


def join_meshes():
    objs = [o for o in bpy.data.objects if o.type == 'MESH' and not o.name.startswith(KEEP_SEPARATE)]
    if len(objs) < 2:
        return
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.convert(target='MESH')     # применить фаски/сабдив до склейки
    bpy.ops.object.join()


def export(name):
    if JOIN:
        join_meshes()
    for o in bpy.data.objects:
        o.select_set(o.type == 'MESH')
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_apply=True, export_yup=True)
    if PREVIEW:
        render_preview(name)
    print("exported", path)

def render_preview(name):
    sc = bpy.context.scene
    objs = [o for o in bpy.data.objects if o.type == 'MESH']
    mn = Vector((1e9, 1e9, 1e9)); mx = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
    ctr = (mn + mx) / 2; size = (mx - mn).length
    bpy.ops.object.camera_add(location=ctr + Vector((0.9, -1.1, 0.7)) * size * 0.95)
    cam = bpy.context.object; sc.camera = cam
    cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler()
    bpy.ops.object.light_add(type='AREA', location=ctr + Vector((1, -1, 1.5)) * size)
    L = bpy.context.object; L.data.energy = 400 * size * size; L.data.size = size
    L.rotation_euler = (ctr - L.location).to_track_quat('-Z', 'Y').to_euler()
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.85, 0.82, 0.86, 1)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.7
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.device = 'CPU'
    sc.render.resolution_x = 480; sc.render.resolution_y = 360
    sc.view_settings.view_transform = 'AgX'
    sc.render.filepath = os.path.join(PREVIEW, name + ".png")
    bpy.ops.render.render(write_still=True)

# ====================================================================== предметы
# Размеры в метрах — как игровые коллизии в level_01_apartment.gd

def wardrobe(W=1.8, D=3.0, H=4.5):   # стоит спиной к стене -X, фасад смотрит в +X
    reset()
    box((W, D, H - 0.17), (0, 0, (H - 0.17) / 2 + 0.15), WOOD(), 0.03)
    box((W * 0.9, D * 0.96, 0.15), (0, 0, 0.075), BLACK(), 0.01)
    for i, y in enumerate((-D * 0.25, D * 0.25)):      # две двери
        box((0.04, D * 0.48, H * 0.92), (W / 2 + 0.02, y, H * 0.5 + 0.05), WOOD_L(), 0.015)
        cyl(0.025, 0.5, (W / 2 + 0.08, y + (0.08 if i == 0 else -0.08) * (1 if i == 0 else 1) * (1 if i else -1) * -1, H * 0.52), CHROME())
    box((W * 1.04, D * 1.04, 0.1), (0, 0, H + 0.03), WOOD(), 0.03)
    export("wardrobe")

def desk(W=3.0, D=1.6, H=1.0):
    reset()
    box((W, D, 0.08), (0, 0, H - 0.04), WOOD_L(), 0.02)
    for x in (-W / 2 + 0.1, W / 2 - 0.1):
        for y in (-D / 2 + 0.1, D / 2 - 0.1):
            box((0.08, 0.08, H - 0.08), (x, y, (H - 0.08) / 2), BLACK(), 0.01)
    box((0.9, D * 0.9, 0.5), (W / 2 - 0.55, 0, H - 0.33), WHITE(), 0.02)   # тумба с ящиками
    for z in (H - 0.2, H - 0.45):
        box((0.3, 0.03, 0.03), (W / 2 - 0.55, -D * 0.45 - 0.02, z), CHROME(), 0.005)
    # ноутбук
    box((0.7, 0.5, 0.03), (-0.4, 0, H + 0.015), STEEL(), 0.01)
    box((0.7, 0.03, 0.45), (-0.4, 0.25, H + 0.24), STEEL(), 0.01, rot=(math.radians(-12), 0, 0))
    box((0.64, 0.01, 0.39), (-0.4, 0.23, H + 0.24), SCREEN(), 0.005, rot=(math.radians(-12), 0, 0))
    # лампа
    cyl(0.12, 0.03, (W / 2 - 0.3, 0.3, H + 0.015), BLACK())
    cyl(0.015, 0.5, (W / 2 - 0.3, 0.3, H + 0.27), BLACK())
    cyl(0.16, 0.18, (W / 2 - 0.3, 0.2, H + 0.5), mat("lamp", srgb("ffe6b0"), 0.5, emit=2.0), r2=0.08, rot=(math.radians(-30), 0, 0))
    export("desk")

def shelf(W=1.4, D=2.4, H=0.3):
    reset()
    box((W, D, H * 0.4), (0, 0, H * 0.2), WOOD_L(), 0.015)
    for i in range(5):   # книги
        h = 0.35 + (i % 3) * 0.08
        col = [srgb("c0392b"), srgb("2e86de"), srgb("f6b93b"), srgb("78e08f"), srgb("8e44ad")][i]
        box((0.5, 0.1, h), (0.1, -D / 2 + 0.3 + i * 0.13, H * 0.4 + h / 2), mat(f"book{i}", col, 0.6), 0.01)
    sphere(0.15, (0.1, D / 2 - 0.4, H * 0.4 + 0.15), mat("ball", srgb("ff9ff3"), 0.3, coat=0.5))
    export("shelf")

def nightstand(W=1.2, D=1.0, H=1.0):
    reset()
    box((W, D, H), (0, 0, H / 2), WOOD(), 0.03)
    box((W * 0.9, 0.03, H * 0.35), (0, -D / 2 - 0.01, H * 0.7), WOOD_L(), 0.01)
    cyl(0.04, 0.03, (0, -D / 2 - 0.04, H * 0.7), CHROME(), rot=(math.radians(90), 0, 0))
    # ночник
    cyl(0.1, 0.3, (-W * 0.25, 0.1, H + 0.15), CERAMIC(), r2=0.07)
    cyl(0.2, 0.25, (-W * 0.25, 0.1, H + 0.42), mat("shade", srgb("ffd8a8"), 0.7, emit=1.5), r2=0.13)
    export("nightstand")

def bed_parts(W=4.2, L=6.2):
    """Кровать-босс по частям: каркас, матрас, одеяло, подушки, изголовье (в осях Godot: длина по Z)."""
    reset()
    box((W, L, 0.8), (0, 0, 0.4), WOOD(), 0.06)
    for x in (-W / 2 + 0.2, W / 2 - 0.2):
        for y in (-L / 2 + 0.2, L / 2 - 0.2):
            cyl(0.12, 0.1, (x, y, 0.0), BLACK())
    export("bed_frame")
    reset()
    box((W - 0.2, L - 0.2, 0.5), (0, 0, 0.25), FABRIC_WHITE(), 0.18, 4, 1)
    export("bed_mattress")
    reset()
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=60, y_subdivisions=50, size=1, location=(0, 0, 0))
    o = bpy.context.object; o.scale = (W + 0.6, L * 0.6, 1); bpy.ops.object.transform_apply(scale=True)
    half = W / 2 - 0.05
    for v in o.data.vertices:
        x, y = v.co.x, v.co.y
        if abs(x) > half:
            v.co.z -= (abs(x) - half) * 1.8
            v.co.x = math.copysign(half + (abs(x) - half) * 0.15, x)
        v.co.z += 0.04 * math.sin(y * 5 + x * 1.5) + 0.025 * math.sin(x * 7)
    s = o.modifiers.new("t", "SOLIDIFY"); s.thickness = 0.12
    finish(o, FABRIC_PINK(), 0, 0, 1)
    export("bed_blanket")
    reset()
    cushion((1.5, 0.9, 0.35), (0, 0, 0.175), FABRIC_WHITE(), 0.35)
    export("bed_pillow")
    reset()
    box((W + 0.2, 0.35, 3.0), (0, 0, 1.5), WOOD(), 0.08)
    cushion((W - 0.3, 0.2, 1.6), (0, 0.2, 1.9), FABRIC_GREY(), 0.15)   # мягкая панель
    export("bed_headboard")

def shoe_rack(W=2.0, D=1.2, H=1.0):
    reset()
    box((W, D, H), (0, 0, H / 2), WHITE(), 0.03)
    for i in range(3):
        box((0.35, 0.22, 0.14), (-0.6 + i * 0.55, 0, H + 0.07), mat(f"shoe{i}", [srgb("f5f5f5"), srgb("222222"), srgb("e17055")][i], 0.6), 0.05, 2, 1)
    export("shoe_rack")

def bathtub(W=4.0, D=2.0, H=1.2):
    reset()
    o = box((W, D, H), (0, 0, H / 2), CERAMIC(), 0.25, 4)
    inner = box((W - 0.35, D - 0.35, H), (0, 0, H / 2 + 0.2), CERAMIC(), 0.2, 4)
    bm = o.modifiers.new("cut", "BOOLEAN"); bm.object = inner; bm.operation = 'DIFFERENCE'
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier="cut")
    bpy.data.objects.remove(inner)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
    box((W - 0.45, D - 0.45, 0.05), (0, 0, H * 0.7), mat("water", srgb("9fd8ff"), 0.25), 0.02)
    cyl(0.04, 0.4, (W / 2 - 0.25, 0, H + 0.2), CHROME())
    torus(0.12, 0.03, (W / 2 - 0.37, 0, H + 0.4), CHROME(), rot=(math.radians(90), 0, 0))
    sphere(0.14, (-0.6, 0.1, H * 0.55 + 0.12), mat("duck", srgb("ffd32a"), 0.3, coat=0.5))   # уточка
    export("bathtub")

def washing_machine(W=1.4, D=1.0, H=1.0):
    reset()
    box((W, D, H), (0, 0, H / 2), WHITE(), 0.06)
    torus(0.32, 0.05, (0, -D / 2 - 0.01, H * 0.45), CHROME(), rot=(math.radians(90), 0, 0))
    cyl(0.3, 0.02, (0, -D / 2 - 0.005, H * 0.45), mat("door_glass", srgb("4a6d8c"), 0.05, coat=1.0), rot=(math.radians(90), 0, 0))
    box((W * 0.9, 0.02, 0.15), (0, -D / 2 - 0.01, H - 0.12), STEEL(), 0.01)
    export("washing_machine")

def sink(W=1.4, D=1.0, H=2.0):
    reset()
    box((W, D, H * 0.45), (0, 0, H * 0.225), WHITE(), 0.03)                   # тумба
    box((W * 1.02, D * 1.02, 0.12), (0, 0, H * 0.45 + 0.06), CERAMIC(), 0.05)
    cyl(0.35, 0.12, (0, -0.05, H * 0.45 + 0.1), CERAMIC(), r2=0.28)
    cyl(0.03, 0.3, (0, D * 0.3, H * 0.45 + 0.27), CHROME())
    box((0.05, 0.2, 0.04), (0, D * 0.2, H * 0.45 + 0.42), CHROME(), 0.01)
    box((W * 0.9, 0.05, H * 0.45), (0, D / 2 - 0.03, H * 0.77), mat("mirror", srgb("dfe8ef"), 0.02, metal=1.0), 0.03)
    export("sink")

def bath_cabinet(W=0.9, D=1.6, H=1.6):
    reset()
    box((W, D, H), (0, 0, H / 2), WHITE(), 0.03)
    box((0.03, D * 0.95, H * 0.95), (-W / 2 - 0.015, 0, H / 2), mat("mirror", srgb("dfe8ef"), 0.02, metal=1.0), 0.01)
    export("bath_cabinet")

def bath_shelf(W=0.8, D=1.6, H=0.3):
    reset()
    box((W, D, H * 0.4), (0, 0, H * 0.2), WHITE(), 0.02)
    for i, c in enumerate(("6c5ce7", "00b894", "fd79a8")):
        cyl(0.08, 0.35, (0, -0.5 + i * 0.45, H * 0.4 + 0.175), mat(f"bottle{i}", srgb(c), 0.2, coat=0.6))
    export("bath_shelf")

def kitchen_table(W=5.0, D=3.0, H=1.1):
    reset()
    box((W, D, 0.12), (0, 0, H - 0.06), WOOD_L(), 0.04)
    for x in (-W / 2 + 0.3, W / 2 - 0.3):
        for y in (-D / 2 + 0.3, D / 2 - 0.3):
            cyl(0.07, H - 0.12, (x, y, (H - 0.12) / 2), WOOD(), r2=0.05)
    cyl(0.5, 0.15, (0, 0, H + 0.08), CERAMIC(), r2=0.6)   # тарелка
    for i in range(3):
        sphere(0.16, (-0.15 + i * 0.16, 0.05 * (i - 1), H + 0.25), mat(f"fruit{i}", [srgb("ff6b6b"), srgb("feca57"), srgb("1dd1a1")][i], 0.4))
    export("kitchen_table")

def chair(W=1.0, D=1.0, H=0.7):
    reset()
    cushion((W, D, 0.15), (0, 0, H - 0.075), FABRIC_GREY(), 0.15)
    for x in (-W / 2 + 0.1, W / 2 - 0.1):
        for y in (-D / 2 + 0.1, D / 2 - 0.1):
            cyl(0.04, H - 0.15, (x, y, (H - 0.15) / 2), WOOD())
    box((W, 0.08, 0.9), (0, D / 2 - 0.04, H + 0.45), WOOD(), 0.03)
    export("chair")

def counter(W=1.4, D=10.0, H=1.1):
    reset()
    box((W, D, H - 0.1), (0, 0, (H - 0.1) / 2), WHITE(), 0.02)
    box((W * 1.05, D, 0.1), (0, 0, H - 0.05), mat("stone", srgb("3d3d42"), 0.25, coat=0.4), 0.02)
    for i in range(int(D // 1.2)):   # дверцы
        y = -D / 2 + 0.6 + i * 1.2
        box((0.03, 1.1, H * 0.75), (-W / 2 - 0.01, y, H * 0.42), WHITE(), 0.01)
        box((0.03, 0.03, 0.25), (-W / 2 - 0.04, y + 0.4, H * 0.6), CHROME(), 0.005)
    # плита и мойка
    box((W * 0.8, 1.6, 0.03), (0, -D / 2 + 2.2, H + 0.015), BLACK(), 0.01)
    for dy in (-0.4, 0.4):
        for dx in (-0.25, 0.25):
            torus(0.14, 0.02, (dx, -D / 2 + 2.2 + dy, H + 0.035), mat("burner", srgb("ff5e3a"), 0.4, emit=0.6))
    box((W * 0.6, 1.2, 0.05), (0, D / 2 - 2.5, H + 0.01), STEEL(), 0.02)
    cyl(0.03, 0.4, (W / 2 - 0.2, D / 2 - 2.5, H + 0.2), CHROME())
    export("counter")

def upper_cabinet(W=0.8, D=4.0, H=0.3):
    reset()
    box((W, D, H), (0, 0, H / 2), WHITE(), 0.02)
    for i in range(3):
        cyl(0.12, 0.25, (0, -1.2 + i * 1.2, H + 0.125), mat(f"jar{i}", [srgb("e1b12c"), srgb("c23616"), srgb("40739e")][i], 0.3, coat=0.5))
    export("upper_cabinet")

def fridge(W=1.6, D=2.0, H=4.5):   # фасад в -X
    reset()
    box((W, D, H), (0, 0, H / 2), mat("fridge", srgb("dfe6ec"), 0.25, metal=0.3, coat=0.5), 0.12, 4)
    box((0.03, D * 0.95, 0.03), (-W / 2 - 0.01, 0, H * 0.62), STEEL(), 0.01)
    for z in (H * 0.35, H * 0.8):
        box((0.06, 0.06, 0.8), (-W / 2 - 0.05, D * 0.38, z), CHROME(), 0.02)
    for i, c in enumerate(("ff7675", "74b9ff", "ffeaa7", "55efc4")):   # магниты
        cyl(0.07, 0.03, (-W / 2 - 0.02, -0.5 + i * 0.25, H * 0.75 + (i % 2) * 0.2), mat(f"mag{i}", srgb(c), 0.4), rot=(0, math.radians(90), 0))
    export("fridge")

def front_door(W=0.3, D=3.0, H=5.0):
    reset()
    box((W, D, H), (0, 0, H / 2), mat("door", srgb("4b2e20"), 0.45, coat=0.3), 0.03)
    for z in (H * 0.25, H * 0.7):
        box((W + 0.04, D * 0.7, H * 0.3), (0, 0, z), mat("door_l", srgb("5d3a28"), 0.45, coat=0.3), 0.04)
    sphere(0.1, (-W / 2 - 0.08, -D * 0.38, H * 0.48), mat("brass", srgb("d4a742"), 0.25, metal=1.0))
    cyl(0.05, 0.04, (-W / 2 - 0.02, 0, H * 0.75), mat("brass", srgb("d4a742"), 0.25, metal=1.0), rot=(0, math.radians(90), 0))
    export("front_door")

def window(W=6.0, H=3.0):
    reset()
    box((W, 0.15, H), (0, 0, H / 2), WHITE(), 0.03)
    box((W - 0.3, 0.05, H - 0.3), (0, -0.06, H / 2), mat("sky", srgb("9ad0ff"), 0.1, emit=1.2), 0.0)
    box((0.08, 0.1, H - 0.3), (0, -0.1, H / 2), WHITE(), 0.01)
    box((W - 0.3, 0.1, 0.08), (0, -0.1, H * 0.55), WHITE(), 0.01)
    for x in (-W / 2 - 0.3, W / 2 + 0.3):   # шторы
        box((0.9, 0.2, H + 0.6), (x, -0.25, H / 2 - 0.1), mat("curtain", srgb("f7c1d0"), 0.9, sheen=0.7), 0.1, 3, 1)
    export("window")

def rug(W=8.0, D=5.0):
    reset()
    box((W, D, 0.04), (0, 0, 0.02), mat("rug", srgb("ffd6e0"), 0.95, sheen=1.0), 0.02)
    box((W * 0.8, D * 0.7, 0.045), (0, 0, 0.02), mat("rug_in", srgb("c9a0dc"), 0.95, sheen=1.0), 0.02)
    export("rug")

def plant(H=2.2):
    reset()
    cyl(0.4, 0.7, (0, 0, 0.35), TERRACOTTA(), r2=0.3)
    for i in range(9):
        a = i * 0.7; r = 0.15 + (i % 3) * 0.12
        sphere(0.35, (math.cos(a) * r, math.sin(a) * r, 1.0 + (i % 4) * 0.3), GREEN(), (1.0, 0.6, 0.3))
    export("plant")

def ceiling_lamp():
    reset()
    cyl(0.02, 1.2, (0, 0, 0.6), BLACK())
    sphere(0.45, (0, 0, -0.1), mat("bulb_glass", srgb("fff1d0"), 0.3, emit=3.0), (1, 1, 0.8))
    export("ceiling_lamp")

if __name__ == "__main__":
    for fn in (wardrobe, desk, shelf, nightstand, bed_parts, shoe_rack, bathtub, washing_machine, sink,
               bath_cabinet, bath_shelf, kitchen_table, chair, counter, upper_cabinet, fridge,
               front_door, window, rug, plant, ceiling_lamp):
        fn()
    print("ALL DONE")
