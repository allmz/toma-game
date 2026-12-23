extends "res://scripts/core/level_base.gd"
## Уровень 1 — Квартира (настоящие размеры: потолок 3.2 м, мебель в натуральную величину).
## Обучение: бег, прыжки, двойной прыжок, гринд по трубе, удары по тараканам.
## Сюжет: Тома идёт к выходу → дверь заперта, ключи где-то в зале → в зале тараканий набег →
## ключи на «стенке» → кровать просыпается, в спальне босс «Кровать-лентяйка» → победа →
## дверь открыта → подъезд: три этажа вниз (соседи, ремонт, пацаны на первом) → выход во двор.
##
## План (вид сверху, -Z — север), метры:
##   Спальня  x -3.5..3.5,  z -3..3      (окно на запад)
##   Ванная   x -1.6..1.6,  z  3..6.6    (дверь в коридор на x=1.6)
##   Коридор  x  1.6..3.4,  z  3..11     (входная дверь на z=11)
##   Кухня    x  3.4..7.8,  z  3..8      (арка на x=3.4, окно на юг)
##   Зал      x  3.5..10.5, z -4.5..3    (дверь из спальни на x=3.5, балкон на север)
##   Подъезд  x  0.6..9.0,  z 11..15     (три этажа: y = 0, -3.25, -6.5; марши вдоль X)
## Квартира на 3-м этаже: за окнами двор (земля на y = -6.5).

const Tutorial = preload("res://scripts/ui/apartment_tutorial.gd")
const Shower = preload("res://scripts/objects/shower.gd")
const BossBed = preload("res://scripts/enemies/boss_bed.gd")

const H := 3.2            # высота потолка
const T2 := "res://assets/textures/v2/"
const M := "apartment2/"
const DOOR_H := 2.15
const WIN_BOTTOM := 0.85
const WIN_TOP := 2.35

var boss: StaticBody3D
var _tutorial: PanelContainer
var _door: Node3D
var _keys: Node3D
var _has_keys := false
var _keys_revealed := false
var _trim_mat: StandardMaterial3D
var _wave_started := false
var _wave_left := 0
var _last_wave_spawned := false
var _wave_barrier: StaticBody3D
var _tv_screen: MeshInstance3D
var _keys_marker: Node3D
var _boss_ready := false
var _bedroom_gates: Array[StaticBody3D] = []

const V3 := "v3/"
const FLOOR_Y := [0.0, -3.25, -6.5]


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
	_build_living_room()
	_build_stairwell()
	map_rect = Rect2(-4.0, -6.5, 15.5, 22.0)
	map_height = 2.9


func after_spawn() -> void:
	player.ult_passive = 3.0
	if Campaign.enabled():
		player.controls_enabled = false
	_tutorial = Tutorial.new()
	hud.add_child(_tutorial)
	_keys_marker = add_objective(Vector3(2.5, 0, 10.6))


func play_opening() -> void:
	await super.play_opening()
	player.controls_enabled = true


func _add_tutorial_roach(at: Vector3, size := 0.35) -> CharacterBody3D:
	var roach := add_normis(at, "таракан", Color(0.35, 0.2, 0.1), size)
	roach.attacks_enabled = false
	return roach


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
	# заделываем углы между комнатами (за ванной и кухней) — чтобы не было щелей в «пустоту»
	_room(-1.6, 1.6, 6.6, 11.0, _m("concrete", 3.0), ceiling)
	_room(3.4, 7.8, 8.0, 11.0, _m("concrete", 3.0), ceiling)

	# --- спальня
	_wall(Vector2(-3.6, -3.0), Vector2(3.6, -3.0), outside, wallpaper)                        # север
	_wall(Vector2(-3.5, -3.0), Vector2(-3.5, 3.0), outside, wallpaper, [[-0.7, 0.7, WIN_BOTTOM, WIN_TOP]])   # запад, окно
	var green_wp := tex_mat(T2 + "wallpaper_albedo.png", 1.6, Color(0.72, 0.95, 0.86), 0.85)
	_wall(Vector2(3.5, -3.0), Vector2(3.5, 3.0), wallpaper, green_wp, [[-0.6, 0.4, 0.0, DOOR_H]])   # восток, дверь в зал
	_wall(Vector2(-3.6, 3.0), Vector2(1.6, 3.0), wallpaper, tiles)                            # юг (за ним ванная)
	_wall(Vector2(1.6, 3.0), Vector2(3.4, 3.0), wallpaper, white, [[1.95, 2.95, 0.0, DOOR_H]])   # дверь в коридор
	_wall(Vector2(3.4, 3.0), Vector2(7.9, 3.0), green_wp, mint)                               # север кухни (за ней зал)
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
	# --- зал
	_room(3.5, 10.5, -4.5, 3.0, _m("parquet", 2.4, 0.5), ceiling)
	_wall(Vector2(3.5, -4.6), Vector2(10.6, -4.6), outside, green_wp, [[7.1, 7.9, 0.0, DOOR_H + 0.05], [8.3, 9.7, WIN_BOTTOM, WIN_TOP]])   # север: балкон
	_wall(Vector2(10.5, -4.5), Vector2(10.5, 3.0), green_wp, outside, [[-2.2, -0.6, WIN_BOTTOM, WIN_TOP]])   # восток, окно
	_wall(Vector2(3.5, -4.6), Vector2(3.5, -3.0), outside, green_wp)
	_wall(Vector2(7.8, 3.0), Vector2(10.6, 3.0), green_wp, outside)

	# свет: потолочные лампы (днём горят слабо и тепло)
	for spec in [[Vector3(0, H, 0.3), 0.7, 6.0], [Vector3(0, H, 4.8), 0.6, 4.0], [Vector3(2.5, H, 5.0), 0.8, 4.5],
			[Vector3(2.5, H, 9.0), 0.8, 4.5]]:
		add_light(spec[0] - Vector3(0, 0.35, 0), Color(1, 0.93, 0.84), spec[1], spec[2], false)
		add_prop(M + "ceiling_lamp", spec[0], Vector3.ONE, 0.0, false)


# ================================================================ за окнами: двор

func _build_outside() -> void:
	var g := -6.5
	add_box(Vector3(-20, g - 0.23, 10), Vector3(120, 0.4, 120), _m("grass", 3.0, 0.95))   # чуть ниже пола подъезда — без мерцания
	add_box(Vector3(-10, g + 0.01, 10), Vector3(6, 0.42, 80), _m("asphalt", 4.0, 0.9))
	add_box(Vector3(5, g + 0.01, 25), Vector3(60, 0.42, 6), _m("asphalt", 4.0, 0.9))
	# наш дом снаружи (стена ниже нашего этажа) — персиковый, как во дворе
	var peach := tex_mat(T2 + "panel_facade_albedo.png", 6.0, Color(1.0, 0.8, 0.68), 0.9)
	add_box(Vector3(3.45, g / 2.0 - 0.15, 3.15), Vector3(14.5, -g, 15.7), peach)
	# балконная плита зала
	add_box(Vector3(8.0, -0.12, -5.6), Vector3(3.4, 0.24, 2.0), _m("concrete", 2.0))
	# соседние пятиэтажки — низкие, чтобы не закрывать солнце
	for spec in [[Vector3(-38, 0, 0), Vector3(12, 15, 50), Color(1.0, 0.93, 0.66), Color(0.95, 0.6, 0.15)],
			[Vector3(10, 0, 48), Vector3(50, 15, 12), Color(0.74, 0.94, 0.85), Color(0.12, 0.62, 0.6)]]:
		var size: Vector3 = spec[1]
		add_box(spec[0] + Vector3(0, g + size.y / 2.0, 0), size, tex_mat(T2 + "panel_facade_albedo.png", 6.0, spec[2], 0.9))
		var band := Util.box(size + Vector3(0.1, 0, 0.1), spec[3])
		(band.mesh as BoxMesh).size.y = 0.44
		add_deco(band, spec[0] + Vector3(0, g + size.y - 0.22, 0))
	# деревья (цветущие яблони, обычные) и цветы под окнами
	var kinds := ["life/blossom_tree", "yard/tree_round", "life/apple_tree", "yard/tree_birch", "life/blossom_tree", "yard/tree_poplar", "life/apple_tree"]
	var i := 0
	for p in [Vector3(-14, g, -6), Vector3(-17, g, 4), Vector3(-13, g, 12), Vector3(-20, g, -14), Vector3(2, g, 22), Vector3(10, g, 20), Vector3(-6, g, 30)]:
		var t := add_prop(kinds[i % kinds.size()], p, Vector3(0.6, 6.0, 0.6), randf() * 360.0, false)
		t.scale = Vector3.ONE * 1.15
		Life.sway(self, t.get_child(0), 1.3, 0.9)
		i += 1
	for spec in [[Vector3(-14, g, 0), Vector2(8, 24)], [Vector3(-2, g, 20), Vector2(14, 6)], [Vector3(-22, g, -10), Vector2(8, 10)]]:
		Life.flowers(self, spec[0], spec[1], int(spec[1].x * spec[1].y * 1.2), Life.MEADOW + Life.BED)
	Life.pigeons(self, Vector3(-10, g + 0.21, 6), 6)
	Life.mountains(self, Vector3(0, 0, 0), 650.0, -180.0, 180.0, 220.0, 5, true, Color(0.36, 0.42, 0.68), 0.3)


# ================================================================ спальня + босс

func _build_bedroom() -> void:
	boss = BossBed.new()
	boss.position = Vector3(0, 0, -1.75)
	add_child(boss)
	boss.said.connect(hud.show_message)
	boss.hp_changed.connect(hud.set_boss_hp)
	boss.defeated.connect(_on_boss_defeated)
	add_trigger(Vector3(0, 1.0, 0), Vector3(5.0, 2.4, 4.2), _on_bedroom_enter, false)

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
	add_prop(M + "floor_lamp", Vector3(-3.05, 0, 2.55), Vector3(0.3, 1.7, 0.3), 0.0, false)
	add_light(Vector3(-3.05, 1.55, 2.55), Color(1, 0.82, 0.6), 0.5, 3.0)
	add_prop(M + "clothes_pile", Vector3(-2.3, 0, 2.45), Vector3.ONE, 0.0, false)
	add_prop(M + "plush_bear", Vector3(-1.6, 0, 2.6), Vector3.ONE, 200.0, false)
	add_prop(M + "laundry_basket", Vector3(-3.0, 0, -2.5), Vector3(0.5, 0.5, 0.5))
	add_prop(M + "poster_1", Vector3(-2.3, 1.75, -2.88), Vector3.ONE, 0.0, false)
	add_prop(M + "poster_2", Vector3(2.4, 1.75, -2.88), Vector3.ONE, 0.0, false)
	add_prop(M + "poster_3", Vector3(-1.0, 1.75, 2.88), Vector3.ONE, 180.0, false)
	add_prop(M + "wall_clock", Vector3(2.45, 2.65, 2.88), Vector3.ONE, 180.0, false)

	# тараканы для обучения ударам
	_add_tutorial_roach(Vector3(-2.7, 0.3, 0.9))
	_add_tutorial_roach(Vector3(-2.6, 0.3, -1.3))
	add_bueno_line(Vector3(-1.2, 0.5, 2.2), Vector3(1.2, 0.5, 2.2), 5)


func _on_door_touch(_p: Node) -> void:
	if boss.state == BossBed.State.DEAD or _has_keys:
		return
	if not _keys_revealed:
		_keys_revealed = true
		hud.show_message("Дверь закрыта. Где ключи?.. Кажется, в зале на «стенке» (через спальню)", 4.5)
		_spawn_keys()
		if not _wave_started or _last_wave_spawned and _wave_left <= 0:
			_tutorial.show_step("keys")
	else:
		hud.show_message("Ключи в зале на «стенке»", 2.5)


func _spawn_keys() -> void:
	_keys = Node3D.new()
	_keys.position = Vector3(7.0, 2.36, -4.15)
	if is_instance_valid(_keys_marker):
		_keys_marker.position = Vector3(7.0, 0, -3.5)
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
	add_trigger(_keys.position, Vector3(1.4, 1.2, 1.2), _on_keys_taken)


func _on_keys_taken(_p: Node) -> void:
	_has_keys = true
	_keys.queue_free()
	Game.give_item("keys")
	_boss_ready = true
	if is_instance_valid(_keys_marker):
		_keys_marker.position = Vector3(0, 0, 0)
	_tutorial.show_step("bed")
	hud.show_message("Ключи у Томы! Но из спальни доносится храп... кровать не хочет её отпускать", 4.5)


func _on_bedroom_enter(_p: Node) -> void:
	if not _boss_ready or boss.state != BossBed.State.SLEEP:
		return
	player.set_checkpoint(Vector3(0, 1.0, 1.8))
	var gate_color := Color(0.45, 0.31, 0.25)
	_bedroom_gates.append(add_box(Vector3(3.5, 1.07, -0.1), Vector3(0.135, 2.14, 1.00), gate_color))
	_bedroom_gates.append(add_box(Vector3(2.45, 1.07, 3.0), Vector3(1.00, 2.14, 0.135), gate_color))
	hud.show_boss("КРОВАТЬ-ЛЕНТЯЙКА", BossBed.MAX_HP, BossBed.TIER, BossBed.LEVEL)
	boss.wake_up(story == null)
	if story:
		await story.play("apartment.boss")


func _on_boss_defeated() -> void:
	hud.hide_boss()
	for gate in _bedroom_gates:
		gate.queue_free()
	_bedroom_gates.clear()
	Game.add_bueno(10)
	_door.queue_free()
	_tutorial.show_step("out")
	if is_instance_valid(_keys_marker):
		_keys_marker.position = Vector3(2.5, -6.5, 14.5)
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
	_add_tutorial_roach(Vector3(0.0, 0.3, 5.4))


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
		_add_tutorial_roach(p)
	add_sign(Vector3(5.6, 2.6, 3.4), "ТАРАКАНЫ! Бей: F / ЛКМ", 26)


# ================================================================ зал (тараканий набег, ключи)

func _build_living_room() -> void:
	# «стенка» у северной стены — на ней ключи (после того как Тома дёрнет дверь)
	add_prop(V3 + "sideboard", Vector3(5.6, 0, -4.2), Vector3(2.6, 2.2, 0.5))
	add_prop(V3 + "wall_carpet", Vector3(4.3, 1.55, 0.6), Vector3.ONE, 90.0, false)     # ковёр на стене (спальня за ней)
	# Keep capsule clearance on both sides of the bedroom doorway.
	add_prop(V3 + "sofa", Vector3(4.05, 0, 1.27), Vector3(0.9, 0.85, 2.2), 90.0)
	add_prop(V3 + "coffee_table", Vector3(5.4, 0, 0.6), Vector3(0.6, 0.5, 1.1), 90.0)
	add_prop(V3 + "armchair", Vector3(6.5, 0, 2.2), Vector3(0.85, 0.9, 0.85), 180.0)
	add_prop(V3 + "tv_stand", Vector3(9.95, 0, 0.6), Vector3(0.5, 0.55, 0.9), -90.0)
	var tv := add_prop(V3 + "crt_tv", Vector3(9.95, 0.55, 0.6), Vector3(0.55, 0.6, 0.62), -90.0)
	_tv_screen = _find_mesh_with(tv, "crt_screen")
	add_prop(V3 + "ficus", Vector3(10.0, 0, 2.5), Vector3(0.4, 1.5, 0.4))
	add_prop(V3 + "chandelier", Vector3(7.0, H, -0.8), Vector3.ONE, 0.0, false)
	add_light(Vector3(7.0, H - 0.8, -0.8), Color(1, 0.9, 0.75), 0.9, 6.0)
	add_prop(V3 + "balcony_door", Vector3(7.5, 0, -4.55), Vector3.ONE, 0.0, false)
	add_prop(M + "window", Vector3(9.0, WIN_BOTTOM, -4.57), Vector3(1.6, 0.05, 0.4), 0.0, false)
	add_prop(M + "window", Vector3(10.47, WIN_BOTTOM, -1.4), Vector3(1.6, 0.05, 0.4), -90.0, false)
	add_prop(M + "radiator", Vector3(10.33, 0, -1.4), Vector3(0.8, 0.7, 0.1), -90.0)
	add_prop(M + "rug", Vector3(6.6, 0, 0.4), Vector3.ONE, 90.0, false)
	add_bueno_line(Vector3(5.4, 0.8, -0.2), Vector3(5.4, 0.8, 1.4), 3)
	add_bueno(Vector3(10.0, 1.9, 2.5), true)       # на фикусе: кресло → прыжок
	add_item("tape", Vector3(6.5, 0.9, 2.2))        # изолента на кресле
	add_sign(Vector3(3.62, 2.6, -0.1), "ЗАЛ", 30)

	# балкон: бельё, хлам, гвозди
	var rail_mat := Util.make_mat(Color(0.85, 0.85, 0.82))
	add_box(Vector3(8.0, 0.55, -6.55), Vector3(3.4, 1.1, 0.08), rail_mat)
	add_box(Vector3(6.35, 0.55, -5.6), Vector3(0.08, 1.1, 2.0), rail_mat)
	add_box(Vector3(9.65, 0.55, -5.6), Vector3(0.08, 1.1, 2.0), rail_mat)
	add_prop(M + "laundry_basket", Vector3(9.1, 0, -5.9), Vector3(0.5, 0.5, 0.5))
	add_prop(V3 + "paint_buckets", Vector3(6.9, 0, -6.1), Vector3(0.7, 0.4, 0.5), 0.0)
	add_item("nails", Vector3(8.0, 0.3, -6.0), 3)
	for x in [6.6, 9.4]:
		add_deco(Util.cylinder(0.02, 1.6, Color(0.8, 0.8, 0.8)), Vector3(x, 1.9, -5.6))
	for i in 4:
		var cloth := Util.box(Vector3(0.45, 0.6, 0.02), [Color(1, 0.6, 0.75), Color(0.6, 0.85, 1), Color(1, 0.95, 0.6), Color(0.7, 1, 0.75)][i])
		add_deco(cloth, Vector3(6.9 + i * 0.7, 2.2, -5.6))

	# набег тараканов при входе в зал
	add_trigger(Vector3(6.8, 1.0, -0.8), Vector3(6.0, 2.4, 6.6), _on_living_enter)


func _find_mesh_with(n: Node, mat_name: String) -> MeshInstance3D:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.get_surface_override_material_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat and mat.resource_name == mat_name:
				return mi
	return null


func _on_living_enter(_p: Node) -> void:
	if _wave_started:
		return
	_wave_started = true
	_tutorial.show_step("fight")
	# дверь в спальню закрывается невидимой стенкой, пока все тараканы не перебиты
	_wave_barrier = add_box(Vector3(3.5, 1.1, -0.1), Vector3(0.3, 2.2, 1.1), Color.WHITE)
	_wave_barrier.get_child(0).visible = false
	hud.show_big("ТАРАКАНИЙ НАБЕГ!", 1.6)
	hud.show_message("Тараканы в квартире безопасны. Попробуй три удара мечом подряд.", 4.0)
	if _tv_screen:
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color(0.7, 0.9, 1.0)
		glow.emission_enabled = true
		glow.emission = Color(0.6, 0.85, 1.0)
		glow.emission_energy_multiplier = 3.0
		_tv_screen.material_override = glow
	add_light(Vector3(9.4, 1.0, 0.6), Color(0.6, 0.85, 1.0), 1.2, 4.0)
	_spawn_wave([Vector3(4.6, 0.3, -0.6), Vector3(4.6, 0.3, 1.9), Vector3(5.2, 0.3, -3.6), Vector3(8.6, 0.3, 1.4)])
	await get_tree().create_timer(6.0).timeout
	_spawn_wave([Vector3(9.4, 0.3, -2.8), Vector3(8.0, 0.3, 2.4), Vector3(5.6, 0.3, 2.4), Vector3(9.6, 0.3, 2.0)])
	_last_wave_spawned = true


func _spawn_wave(points: Array) -> void:
	for p in points:
		var e := _add_tutorial_roach(p, 0.42)
		e.hp = 2.0
		e.max_hp = 2.0
		e.chase_radius = 12.0
		e._calm = 0.3
		e.return_on_fall = true
		_wave_left += 1
		e.defeated.connect(_on_wave_enemy_dead)


func _on_wave_enemy_dead() -> void:
	_wave_left -= 1
	if _last_wave_spawned and _wave_left <= 0 and is_instance_valid(_wave_barrier):
		_wave_barrier.queue_free()
		Game.add_bueno(5)
		if not _keys_revealed:
			_keys_revealed = true
			_spawn_keys()
		_tutorial.show_step("recover")
		hud.show_message("Набег отбит! +5 Bueno" + ("" if _keys_revealed else ". Теперь — к выходу"), 3.0)


# ================================================================ подъезд: три этажа вниз

## Марш лестницы вдоль X: от (xa, ya) до (xb, yb), ширина z0..z1. Видимые ступени + скрытый пандус.
func _flight(xa: float, xb: float, z0: float, z1: float, ya: float, yb: float, mat: Material) -> void:
	var n := 11
	var run := xb - xa
	var step := run / n
	var rise := (ya - yb) / n
	for i in n:
		var top := ya - rise * (i + 1)
		var cx := xa + step * (i + 0.5)
		var st := Util.box(Vector3(absf(step) + 0.01, rise + 0.12, z1 - z0), Color.WHITE)
		st.material_override = mat
		add_deco(st, Vector3(cx, top + rise * 0.5 - 0.06, (z0 + z1) / 2.0))
	# наклонная плита снизу (видно с нижнего этажа) + коллизия-пандус по кромкам ступеней
	var length := sqrt(run * run + (ya - yb) * (ya - yb))
	# The box's local +Y must point up on both directions of the switchback.
	var phi := atan2((yb - ya) * signf(run), absf(run))
	var normal := Vector3(-sin(phi), cos(phi), 0)
	var mid := Vector3((xa + xb) / 2.0, (ya + yb) / 2.0, (z0 + z1) / 2.0)
	var ramp := add_box(mid - normal * 0.16, Vector3(length, 0.3, z1 - z0), Color.WHITE, Vector3(0, 0, rad_to_deg(phi)))
	ramp.get_child(0).visible = false
	var slab := Util.box(Vector3(length, 0.2, z1 - z0), Color.WHITE)
	slab.material_override = _m("concrete", 2.5)
	add_deco(slab, mid - normal * 0.32, Vector3(0, 0, rad_to_deg(phi)))
	# перила со стороны пролёта
	var rz := z1 - 0.05 if z1 < 13.0 else z0 + 0.05
	var rail := add_prop(V3 + "railing", mid + Vector3(0, 0.0, 0) + Vector3(0, 0, rz - mid.z), Vector3.ONE, 0.0, false)
	rail.rotation_degrees.z = rad_to_deg(phi)
	rail.scale.x = length / 3.0


func _slab(x0: float, x1: float, z0: float, z1: float, y: float, mat: Material) -> void:
	add_box(Vector3((x0 + x1) / 2.0, y - 0.15, (z0 + z1) / 2.0), Vector3(x1 - x0, 0.3, z1 - z0), mat)


func _build_stairwell() -> void:
	var soviet := tex_mat(T2 + "soviet_wall_albedo.png", 2.5, Color.WHITE, 0.8)
	# тёплая «метлахская» плитка вместо холодного серого бетона
	var tiles := tex_mat(T2 + "concrete_albedo.png", 2.5, Color(1.0, 0.86, 0.72), 0.9)
	var steps := tex_mat(T2 + "concrete_albedo.png", 1.2, Color(0.98, 0.88, 0.76), 0.9)
	var outside := _m("panel_facade", 6.0)
	var top := H
	var bottom := FLOOR_Y[2]
	var hh := top - bottom
	var cy := (top + bottom) / 2.0
	# шахта: стены от низа до верха
	add_box(Vector3(0.5, cy, 13.0), Vector3(0.2, hh, 4.2), soviet)            # запад
	add_box(Vector3(9.1, cy, 13.0), Vector3(0.2, hh, 4.2), soviet)            # восток
	add_box(Vector3(4.8, cy, 15.1), Vector3(8.8, hh, 0.2), soviet)            # юг
	add_box(Vector3(6.25, cy, 10.9), Vector3(5.9, hh, 0.2), soviet)           # север (за кухней)
	add_box(Vector3(1.9, bottom / 2.0, 10.9), Vector3(2.8, -bottom, 0.2), soviet)   # север под квартирой
	add_box(Vector3(1.0, H / 2.0, 10.9), Vector3(1.0, H, 0.2), soviet)          # север у нашей двери
	add_box(Vector3(4.8, top + 0.15, 13.0), Vector3(8.8, 0.3, 4.4), _m("concrete", 3.0))   # потолок
	# снаружи дом продолжается вокруг подъезда
	add_box(Vector3(4.8, cy - 0.2, 15.35), Vector3(9.2, hh + 0.4, 0.3), outside)

	_slab(0.6, 9.0, 11.0, 15.0, FLOOR_Y[2], tiles)     # пол первого этажа целиком
	# площадки этажей (x 0.6..3.6) и промежуточные (x 6.6..9.0)
	for f in 3:
		if f < 2:
			_slab(0.6, 3.6, 11.0, 15.0, FLOOR_Y[f], tiles)
		add_light(Vector3(2.0, FLOOR_Y[f] + 2.7, 13.0), Color(1, 0.92, 0.75), 0.9, 5.5)
		add_deco(Util.box(Vector3(0.3, 0.06, 0.3), Color(1, 0.95, 0.8)), Vector3(2.0, FLOOR_Y[f] + 3.1, 13.0))
		add_sign(Vector3(0.75, FLOOR_Y[f] + 2.4, 13.0), "%d ЭТАЖ" % (3 - f), 34).rotation_degrees.y = 90.0
	for f in 2:
		var mid_y: float = (FLOOR_Y[f] + FLOOR_Y[f + 1]) / 2.0
		_slab(6.6, 9.0, 11.0, 15.0, mid_y, tiles)
		add_prop(M + "window", Vector3(9.0, mid_y + WIN_BOTTOM, 13.0), Vector3(1.6, 0.05, 0.4), -90.0, false)
		add_light(Vector3(8.3, mid_y + 1.8, 13.0), Color(0.95, 0.97, 1.0), 0.8, 5.0)
		# марши: вниз по южной половине → площадка → назад по северной (между ними — пролёт 1 м)
		_flight(3.6, 6.6, 13.5, 15.0, FLOOR_Y[f], mid_y, steps)
		_flight(6.6, 3.6, 11.0, 12.5, mid_y, FLOOR_Y[f + 1], steps)
		# герань и алоэ на подоконнике, солнечный луч из окна
		add_prop("life/pot_geranium", Vector3(8.82, mid_y + WIN_BOTTOM + 0.02, 12.4), Vector3.ONE, 0.0, false)
		add_prop("life/pot_aloe" if f == 0 else "life/pot_geranium", Vector3(8.82, mid_y + WIN_BOTTOM + 0.02, 13.6), Vector3.ONE, 40.0, false)
		var beam := SpotLight3D.new()
		beam.position = Vector3(10.8, mid_y + 3.4, 13.0)
		add_child(beam)
		beam.look_at(Vector3(7.2, mid_y, 13.0))
		beam.light_color = Color(1.0, 0.86, 0.62)
		beam.light_energy = 5.0
		beam.spot_range = 9.0
		beam.spot_angle = 22.0
		beam.light_volumetric_fog_energy = 4.0   # окно нарисовано на глухой стене — луч без теней «проходит» сквозь неё

	# --- 3 этаж (наш)
	add_prop(V3 + "neighbor_door", Vector3(0.62, FLOOR_Y[0], 13.6), Vector3.ONE, 90.0, false)
	add_bueno_line(Vector3(4.0, -0.2, 14.25), Vector3(6.2, -1.4, 14.25), 4)
	# прыжок в пролёт: золотой Bueno висит посередине «колодца»
	add_bueno(Vector3(5.1, -2.6, 13.0), true)
	add_sign(Vector3(5.1, 1.2, 13.0), "↓ прыгни в пролёт ↓", 22)
	# промежуточная 3→2: окно, изолента на подоконнике, тараканы
	add_item("tape", Vector3(8.75, -1.625 + 1.0, 13.0))
	_add_tutorial_roach(Vector3(7.6, -1.3, 12.0))
	_add_tutorial_roach(Vector3(7.8, -1.3, 14.2))
	# --- 2 этаж: у соседей ремонт
	add_prop(V3 + "neighbor_door", Vector3(0.62, FLOOR_Y[1], 12.2), Vector3.ONE, 90.0, false)
	add_prop(V3 + "neighbor_door", Vector3(1.9, FLOOR_Y[1], 14.98), Vector3.ONE, 180.0, false)
	add_prop(V3 + "paint_buckets", Vector3(1.2, FLOOR_Y[1], 14.3), Vector3(0.7, 0.4, 0.5), 0.0)
	add_prop(V3 + "wood_planks", Vector3(2.4, FLOOR_Y[1], 11.5), Vector3(3.0, 0.15, 0.7), 0.0)
	add_item("nails", Vector3(1.5, FLOOR_Y[1] + 0.3, 13.0), 2)
	add_sign(Vector3(1.9, FLOOR_Y[1] + 2.5, 14.9), "ТИШИНА! ИДЁТ РЕМОНТ", 26)
	var sosed := add_normis(Vector3(2.6, FLOOR_Y[1] + 1.0, 13.6), "", Color(0.55, 0.15, 0.15))
	sosed.hp = 4.0
	sosed.max_hp = 4.0
	sosed.chase_radius = 7.0
	add_checkpoint(Vector3(2.0, FLOOR_Y[1] + 1.2, 13.0), Vector3(2.8, 2.4, 3.6))
	add_bueno_line(Vector3(6.2, -4.0, 14.25), Vector3(4.0, -5.2, 14.25), 4)
	# --- 1 этаж: почтовые ящики, пацаны у выхода
	add_prop(M + "mailboxes", Vector3(0.75, FLOOR_Y[2] + 1.4, 12.6), Vector3.ONE, 90.0, false)
	add_prop(M + "radiator", Vector3(3.3, FLOOR_Y[2], 14.85), Vector3(0.8, 0.7, 0.1), 180.0)
	for p in [Vector3(1.4, FLOOR_Y[2] + 1.0, 14.0), Vector3(3.0, FLOOR_Y[2] + 1.0, 12.0)]:
		var e := add_normis(p, "", Color(0.2, 0.25, 0.5))
		e.chase_radius = 6.0
	add_item("seeds", Vector3(2.2, FLOOR_Y[2] + 0.3, 11.6))
	# доска объявлений над батареей, рисунок мелом под лестницей, кошка Мурка на площадке
	Life.mural(self, "notices.png", Vector3(3.3, FLOOR_Y[2] + 1.75, 14.97), Vector2(1.2, 0.8), 180.0)
	Life.wall_chalk(self, "heart", Vector3(7.8, FLOOR_Y[2] + 0.85, 14.97), Vector2(1.1, 1.1), 180.0)
	Life.wall_chalk(self, "doodles", Vector3(8.97, FLOOR_Y[2] + 0.8, 12.6), Vector2(2.0, 1.0), -90.0)
	var mid1: float = (FLOOR_Y[1] + FLOOR_Y[2]) / 2.0
	add_prop("life/cat_sleep", Vector3(8.3, mid1, 14.45), Vector3.ONE, 160.0, false)
	add_sign(Vector3(8.0, mid1 + 1.3, 14.95), "МУРКА СПИТ. НЕ БУДИТЬ!", 18).rotation_degrees.y = 180.0
	# выход: дверь подъезда в южной стене
	add_prop(V3 + "neighbor_door", Vector3(1.5, FLOOR_Y[2], 14.98), Vector3.ONE, 180.0, false)
	add_sign(Vector3(1.5, FLOOR_Y[2] + 2.45, 14.9), "ВЫХОД ВО ДВОР", 30)
	add_trigger(Vector3(1.5, FLOOR_Y[2] + 1.0, 14.4), Vector3(1.4, 2.0, 1.0),
		func(_p: Node) -> void: complete_level("КВАРТИРА ПРОЙДЕНА!"))
