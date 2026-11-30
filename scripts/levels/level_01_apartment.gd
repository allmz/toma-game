extends "res://scripts/core/level_base.gd"
## Уровень 1 — Квартира (настоящие размеры: потолок 3.2 м, мебель в натуральную величину).
## Обучение: бег, прыжки, двойной прыжок, гринд по трубе, удары по тараканам.
## Сюжет: Тома идёт к выходу → дверь заперта, ключи на тумбочке → берёт ключи → просыпается
## босс «Кровать» (раздувается в 1.45 раза) → победа → дверь открыта → подъезд → выход.
##
## План (вид сверху, -Z — север), метры:
##   Спальня  x -3.5..3.5,  z -3..3      (окно на запад)
##   Ванная   x -1.6..1.6,  z  3..6.6    (дверь в коридор на x=1.6)
##   Коридор  x  1.6..3.4,  z  3..11     (входная дверь на z=11)
##   Кухня    x  3.4..7.8,  z  3..8      (арка на x=3.4, окно на юг)
##   Подъезд  x  0.6..6.4,  z 11..15
## Квартира на 3-м этаже: за окнами двор (земля на y = -6.5).

const Shower = preload("res://scripts/objects/shower.gd")
const BossBed = preload("res://scripts/enemies/boss_bed.gd")

const H := 3.2            # высота потолка
const T2 := "res://assets/textures/v2/"
const M := "apartment2/"
const DOOR_H := 2.15
const WIN_BOTTOM := 0.85
const WIN_TOP := 2.35

var boss: StaticBody3D
var _door: Node3D
var _keys: Node3D
var _has_keys := false
var _keys_revealed := false
var _trim_mat: StandardMaterial3D


func _init() -> void:
	level_id = "apartment"
	level_title = "1. Квартира"
	environment_preset = "indoor"
	spawn_position = Vector3(0, 1.0, 1.8)
	spawn_yaw = 0.0


func build() -> void:
	_trim_mat = Util.make_mat(Color(0.97, 0.96, 0.93), false)
	_build_shell()
	_build_outside()
	_build_bedroom()
	_build_corridor()
	_build_bathroom()
	_build_kitchen()
	_build_landing()


func after_spawn() -> void:
	player.ult_passive = 3.0
	hud.show_message("Тома проснулась. Пора в рехаб! Найди выход — дверь в конце коридора", 5.0)


# ================================================================ материалы

func _m(name: String, tile := 2.0, rough := 0.85) -> Material:
	return tex_mat(T2 + name + "_albedo.png", tile, Color.WHITE, rough)


# ================================================================ стены

## Стена от a до b (горизонтально: вдоль X или вдоль Z), толщина 0.2.
## Каждая сторона — своим материалом (стена между комнатами с разными обоями).
## openings: [[от, до, низ, верх], ...] вдоль стены — двери (низ 0) и окна.
## side_neg — материал стороны с меньшей координатой (z для стен вдоль X, x для стен вдоль Z).
func _wall(a: Vector2, b: Vector2, side_neg: Material, side_pos: Material, openings: Array = [], trim := true) -> void:
	var along_x := absf(a.y - b.y) < 0.001
	var line := a.y if along_x else a.x
	var s0 := minf(a.x, b.x) if along_x else minf(a.y, b.y)
	var s1 := maxf(a.x, b.x) if along_x else maxf(a.y, b.y)
	openings.sort_custom(func(p, q): return p[0] < q[0])
	# сплошные куски между проёмами
	var cur := s0
	var pieces: Array = []
	for o in openings:
		pieces.append([cur, o[0], 0.0, H])
		if o[2] > 0.01:
			pieces.append([o[0], o[1], 0.0, o[2]])       # под окном
		pieces.append([o[0], o[1], o[3], H])              # над проёмом
		cur = o[1]
	pieces.append([cur, s1, 0.0, H])
	for p in pieces:
		var length: float = p[1] - p[0]
		var hh: float = p[3] - p[2]
		if length < 0.01 or hh < 0.01:
			continue
		var mid: float = (p[0] + p[1]) / 2.0
		var y: float = (p[2] + p[3]) / 2.0
		for side in [-1, 1]:
			var mat: Material = side_neg if side < 0 else side_pos
			if mat == null:
				continue
			var off: float = 0.05 * side
			var pos: Vector3 = Vector3(mid, y, line + off) if along_x else Vector3(line + off, y, mid)
			var size: Vector3 = Vector3(length, hh, 0.1) if along_x else Vector3(0.1, hh, length)
			add_box(pos, size, mat)
			# плинтус
			if trim and p[2] < 0.01:
				var tpos: Vector3 = Vector3(mid, 0.05, line + 0.12 * side) if along_x else Vector3(line + 0.12 * side, 0.05, mid)
				var tsize := Vector3(length, 0.1, 0.03) if along_x else Vector3(0.03, 0.1, length)
				add_deco(Util.box(tsize, Color(0.97, 0.96, 0.93)), tpos)
	# откосы проёмов (белые)
	for o in openings:
		for edge in [o[0], o[1]]:
			var pos := Vector3(edge, (o[2] + o[3]) / 2.0, line) if along_x else Vector3(line, (o[2] + o[3]) / 2.0, edge)
			var size := Vector3(0.04, o[3] - o[2], 0.22) if along_x else Vector3(0.22, o[3] - o[2], 0.04)
			add_deco(Util.box(size, Color(0.97, 0.96, 0.93)), pos)


func _room(x0: float, x1: float, z0: float, z1: float, floor_mat: Material, ceil_mat: Material, floor_tile := 0.0) -> void:
	add_box(Vector3((x0 + x1) / 2, -0.15, (z0 + z1) / 2), Vector3(x1 - x0, 0.3, z1 - z0), floor_mat)
	add_box(Vector3((x0 + x1) / 2, H + 0.15, (z0 + z1) / 2), Vector3(x1 - x0 + 0.2, 0.3, z1 - z0 + 0.2), ceil_mat)


# ================================================================ коробка квартиры

func _build_shell() -> void:
	var wallpaper := _m("wallpaper", 1.6)
	var white := _m("paint_white", 2.0)
	var mint := _m("paint_mint", 2.0)
	var tiles := _m("bath_tiles", 1.6, 0.25)
	var soviet := tex_mat(T2 + "soviet_wall_albedo.png", 2.5, Color.WHITE, 0.8)
	var outside := _m("panel_facade", 6.0)
	var ceiling := _m("ceiling", 3.0)

	_room(-3.5, 3.5, -3.0, 3.0, _m("parquet", 2.4, 0.5), ceiling)
	_room(-1.6, 1.6, 3.0, 6.6, _m("bath_floor", 1.2, 0.3), ceiling)
	_room(1.6, 3.4, 3.0, 11.0, _m("parquet", 2.4, 0.5), ceiling)
	_room(3.4, 7.8, 3.0, 8.0, _m("linoleum", 1.5, 0.6), ceiling)
	_room(0.6, 6.4, 11.0, 15.0, _m("concrete", 2.5, 0.9), _m("concrete", 3.0))
	# заделываем углы между комнатами (за ванной и кухней) — чтобы не было щелей в «пустоту»
	_room(-1.6, 1.6, 6.6, 11.0, _m("concrete", 3.0), ceiling)
	_room(3.4, 7.8, 8.0, 11.0, _m("concrete", 3.0), ceiling)

	# --- спальня
	_wall(Vector2(-3.6, -3.0), Vector2(3.6, -3.0), outside, wallpaper)                        # север
	_wall(Vector2(-3.5, -3.0), Vector2(-3.5, 3.0), outside, wallpaper, [[-0.7, 0.7, WIN_BOTTOM, WIN_TOP]])   # запад, окно
	_wall(Vector2(3.5, -3.0), Vector2(3.5, 3.0), wallpaper, outside)                          # восток
	_wall(Vector2(-3.6, 3.0), Vector2(1.6, 3.0), wallpaper, tiles)                            # юг (за ним ванная)
	_wall(Vector2(1.6, 3.0), Vector2(3.4, 3.0), wallpaper, white, [[1.95, 2.95, 0.0, DOOR_H]])   # дверь в коридор
	_wall(Vector2(3.4, 3.0), Vector2(7.9, 3.0), outside, mint)                                # север кухни
	# --- ванная
	_wall(Vector2(-1.6, 3.0), Vector2(-1.6, 6.6), outside, tiles)
	_wall(Vector2(-1.7, 6.6), Vector2(1.7, 6.6), tiles, outside)
	_wall(Vector2(1.6, 3.0), Vector2(1.6, 6.6), tiles, white, [[4.3, 5.2, 0.0, DOOR_H]])
	# --- коридор
	_wall(Vector2(1.6, 6.6), Vector2(1.6, 11.0), outside, white)
	_wall(Vector2(3.4, 3.0), Vector2(3.4, 8.0), white, mint, [[4.0, 5.4, 0.0, DOOR_H + 0.15]])
	_wall(Vector2(3.4, 8.0), Vector2(3.4, 11.0), white, outside)
	_wall(Vector2(1.5, 11.0), Vector2(3.5, 11.0), white, soviet, [[2.05, 2.95, 0.0, DOOR_H]])
	# --- кухня
	_wall(Vector2(7.8, 3.0), Vector2(7.8, 8.0), mint, outside)
	_wall(Vector2(3.4, 8.0), Vector2(7.9, 8.0), mint, outside, [[4.9, 6.3, WIN_BOTTOM, WIN_TOP]])
	# --- подъезд
	_wall(Vector2(0.6, 11.0), Vector2(1.5, 11.0), outside, soviet, [], false)
	_wall(Vector2(3.5, 11.0), Vector2(6.4, 11.0), outside, soviet, [], false)
	_wall(Vector2(0.6, 11.0), Vector2(0.6, 15.0), outside, soviet, [], false)
	_wall(Vector2(6.4, 11.0), Vector2(6.4, 15.0), soviet, outside, [], false)
	_wall(Vector2(0.5, 15.0), Vector2(6.5, 15.0), soviet, outside, [], false)

	# свет: потолочные лампы (днём горят слабо и тепло)
	for spec in [[Vector3(0, H, 0.3), 0.7, 6.0], [Vector3(0, H, 4.8), 0.6, 4.0], [Vector3(2.5, H, 5.0), 0.8, 4.5],
			[Vector3(2.5, H, 9.0), 0.8, 4.5], [Vector3(3.5, H, 13.0), 1.1, 6.0]]:
		add_light(spec[0] - Vector3(0, 0.35, 0), Color(1, 0.93, 0.84), spec[1], spec[2], false)
		add_prop(M + "ceiling_lamp", spec[0], Vector3.ONE, 0.0, false)


# ================================================================ за окнами: двор

func _build_outside() -> void:
	var g := -6.5
	add_box(Vector3(-20, g - 0.2, 10), Vector3(120, 0.4, 120), _m("grass", 3.0, 0.95))
	add_box(Vector3(-10, g + 0.01, 10), Vector3(6, 0.42, 80), _m("asphalt", 4.0, 0.9))
	add_box(Vector3(5, g + 0.01, 25), Vector3(60, 0.42, 6), _m("asphalt", 4.0, 0.9))
	# наш дом снаружи (стена ниже нашего этажа)
	add_box(Vector3(2.2, g / 2.0 - 0.15, 6), Vector3(12, -g, 18.5), _m("panel_facade", 6.0))
	# соседние пятиэтажки — низкие, чтобы не закрывать солнце
	for spec in [[Vector3(-38, 0, 0), Vector3(12, 15, 50)], [Vector3(10, 0, 48), Vector3(50, 15, 12)]]:
		var size: Vector3 = spec[1]
		add_box(spec[0] + Vector3(0, g + size.y / 2.0, 0), size, _m("panel_facade", 6.0))
	# деревья
	for p in [Vector3(-14, g, -6), Vector3(-17, g, 4), Vector3(-13, g, 12), Vector3(-20, g, -14), Vector3(2, g, 22), Vector3(10, g, 20), Vector3(-6, g, 30)]:
		_tree(p)


func _tree(base: Vector3) -> void:
	var trunk := Util.cylinder(0.25, 5.0, Color(0.42, 0.3, 0.2), base + Vector3(0, 2.5, 0))
	add_child(trunk)
	var leaf := Util.make_mat(Color(0.35, 0.62, 0.3))
	for i in 5:
		var s := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var r := randf_range(1.8, 2.6)
		sm.radius = r
		sm.height = r * 1.8
		s.mesh = sm
		s.material_override = leaf
		s.position = base + Vector3(randf_range(-1.5, 1.5), 5.5 + randf_range(0, 2.5), randf_range(-1.5, 1.5))
		add_child(s)


# ================================================================ спальня + босс

func _build_bedroom() -> void:
	boss = BossBed.new()
	boss.position = Vector3(0, 0, -1.75)
	add_child(boss)
	boss.said.connect(hud.show_message)
	boss.hp_changed.connect(hud.set_boss_hp)
	boss.defeated.connect(_on_boss_defeated)

	for x in [-1.32, 1.32]:
		add_prop(M + "nightstand", Vector3(x, 0, -2.65), Vector3(0.45, 0.6, 0.4))
		add_prop(M + "table_lamp", Vector3(x - 0.08, 0.6, -2.7), Vector3.ONE, 0.0, false)
		add_light(Vector3(x, 1.0, -2.6), Color(1, 0.8, 0.55), 0.35, 2.5)
	# окно на запад + шторы + батарея
	add_prop(M + "window", Vector3(-3.47, WIN_BOTTOM, 0), Vector3(1.6, 0.05, 0.4), 90.0, false)
	add_prop(M + "radiator", Vector3(-3.33, 0, 0), Vector3(0.8, 0.7, 0.1), 90.0)
	for z in [-1.15, 1.15]:
		add_prop(M + "curtain", Vector3(-3.3, 0.04, z), Vector3.ONE, 90.0, false)
	add_prop(M + "curtain_rod", Vector3(-3.32, 2.62, 0), Vector3.ONE, 90.0, false)

	# рабочее место: стол → полка (прыжок) → золотой Bueno
	add_prop(M + "desk", Vector3(3.15, 0, 1.4), Vector3(1.2, 0.78, 0.6), -90.0)
	add_prop(M + "office_chair", Vector3(2.45, 0, 1.4), Vector3(0.55, 0.5, 0.55), 90.0)
	add_prop(M + "wall_shelf", Vector3(3.36, 1.55, 1.4), Vector3(1.0, 0.04, 0.24), -90.0)
	add_bueno(Vector3(3.15, 1.05, 1.0))
	add_bueno(Vector3(3.15, 1.05, 1.8))
	add_bueno(Vector3(3.3, 2.05, 1.4), true)
	add_sign(Vector3(2.9, 2.75, 1.4), "стол → полка: двойной прыжок (Space ×2)", 22)

	add_prop(M + "wardrobe", Vector3(3.15, 0, -1.55), Vector3(1.2, 2.3, 0.6), -90.0)
	add_prop(M + "rug", Vector3(0, 0, 0.9), Vector3.ONE, 0.0, false)
	add_prop(M + "floor_lamp", Vector3(-3.05, 0, 2.55), Vector3(0.3, 1.7, 0.3))
	add_light(Vector3(-3.05, 1.55, 2.55), Color(1, 0.82, 0.6), 0.5, 3.0)
	add_prop(M + "clothes_pile", Vector3(-2.3, 0, 2.45), Vector3.ONE, 0.0, false)
	add_prop(M + "plush_bear", Vector3(-1.6, 0, 2.6), Vector3.ONE, 200.0, false)
	add_prop(M + "laundry_basket", Vector3(-3.0, 0, -2.5), Vector3(0.5, 0.5, 0.5))
	add_prop(M + "poster_1", Vector3(-2.3, 1.75, -2.88), Vector3.ONE, 0.0, false)
	add_prop(M + "poster_2", Vector3(2.4, 1.75, -2.88), Vector3.ONE, 0.0, false)
	add_prop(M + "poster_3", Vector3(-1.0, 1.75, 2.88), Vector3.ONE, 180.0, false)
	add_prop(M + "wall_clock", Vector3(2.45, 2.65, 2.88), Vector3.ONE, 180.0, false)

	# тараканы для обучения ударам
	add_normis(Vector3(-2.7, 0.3, 0.9), "таракан", Color(0.35, 0.2, 0.1), 0.35)
	add_normis(Vector3(-2.6, 0.3, -1.3), "таракан", Color(0.35, 0.2, 0.1), 0.35)
	add_bueno_line(Vector3(-1.2, 0.5, 2.2), Vector3(1.2, 0.5, 2.2), 5)


func _on_door_touch(_p: Node) -> void:
	if boss.state == BossBed.State.DEAD or _has_keys:
		return
	if not _keys_revealed:
		_keys_revealed = true
		hud.show_message("Дверь закрыта. Где ключи?.. Наверное, на тумбочке у кровати", 4.0)
		_spawn_keys()
	else:
		hud.show_message("Ключи на тумбочке у кровати", 2.5)


func _spawn_keys() -> void:
	_keys = Node3D.new()
	_keys.position = Vector3(1.32, 0.66, -2.6)
	var ring := Util.box(Vector3(0.12, 0.02, 0.05), Color(1, 0.85, 0.2))
	_keys.add_child(ring)
	_keys.add_child(Util.box(Vector3(0.04, 0.02, 0.12), Color(0.85, 0.85, 0.9), Vector3(0.05, 0, 0.05)))
	var glow := OmniLight3D.new()
	glow.light_color = Color(1, 0.85, 0.3)
	glow.light_energy = 0.8
	glow.omni_range = 1.2
	_keys.add_child(glow)
	_keys.add_child(Util.label3d("КЛЮЧИ", Vector3(0, 0.35, 0), 28))
	add_child(_keys)
	add_trigger(_keys.position, Vector3(1.4, 1.6, 1.4), _on_keys_taken)


func _on_keys_taken(_p: Node) -> void:
	_has_keys = true
	_keys.queue_free()
	Game.give_item("Ключи от квартиры")
	player.set_checkpoint(Vector3(0, 1.0, 1.8))
	hud.show_boss("КРОВАТЬ", BossBed.MAX_HP)
	boss.wake_up()


func _on_boss_defeated() -> void:
	hud.hide_boss()
	Game.add_bueno(10)
	_door.queue_free()
	await get_tree().create_timer(2.5).timeout
	hud.show_message("Дверь открыта! Беги к выходу в конце коридора", 4.0)


# ================================================================ коридор

func _build_corridor() -> void:
	add_prop(M + "coat_hooks", Vector3(1.72, 1.75, 8.6), Vector3.ONE, 90.0, false)
	add_prop(M + "shoe_rack", Vector3(1.8, 0, 9.9), Vector3(0.8, 0.55, 0.3), 90.0)
	add_prop(M + "doormat", Vector3(2.5, 0, 10.45), Vector3.ONE, 0.0, false)
	add_prop(M + "wall_mirror", Vector3(3.31, 1.45, 9.6), Vector3.ONE, -90.0, false)
	add_prop(M + "electric_box", Vector3(3.29, 2.1, 6.6), Vector3.ONE, -90.0, false)
	add_prop(M + "pouf", Vector3(1.95, 0, 7.3), Vector3(0.5, 0.42, 0.5))
	# труба отопления вдоль стены — по ней можно скользить (гринд)
	add_rail([Vector3(3.05, 0.55, 5.9), Vector3(3.05, 0.55, 8.2), Vector3(3.05, 0.55, 10.4)],
			Color(0.93, 0.93, 0.9), 0.05, true)
	add_sign(Vector3(3.0, 1.6, 6.2), "ТРУБА: запрыгни и скользи", 22)
	add_bueno_line(Vector3(3.05, 1.2, 6.3), Vector3(3.05, 1.2, 10.0), 6)
	add_checkpoint(Vector3(2.5, 1.2, 4.0), Vector3(1.6, 2.4, 1.2))

	_door = add_prop(M + "front_door", Vector3(2.5, 0, 11.0), Vector3(1.0, DOOR_H, 0.2), 180.0)
	add_sign(Vector3(2.5, 2.55, 10.85), "ВЫХОД", 32)
	add_trigger(Vector3(2.5, 1.0, 10.4), Vector3(1.6, 2.0, 1.0), _on_door_touch, false)


# ================================================================ ванная

func _build_bathroom() -> void:
	var shower := Shower.new()
	shower.reason = "отключили горячую воду"
	shower.position = Vector3(1.05, 0, 3.62)
	shower.scale = Vector3.ONE * 0.55
	shower.rotation_degrees = Vector3(0, 180, 0)
	add_child(shower)

	add_prop(M + "bathtub", Vector3(-0.6, 0, 3.47), Vector3(1.7, 0.55, 0.72))
	add_prop(M + "bath_mat", Vector3(-0.6, 0, 4.3), Vector3.ONE, 0.0, false)
	add_prop(M + "toilet", Vector3(-1.3, 0, 5.4), Vector3(0.45, 0.8, 0.6), 90.0)
	add_prop(M + "sink", Vector3(0.55, 0, 6.33), Vector3(0.58, 0.95, 0.45), 180.0)
	add_prop(M + "mirror_cabinet", Vector3(0.55, 1.6, 6.47), Vector3.ONE, 180.0, false)
	add_prop(M + "washing_machine", Vector3(-0.65, 0, 6.27), Vector3(0.6, 0.95, 0.55), 180.0)
	add_prop(M + "towel_rail", Vector3(-1.52, 0.9, 4.2), Vector3.ONE, 90.0, false)
	add_bueno_line(Vector3(-1.2, 0.85, 3.47), Vector3(0.0, 0.85, 3.47), 3)
	add_bueno(Vector3(-0.65, 1.3, 6.25))
	add_normis(Vector3(0.0, 0.3, 5.4), "таракан", Color(0.35, 0.2, 0.1), 0.35)


# ================================================================ кухня

func _build_kitchen() -> void:
	add_prop(M + "counter", Vector3(6.2, 0, 3.4), Vector3(2.4, 0.92, 0.6))
	add_prop(M + "stove", Vector3(4.7, 0, 3.4), Vector3(0.5, 0.9, 0.6))
	add_prop(M + "upper_cabinets", Vector3(6.2, 1.5, 3.26), Vector3.ONE, 0.0, false)
	add_box(Vector3(5.9, 1.2, 3.12), Vector3(3.0, 0.6, 0.02), _m("metro_tiles", 1.0, 0.2))   # фартук
	add_prop(M + "fridge", Vector3(7.45, 0, 4.45), Vector3(0.6, 1.85, 0.65), -90.0)
	add_prop(M + "microwave", Vector3(7.45, 1.85, 4.45), Vector3.ONE, -90.0, false)
	add_prop(M + "kitchen_table", Vector3(5.6, 0, 6.0), Vector3(1.1, 0.78, 0.75))
	for spec in [[Vector3(5.6, 0, 6.65), 180.0], [Vector3(5.6, 0, 5.35), 0.0], [Vector3(4.75, 0, 6.0), 90.0], [Vector3(6.45, 0, 6.0), -90.0]]:
		add_prop(M + "chair", spec[0], Vector3(0.42, 0.9, 0.42), spec[1])
	add_prop(M + "pendant_lamp", Vector3(5.6, H, 6.0), Vector3.ONE, 0.0, false)
	add_light(Vector3(5.6, H - 1.1, 6.0), Color(1, 0.85, 0.6), 0.6, 3.5)
	add_prop(M + "window", Vector3(5.6, WIN_BOTTOM, 7.97), Vector3(1.6, 0.05, 0.4), 180.0, false)
	add_prop(M + "radiator", Vector3(5.6, 0, 7.83), Vector3(0.8, 0.7, 0.1), 180.0)
	for x in [4.45, 6.75]:
		add_prop(M + "curtain", Vector3(x, 0.04, 7.8), Vector3.ONE, 0.0, false)
	add_prop(M + "curtain_rod", Vector3(5.6, 2.62, 7.82), Vector3.ONE, 0.0, false)

	add_bueno(Vector3(7.45, 2.25, 4.45), true)   # на холодильнике (со стула → стол → прыжок)
	add_bueno_line(Vector3(5.2, 1.15, 6.0), Vector3(6.0, 1.15, 6.0), 3)
	add_bueno_line(Vector3(5.4, 1.3, 3.4), Vector3(7.0, 1.3, 3.4), 4)
	for p in [Vector3(4.2, 0.3, 6.8), Vector3(6.9, 0.3, 7.2), Vector3(6.8, 0.3, 5.0)]:
		add_normis(p, "таракан", Color(0.35, 0.2, 0.1), 0.35)
	add_sign(Vector3(5.6, 2.6, 3.4), "ТАРАКАНЫ! Бей: F / ЛКМ", 26)


# ================================================================ подъезд

func _build_landing() -> void:
	add_prop(M + "mailboxes", Vector3(6.25, 1.4, 13.0), Vector3.ONE, -90.0, false)
	add_prop(M + "radiator", Vector3(1.0, 0, 13.5), Vector3(0.8, 0.7, 0.1), 90.0)
	add_sign(Vector3(3.5, 2.4, 14.85), "3 ЭТАЖ", 40)
	add_trigger(Vector3(3.5, 1.0, 13.8), Vector3(4.0, 2.0, 1.6), func(_p: Node) -> void: complete_level("КВАРТИРА ПРОЙДЕНА!"))
