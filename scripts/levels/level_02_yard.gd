extends "res://scripts/core/level_base.gd"
## Уровень 2 — Двор. Ясный день. Тома выходит из подъезда и идёт к арке в дальнем доме.
## Паркур по гаражам, гринд по теплотрассе, детская площадка, пацаны во дворе,
## гном пролезает под «Жигули» на кирпичах. У арки — мини-босс «Апашка», после неё — палка и выход.
##
## План (метры, -Z — север):
##   Дом Томы       z = -32 (фасад на юг), подъезд на x = 0
##   Дом с аркой    z = +36 (фасад на север), арка x -2.2..2.2
##   Теплотрасса    x = -30, гаражи x = +30, площадка (-12, 4), «Жигули» на кирпичах (10, -6)
##   Гаражный кооператив  z 44..94, x -11..11 (ряды гаражей по бокам)
##   Стройка        z 98..140, x -20..20; остановка — z 147

const BossApashka = preload("res://scripts/enemies/boss_apashka.gd")
const WeaponPickup = preload("res://scripts/objects/weapon_pickup.gd")

const T2 := "res://assets/textures/v2/"
const Y := "yard/"
const L := "life/"
const BALCONIES := ["life/balcony_pink", "life/balcony_mint", "life/balcony_sun", "life/balcony_sky",
		"life/balcony_white", "yard/balcony"]

var boss: CharacterBody3D
var _gate: StaticBody3D
var _swing: Node3D
var _objective: Node3D
var _ambush_left := 0
var _ambush_started := false
var _ambush_walls: Array = []


func _init() -> void:
	level_id = "yard"
	level_title = "2. Двор"
	environment_preset = "day"
	spawn_position = Vector3(0, 1.0, -22)
	spawn_yaw = PI


func build() -> void:
	_build_ground()
	_build_buildings()
	_build_garages()
	_build_heating_pipe()
	_build_playground()
	_build_car()
	_build_boss_area()
	_build_props()
	_build_garage_alley()
	_build_construction()
	_build_life()
	map_rect = Rect2(-48, -40, 96, 192)
	map_height = 70.0


func after_spawn() -> void:
	hud.show_message("Двор. Выход на улицу — через арку в дальнем доме", 4.0)


func _m(name: String, tile := 2.0, rough := 0.85) -> Material:
	return tex_mat(T2 + name + "_albedo.png", tile, Color.WHITE, rough)


# ================================================================ земля

func _build_ground() -> void:
	var asphalt := _m("asphalt", 4.0, 0.9)
	var grass := _m("grass", 3.0, 0.95)
	var curb := Util.make_mat(Color(0.78, 0.77, 0.74))
	add_box(Vector3(0, -0.5, 0), Vector3(110, 1, 110), asphalt)
	add_box(Vector3(0, -0.5, 102), Vector3(60, 1, 94), asphalt)
	# газоны с бордюрами (чуть выше асфальта)
	for spec in [[Vector3(-12, 0, 4), Vector2(20, 18)], [Vector3(14, 0, 12), Vector2(14, 12)],
			[Vector3(-24, 0, -18), Vector2(16, 10)], [Vector3(20, 0, -20), Vector2(10, 8)],
			[Vector3(-18, 0, 24), Vector2(18, 8)]]:
		var c: Vector3 = spec[0]
		var s: Vector2 = spec[1]
		add_box(c + Vector3(0, 0.06, 0), Vector3(s.x, 0.12, s.y), grass)
		for side in [-1, 1]:
			add_deco(_curb(Vector3(s.x + 0.3, 0.16, 0.15), curb), c + Vector3(0, 0.08, side * (s.y / 2 + 0.07)))
			add_deco(_curb(Vector3(0.15, 0.16, s.y + 0.3), curb), c + Vector3(side * (s.x / 2 + 0.07), 0.08, 0))
	# разметка парковки
	for i in 6:
		add_deco(Util.box(Vector3(0.12, 0.01, 5.0), Color(0.95, 0.95, 0.9)), Vector3(6 + i * 2.8, 0.005, -19))


func _hidden_box(pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> StaticBody3D:
	## невидимая коллизия под 3D-модель
	var b := add_box(pos, size, Color.WHITE, rot)
	b.get_child(0).visible = false
	return b


func _curb(size: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = m
	mi.mesh = bm
	return mi


# ================================================================ дома

func _accent_box(pos: Vector3, size: Vector3, m: Material) -> void:
	add_deco(_curb(size, m), pos)


func _multi_box(points: Array, size: Vector3, m: Material) -> MultiMeshInstance3D:
	## Много одинаковых коробок (штакетник, столбики) — одной отрисовкой.
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = points.size()
	for i in points.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, points[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)
	return mi


func _panelka(center: Vector3, length: float, facing: float, floors := 5, arch := false,
		tint := Color.WHITE, accent := Color(0.85, 0.45, 0.38), mural_x := INF) -> void:
	## Хрущёвка: длина length, глубина 12, этаж 2.8 м. Фасад смотрит в facing (+1 → +Z, -1 → -Z).
	## tint — пастельный цвет фасада (как перекрашенные дома в Алматы), accent — цоколь, карниз и полосы.
	var fh := 2.8
	var h := floors * fh + 0.6
	var depth := 12.0
	var facade := tex_mat(T2 + "panel_facade_albedo.png", 6.0, tint, 0.9)
	var acc := Util.make_mat(accent, false)
	if arch:
		var half := length / 2.0
		add_box(center + Vector3(-(half + 2.2) / 2.0, h / 2, 0), Vector3(half - 2.2, h, depth), facade)
		add_box(center + Vector3((half + 2.2) / 2.0, h / 2, 0), Vector3(half - 2.2, h, depth), facade)
		add_box(center + Vector3(0, (h + 4.6) / 2.0, 0), Vector3(4.4, h - 4.6, depth), facade)
		add_box(center + Vector3(0, -0.2, 0), Vector3(4.4, 0.4, depth), _m("asphalt", 4.0))
		add_light(center + Vector3(0, 4.0, 0), Color(1, 0.92, 0.8), 1.2, 7.0)
	else:
		add_box(center + Vector3(0, h / 2, 0), Vector3(length, h, depth), facade)
	# крыша, цоколь и карниз в цвет акцента
	add_box(center + Vector3(0, h + 0.15, 0), Vector3(length + 0.4, 0.3, depth + 0.4), Util.make_mat(Color(0.42, 0.36, 0.34)))
	_accent_box(center + Vector3(0, 0.3, 0), Vector3(length + 0.05, 0.6, depth + 0.05), Util.make_mat(accent.darkened(0.2), false))
	_accent_box(center + Vector3(0, h - 0.22, 0), Vector3(length + 0.1, 0.44, depth + 0.1), acc)
	var face_z := center.z + facing * (depth / 2.0 + 0.02)
	var rot := 0.0 if facing > 0 else 180.0
	var cols := int(length / 3.2)
	for f in floors:
		for c in cols:
			var x := center.x - length / 2.0 + 1.6 + c * 3.2
			if arch and absf(x - center.x) < 3.0 and f < 2:
				continue
			if absf(x - mural_x) < 6.5 and f >= 1:
				continue
			var y := 0.6 + f * fh + 1.55
			add_instanced(Y + "window_frame", Vector3(x, y, face_z), rot)
			var k := c * 7 + f * 3
			if f > 0 and (c * 3 + f * 5) % 4 == 0:
				add_instanced(BALCONIES[(c + f * 2) % BALCONIES.size()], Vector3(x, y - 0.95, face_z), rot)
			elif k % 11 == 0:
				add_instanced(L + "ac_unit", Vector3(x + 1.05, y + 0.55, face_z), rot)
			elif k % 13 == 5 and f >= 2:
				add_instanced(L + "sat_dish", Vector3(x - 1.1, y + 0.6, face_z), rot + 20.0)
	# вертикальные полосы-акценты между окнами
	for c in range(1, cols, 4):
		var sx := center.x - length / 2.0 + 1.6 + c * 3.2 + 1.6
		if arch and absf(sx - center.x) < 3.5:
			continue
		if absf(sx - mural_x) < 7.0:
			continue
		_accent_box(Vector3(sx, (0.6 + h - 0.44) / 2.0, face_z + facing * 0.04), Vector3(0.9, h - 1.04, 0.08), acc)


func _side_panelka(center: Vector3, length: float, facing_x: float, floors := 5,
		tint := Color.WHITE, accent := Color(0.4, 0.6, 0.85)) -> void:
	## Дом вдоль оси Z (боковая сторона двора), фасад смотрит в facing_x (+1 → +X).
	var fh := 2.8
	var h := floors * fh + 0.6
	add_box(center + Vector3(0, h / 2, 0), Vector3(12, h, length), tex_mat(T2 + "panel_facade_albedo.png", 6.0, tint, 0.9))
	add_box(center + Vector3(0, h + 0.15, 0), Vector3(12.4, 0.3, length + 0.4), Util.make_mat(Color(0.42, 0.36, 0.34)))
	var acc := Util.make_mat(accent, false)
	_accent_box(center + Vector3(0, 0.3, 0), Vector3(12.05, 0.6, length + 0.05), Util.make_mat(accent.darkened(0.2), false))
	_accent_box(center + Vector3(0, h - 0.22, 0), Vector3(12.1, 0.44, length + 0.1), acc)
	var face_x := center.x + facing_x * 6.02
	var rot := 90.0 if facing_x > 0 else -90.0
	var cols := int(length / 3.2)
	for f in floors:
		for c in cols:
			var z := center.z - length / 2.0 + 1.6 + c * 3.2
			var y := 0.6 + f * fh + 1.55
			add_instanced(Y + "window_frame", Vector3(face_x, y, z), rot)
			var k := c * 5 + f * 7
			if f > 0 and (c * 3 + f * 5) % 4 == 1:
				add_instanced(BALCONIES[(c * 2 + f) % BALCONIES.size()], Vector3(face_x, y - 0.95, z), rot)
			elif k % 11 == 3:
				add_instanced(L + "ac_unit", Vector3(face_x, y + 0.55, z - facing_x * 1.05), rot)
	for c in range(2, cols, 4):
		var sz := center.z - length / 2.0 + 1.6 + c * 3.2 + 1.6
		_accent_box(Vector3(face_x + facing_x * 0.04, (0.6 + h - 0.44) / 2.0, sz), Vector3(0.08, h - 1.04, 0.9), acc)


func _build_buildings() -> void:
	_panelka(Vector3(0, 0, -32), 60.0, 1, 5, false, Color(1.0, 0.8, 0.68), Color(0.93, 0.42, 0.38))   # персиковый, Томин
	add_prop(Y + "entrance_canopy", Vector3(0, 2.4, -25.98), Vector3.ONE, 0.0, false)
	add_box(Vector3(0, 1.2, -26.05), Vector3(2.3, 2.4, 0.2), Color(0.3, 0.22, 0.16))   # коллизия двери
	add_sign(Vector3(0, 3.0, -25.9), "ПОДЪЕЗД 3", 40)
	add_prop(Y + "bench", Vector3(-2.6, 0, -24.8), Vector3(1.9, 0.9, 0.55), 0.0)
	add_prop(Y + "bench", Vector3(2.6, 0, -24.8), Vector3(1.9, 0.9, 0.55), 0.0)
	_panelka(Vector3(0, 0, 36), 64.0, -1, 5, true, Color(0.74, 0.94, 0.85), Color(0.12, 0.62, 0.6), 19.0)   # мятный, с муралом
	Life.mural(self, "mural.png", Vector3(19.0, 8.7, 29.95), Vector2(12.0, 11.0), 180.0)
	add_sign(Vector3(0, 5.2, 29.9), "АРКА → НА УЛИЦУ", 48)
	# боковые дома, замыкающие двор
	_side_panelka(Vector3(-47, 0, 2), 56.0, 1, 5, Color(1.0, 0.93, 0.66), Color(0.95, 0.6, 0.15))    # лимонный
	_side_panelka(Vector3(47, 0, 2), 56.0, -1, 5, Color(0.8, 0.85, 1.0), Color(0.35, 0.5, 0.95))     # голубой
	# граница двора: низкий крашеный заборчик палисадника + невидимая стена повыше
	var fence := Util.make_mat(Color(0.2, 0.6, 0.45), false)
	for x in [-37.0, 37.0]:
		_accent_box(Vector3(x, 0.55, 2), Vector3(0.06, 0.08, 56), fence)
		_accent_box(Vector3(x, 1.05, 2), Vector3(0.14, 0.08, 56), fence)
		var pts := []
		for z in range(-26, 31, 1):
			pts.append(Vector3(x, 0.55, z))
		_multi_box(pts, Vector3(0.06, 1.1, 0.06), fence)
		_hidden_box(Vector3(x, 2.0, 2), Vector3(0.3, 4.0, 56))


# ================================================================ гаражи (паркур)

func _build_garages() -> void:
	var kinds := ["garage_blue", "garage_green", "garage_brown"]
	for i in 6:
		var z := -14.0 + i * 3.1
		add_prop(Y + kinds[i % 3], Vector3(31.5, 0, z), Vector3(3.0, 2.56, 6.0), -90.0)
		add_bueno(Vector3(31.5, 3.2, z))
	add_prop(Y + "trash_container", Vector3(27.6, 0, -18.0), Vector3(1.3, 1.3, 1.0), -90.0)
	# кирпичный сарай в конце — выше гаражей; полочка для подъёма
	add_box(Vector3(31.5, 2.0, 6.3), Vector3(3.4, 4.0, 3.4), _m("brick", 2.5))
	add_box(Vector3(31.5, 4.08, 6.3), Vector3(3.6, 0.16, 3.6), Util.make_mat(Color(0.3, 0.3, 0.32)))
	add_bueno(Vector3(31.5, 5.0, 6.3), true)
	add_sign(Vector3(28.5, 3.6, -14.5), "ГАРАЖИ: с мусорки на крыши", 30)
	for p in [Vector3(24, 1, -8), Vector3(23, 1, 2)]:
		add_normis(p, "пацан", Color(0.2, 0.25, 0.5))


# ================================================================ теплотрасса (рельса)

func _build_heating_pipe() -> void:
	var pts := [Vector3(-33, 1.0, -22), Vector3(-30, 1.0, -12), Vector3(-30, 1.0, -7),
			Vector3(-30, 4.4, -3), Vector3(-30, 4.4, 1), Vector3(-30, 1.0, 5),
			Vector3(-30, 1.0, 14), Vector3(-26, 1.0, 22)]
	add_rail(pts, Color(0.86, 0.87, 0.9), 0.42, false)
	# опоры каждые ~3 м под трубой на высоте 1 м, высокие — под П-образной аркой
	for z in [-19.0, -16.0, -13.0, -10.0, 8.0, 11.0, 14.0]:
		add_prop(Y + "pipe_support", Vector3(-30 if z < 15 else -28.5, 0, z), Vector3.ONE, 90.0, false)
	for z in [-3.0, 1.0]:
		var post := Util.box(Vector3(0.25, 4.2, 0.25), Color(0.62, 0.6, 0.56))
		add_deco(post, Vector3(-30, 2.1, z))
	add_bueno_line(Vector3(-30, 1.9, -11), Vector3(-30, 1.9, 13), 9)
	add_bueno(Vector3(-30, 5.6, -1), true)
	add_box(Vector3(-33, 0.35, -23.5), Vector3(1.2, 0.7, 1.2), Util.make_mat(Color(0.55, 0.53, 0.5)))   # ступенька
	add_sign(Vector3(-31, 2.5, -19), "ТЕПЛОТРАССА: запрыгни и скользи", 32)


# ================================================================ детская площадка

func _build_playground() -> void:
	var c := Vector3(-12, 0.12, 4)
	add_box(c + Vector3(0, 0.01, 0), Vector3(12, 0.04, 10), _m("rubber", 2.0, 0.9))
	add_prop(Y + "slide", c + Vector3(0, 0, -1), Vector3.ONE, 0.0, false)
	_hidden_box(c + Vector3(0, 1.5, -1), Vector3(1.2, 0.1, 1.2))                         # площадка горки
	_hidden_box(c + Vector3(0, 0.78, -2.55), Vector3(0.6, 0.06, 2.6), Vector3(-33, 0, 0))   # скат
	add_bueno(c + Vector3(0, 3.6, -1), true)   # на крыше горки
	add_prop(Y + "swing_frame", c + Vector3(4.2, 0, 1.0), Vector3.ONE, 90.0, false)
	_swing = add_prop(Y + "swing_seat", c + Vector3(4.2, 2.45, 1.0), Vector3.ONE, 90.0, false)
	add_prop(Y + "sandbox", c + Vector3(-4, 0, 2.5), Vector3(3, 0.3, 3))
	add_prop(Y + "carousel", c + Vector3(-3.5, 0, -2.5), Vector3(2.0, 0.38, 2.0))
	add_bueno_line(c + Vector3(-5, 0.8, 2.5), c + Vector3(-3, 0.8, 2.5), 3)
	add_prop(Y + "bench", c + Vector3(0, 0, 4.6), Vector3(1.9, 0.9, 0.55), 180.0)
	add_sign(c + Vector3(0, 4.2, -1), "ДЕТСКАЯ ПЛОЩАДКА", 36)
	add_normis(c + Vector3(3, 1, 4), "пацан", Color(0.55, 0.15, 0.15))


# ================================================================ «Жигули» на кирпичах (гном пролезает)

func _build_car() -> void:
	var c := Vector3(10, 0, -6)
	add_prop(Y + "lada", c + Vector3(0, 0.42, 0), Vector3.ONE, 0.0, false)
	# коллизия — только кузов (высоко), чтобы гном пролез снизу
	_hidden_box(c + Vector3(0, 1.3, 0), Vector3(1.62, 1.1, 4.2))
	var brick := _m("brick", 1.0, 0.9)
	for x in [-0.62, 0.62]:
		for z in [-1.35, 1.35]:
			add_box(c + Vector3(x, 0.24, z), Vector3(0.28, 0.48, 0.28), brick)
	add_bueno(c + Vector3(0, 0.35, -0.5), true)
	add_sign(c + Vector3(0, 2.6, 0), "под машиной что-то блестит... (Q — гном)", 26)
	# обычные машины на парковке
	add_prop(Y + "lada_red", Vector3(7.4, 0, -19), Vector3(1.62, 1.45, 4.1), 0.0)
	add_prop(Y + "lada_blue", Vector3(13.0, 0, -19), Vector3(1.62, 1.45, 4.1), 180.0)


# ================================================================ Апашка и арка

func _build_boss_area() -> void:
	add_prop(Y + "bench", Vector3(-4, 0, 25.2), Vector3(1.9, 0.9, 0.55), 180.0)
	boss = BossApashka.new()
	boss.position = Vector3(-4, 1.0, 26.5)
	add_child(boss)
	boss.said.connect(hud.show_message)
	boss.hp_changed.connect(hud.set_boss_hp)
	boss.defeated.connect(_on_boss_defeated)

	_gate = add_box(Vector3(0, 2.3, 30.3), Vector3(4.4, 4.6, 0.4), Color(1, 0.3, 0.3))
	_gate.get_child(0).visible = false
	add_trigger(Vector3(0, 1.5, 20), Vector3(16, 3, 6), _on_enter_arena)
	add_checkpoint(Vector3(0, 1.5, 16), Vector3(10, 3, 3))
	_objective = add_objective(Vector3(-4, 0, 26))


func _on_enter_arena(_p: Node) -> void:
	hud.show_boss("АПАШКА У ПОДЪЕЗДА", BossApashka.MAX_HP, BossApashka.TIER, BossApashka.LEVEL)
	if story:
		await story.play("yard.boss")
	boss.activate()


func _on_boss_defeated() -> void:
	hud.hide_boss()
	Game.add_bueno(10)
	var stick := WeaponPickup.new()
	stick.position = boss.global_position + Vector3(1.5, 0, 0)
	add_child(stick)
	_gate.queue_free()
	await get_tree().create_timer(2.5).timeout
	if is_instance_valid(boss):
		boss.queue_free()
	hud.show_message("Иди в арку — за ней гаражи", 4.0)
	if is_instance_valid(_objective):
		_objective.position = Vector3(0, 0, 50)


# ================================================================ мелочи

func _build_props() -> void:
	# мусорка с оградой
	for x in [16.0, 17.6]:
		add_prop(Y + "trash_container", Vector3(x, 0, 21.5), Vector3(1.3, 1.3, 1.0), 180.0)
	for i in 3:
		add_prop(Y + "fence_segment", Vector3(14.6 + i * 2.0, 0, 22.4), Vector3.ONE, 0.0, false)
	for p in [Vector3(14.8, 0.6, 19.5), Vector3(15.9, 0.6, 19.5), Vector3(15.3, 1.8, 19.5)]:
		add_crate(p, 1.0, Color(0.72, 0.55, 0.34))
	# деревья, кусты
	var trees := [["tree_poplar", Vector3(-22, 0.12, -18)], ["tree_birch", Vector3(-19, 0.12, -21)], ["tree_round", Vector3(-27, 0.12, -16)],
		["tree_birch", Vector3(18, 0.12, 14)], [L + "blossom_tree", Vector3(9.5, 0.12, 9)], ["tree_poplar", Vector3(20, 0.12, -22)],
		[L + "apple_tree", Vector3(-20, 0.12, 25)], [L + "blossom_tree", Vector3(-14, 0.12, 23)], ["tree_poplar", Vector3(-5, 0.12, 12)],
		["tree_birch", Vector3(-20, 0.12, 9)], [L + "apple_tree", Vector3(6, 0.12, 15)], [L + "blossom_tree", Vector3(-25, 0.12, -14)]]
	for t in trees:
		_tree(t[0], t[1])
	for p in [Vector3(-8, 0.12, -24), Vector3(8, 0.12, -24), Vector3(-26, 0.12, 22), Vector3(12, 0.12, 16), Vector3(-17, 0.12, -14)]:
		var b := add_prop(Y + "bush", p, Vector3.ONE, randf() * 360.0, false)
		Life.sway(self, b.get_child(0), 2.0, 1.4)
	# фонари вдоль дороги
	for p in [Vector3(-6, 0, -16), Vector3(6, 0, 2), Vector3(-6, 0, 18), Vector3(22, 0, 0)]:
		add_prop(Y + "streetlamp", p, Vector3(0.3, 6.5, 0.3), 90.0)
	add_bueno_line(Vector3(0, 0.8, -18), Vector3(0, 0.8, 10), 8)


func _tree(model: String, pos: Vector3) -> Node3D:
	## Дерево с коллизией ствола; крона качается на ветру.
	var path := model if model.begins_with(L) else Y + model
	var root := add_prop(path, pos, Vector3(0.6, 6.0, 0.6), randf() * 360.0)
	Life.sway(self, root.get_child(root.get_child_count() - 1), 1.3, 0.9)
	return root


func _process(delta: float) -> void:
	if _swing:
		_swing.rotation.x = sin(Time.get_ticks_msec() * 0.0022) * 0.5


# ================================================================ живость: цветы, мел, птицы, горы

func _strip(center: Vector3, size: Vector2, kinds: Array, density := 3.0) -> void:
	## Газон-палисадник: трава с бордюром + цветы/травинки.
	var grass := _m("grass", 3.0, 0.95)
	var curb := Util.make_mat(Color(0.86, 0.84, 0.8))
	add_box(center + Vector3(0, 0.06, 0), Vector3(size.x, 0.12, size.y), grass)
	for side in [-1, 1]:
		add_deco(_curb(Vector3(size.x + 0.3, 0.16, 0.15), curb), center + Vector3(0, 0.08, side * (size.y / 2 + 0.07)))
		add_deco(_curb(Vector3(0.15, 0.16, size.y + 0.3), curb), center + Vector3(side * (size.x / 2 + 0.07), 0.08, 0))
	_bloom(center + Vector3(0, 0.12, 0), size - Vector2(0.4, 0.4), kinds, density)


func _bloom(center: Vector3, size: Vector2, kinds: Array, density := 1.5) -> void:
	## Цветы и трава на уже существующем газоне. Длинные газоны режем на куски — для отсечения по дальности.
	var chunks := maxi(1, int(maxf(size.x, size.y) / 16.0))
	var along_x := size.x >= size.y
	for i in chunks:
		var csize := Vector2(size.x / chunks, size.y) if along_x else Vector2(size.x, size.y / chunks)
		var off := Vector3((i + 0.5) * csize.x - size.x / 2.0, 0, 0) if along_x else Vector3(0, 0, (i + 0.5) * csize.y - size.y / 2.0)
		var n := int(csize.x * csize.y * density)
		if Game.quality == 0:
			n = n * 6 / 10
		Life.flowers(self, center + off, csize, maxi(n, 4), kinds)


func _tire(model: String, pos: Vector3) -> void:
	add_prop(L + model, pos, Vector3.ONE, randf() * 360.0, false)
	Life.flower_ring(self, pos + Vector3(0, 0.21, 0), 0.36, 9, Life.BED)


func _build_life() -> void:
	# --- плиточная дорожка от подъезда до арки
	add_box(Vector3(0, -0.04, 1.95), Vector3(3.2, 0.1, 55.7), _m("paving", 2.0, 0.8))
	# --- палисадники вдоль домов
	_strip(Vector3(-15.8, 0, -24.55), Vector2(24.4, 2.7), Life.BED, 3.0)     # у Томиного подъезда
	_strip(Vector3(9.05, 0, -24.55), Vector2(10.9, 2.7), Life.BED, 3.0)
	_strip(Vector3(20.5, 0, 28.35), Vector2(21.0, 3.1), Life.BED, 2.5)       # у дома с аркой
	_strip(Vector3(-39.0, 0, 2.0), Vector2(3.8, 54.0), Life.MEADOW + Life.BED, 2.5)   # за заборчиками
	_strip(Vector3(39.0, 0, 2.0), Vector2(3.8, 54.0), Life.MEADOW + Life.BED, 2.5)
	for spec in [["lilac_bush", Vector3(-12, 0.12, -24.6)], ["lilac_bush", Vector3(-22, 0.12, -24.6)], ["lilac_bush", Vector3(12, 0.12, -24.6)],
			["lilac_bush", Vector3(-39, 0.12, -16)], ["lilac_bush", Vector3(-39, 0.12, 8)], ["lilac_bush", Vector3(39, 0.12, -4)],
			["lilac_bush", Vector3(39, 0.12, 18)], ["lilac_bush", Vector3(14, 0.12, 28.4)], ["lilac_bush", Vector3(27, 0.12, 28.4)]]:
		var b := add_prop(L + spec[0], spec[1], Vector3.ONE, randf() * 360.0, false)
		Life.sway(self, b.get_child(0), 2.2, 1.3)
	for spec in [["blossom_tree", Vector3(-39, 0.12, -4)], ["apple_tree", Vector3(-39, 0.12, 20)], ["blossom_tree", Vector3(39, 0.12, 6)],
			["apple_tree", Vector3(39, 0.12, -18)], ["blossom_tree", Vector3(39, 0.12, 26)]]:
		_tree(L + spec[0], spec[1])
	# --- газоны: травинки, одуванчики, ромашки (кроме резинового покрытия площадки)
	_bloom(Vector3(-20, 0.12, 4), Vector2(3.6, 17.6), Life.MEADOW)
	_bloom(Vector3(-4, 0.12, 4), Vector2(3.6, 17.6), Life.MEADOW)
	_bloom(Vector3(-12, 0.12, -3.6), Vector2(12, 2.6), Life.MEADOW)
	_bloom(Vector3(-12, 0.12, 11.6), Vector2(12, 2.6), Life.MEADOW)
	_bloom(Vector3(14, 0.12, 12), Vector2(13.6, 11.6), Life.MEADOW)
	_bloom(Vector3(-24, 0.12, -18), Vector2(15.6, 9.6), Life.MEADOW)
	_bloom(Vector3(20, 0.12, -20), Vector2(9.6, 7.6), Life.MEADOW)
	_bloom(Vector3(-18, 0.12, 24), Vector2(17.6, 7.6), Life.MEADOW + [Life.TULIP_RED, Life.PETUNIA])
	# --- клумбы из покрышек
	_tire("tire_yellow", Vector3(-4.6, 0, -22.2))
	_tire("tire_pink", Vector3(4.6, 0, -22.2))
	_tire("tire_blue", Vector3(-6.4, 0, -22.4))
	_tire("tire_white", Vector3(6.4, 0, -22.4))
	_tire("tire_pink", Vector3(-20.5, 0.12, -3.5))
	_tire("tire_yellow", Vector3(-3.5, 0.12, 11.5))
	_tire("tire_blue", Vector3(-3.5, 0.12, -3.5))
	# --- бельё на верёвках
	var line := add_prop(L + "laundry_line", Vector3(14, 0.12, 7.6), Vector3.ONE, 0.0, false)
	for n in line.find_children("cloth_*", "", true, false):
		Life.sway(self, n as Node3D, 7.0, 2.2)
	# --- рисунки мелом
	Life.chalk(self, "heart", Vector3(5.2, 0, -15.0), Vector2(3.0, 3.0), 180.0)
	Life.chalk(self, "hopscotch", Vector3(3.4, 0, -6.0), Vector2(1.6, 3.2), 180.0)
	Life.chalk(self, "sun", Vector3(-4.6, 0, -12.0), Vector2(2.8, 2.8), 200.0)
	Life.chalk(self, "doodles", Vector3(-5.5, 0, 15.6), Vector2(4.0, 2.0), 180.0)
	# --- голуби, коты, бабочки, пух
	Life.pigeons(self, Vector3(-2.8, 0, -13.0), 7)
	Life.pigeons(self, Vector3(12.0, 0, 19.0), 6)
	Life.pigeons(self, Vector3(-10.0, 0, -21.0), 5, 1.4)
	add_prop(L + "cat_orange", Vector3(31.5, 2.56, -7.8), Vector3.ONE, -90.0, false)
	add_prop(L + "cat_black", Vector3(-3.25, 0.46, -24.75), Vector3.ONE, 10.0, false)
	add_prop(L + "cat_sleep", Vector3(10.0, 1.84, -5.6), Vector3.ONE, 30.0, false)
	Life.butterflies(self, Vector3(-12, 0.3, 4), 5, 7.0)
	Life.butterflies(self, Vector3(-14, 0.3, -24), 3, 5.0)
	Life.butterflies(self, Vector3(20, 0.3, 27), 3, 5.0)
	Life.butterflies(self, Vector3(-39, 0.3, 2), 4, 8.0)
	Life.butterflies(self, Vector3(39, 0.3, 4), 4, 8.0)
	Life.fluff(self, 70 if Game.quality > 0 else 35)
	# --- горы Алатау на горизонте (на юг — туда, куда идёт Тома)
	Life.mountains(self, Vector3(0, 0, 40), 620.0, -80.0, 80.0, 120.0, 11, false, Color(0.3, 0.5, 0.48), 0.35)
	Life.mountains(self, Vector3(0, 0, 40), 760.0, -85.0, 85.0, 300.0, 3, true, Color(0.36, 0.42, 0.68), 0.3)
	# --- кооператив и стройка: сорняки, одуванчики, голуби, коты
	for x in [-6.75, 6.75]:
		_bloom(Vector3(x, 0, 69.0), Vector2(0.6, 50.0), Life.WEEDS, 2.5)
	_tire("tire_white", Vector3(-4.4, 0, 46.2))
	_tire("tire_yellow", Vector3(-4.4, 0, 49.8))
	Life.pigeons(self, Vector3(-3.5, 0, 52.0), 6)
	add_prop(L + "cat_orange", Vector3(-10.0, 2.56, 66.0), Vector3.ONE, 90.0, false)
	add_prop(L + "cat_sleep", Vector3(10.0, 2.56, 52.0), Vector3.ONE, 0.0, false)
	for spec in [[Vector3(-20.2, 0.03, 119), Vector2(1.2, 40)], [Vector3(20.2, 0.03, 119), Vector2(1.2, 40)],
			[Vector3(-11, 0.03, 98.8), Vector2(16, 1.2)], [Vector3(11, 0.03, 98.8), Vector2(16, 1.2)],
			[Vector3(-11, 0.03, 139.2), Vector2(16, 1.2)], [Vector3(11, 0.03, 139.2), Vector2(16, 1.2)]]:
		_bloom(spec[0], spec[1], Life.WEEDS, 2.0)
	Life.pigeons(self, Vector3(-11.0, 3.5, 118.0), 5, 1.5)
	Life.butterflies(self, Vector3(14, 0.3, 112), 3, 6.0)
	_tire("tire_pink", Vector3(-4.0, 0, 145.0))
	_tire("tire_blue", Vector3(4.0, 0, 145.0))
	_tree(L + "blossom_tree", Vector3(-8.0, 0, 146.0))
	_tree(L + "apple_tree", Vector3(8.0, 0, 147.5))


# ================================================================ гаражный кооператив (за аркой)

func _build_garage_alley() -> void:
	var kinds := ["garage_blue", "garage_green", "garage_brown"]
	# ряды гаражей воротами к проезду; посередине ряда — разрыв (проход за гаражи)
	for i in 16:
		var z := 45.0 + i * 3.1
		if i == 7:
			continue
		add_prop(Y + kinds[(i + 1) % 3], Vector3(-10.0, 0, z), Vector3(3.0, 2.56, 6.0), 90.0)
		add_prop(Y + kinds[i % 3], Vector3(10.0, 0, z), Vector3(3.0, 2.56, 6.0), -90.0)
		if i % 3 == 1:
			add_bueno(Vector3(10.0, 3.2, z))
		if i % 4 == 2:
			add_bueno(Vector3(-10.0, 3.2, z))
	# задние стены кооператива
	add_box(Vector3(-13.6, 1.5, 69), Vector3(0.3, 3.0, 52), _m("brick", 2.5))
	add_box(Vector3(13.6, 1.5, 69), Vector3(0.3, 3.0, 52), _m("brick", 2.5))
	# «двухэтажный» гараж-сарай: с крыш гаражей — на него, там золотой Bueno и кусок трубы
	add_box(Vector3(10.0, 2.56 + 1.5, 82.0), Vector3(5.6, 3.0, 3.0), _m("brick", 2.5))
	add_box(Vector3(10.0, 5.6, 82.0), Vector3(5.8, 0.16, 3.2), Util.make_mat(Color(0.3, 0.3, 0.32)))
	add_box(Vector3(10.0, 3.06, 78.9), Vector3(1.0, 1.0, 1.0), Color(0.72, 0.55, 0.34))
	add_bueno(Vector3(10.0, 6.6, 82.0), true)
	add_item("pipe_part", Vector3(11.0, 5.9, 82.4))
	# на крышу ряда — с бочки и ящиков
	add_box(Vector3(7.3, 0.6, 46.0), Vector3(1.2, 1.2, 1.2), Color(0.55, 0.42, 0.3))
	add_box(Vector3(6.6, 0.4, 47.6), Vector3(0.9, 0.8, 0.9), Color(0.6, 0.46, 0.32))
	add_sign(Vector3(7.0, 3.6, 46.0), "по крышам гаражей ↑", 26)
	# ларёк у въезда
	add_prop("v3/kiosk", Vector3(-6.6, 0, 48.0), Vector3(3.0, 2.6, 2.2), 90.0)
	add_sign(Vector3(-5.4, 2.45, 48.0), "ПРОДУКТЫ 24", 30)
	add_item("seeds", Vector3(-5.2, 0.3, 46.4))
	# болты и машины на ремонте
	add_prop(Y + "lada_blue", Vector3(4.0, 0, 58.0), Vector3(1.62, 1.45, 4.1), 15.0)
	add_item("bolts", Vector3(5.6, 0.3, 56.5), 2)
	add_item("bolts", Vector3(-8.0, 0.3, 88.0))
	add_prop(Y + "trash_container", Vector3(-7.0, 0, 76.0), Vector3(1.3, 1.3, 1.0), 90.0)
	for p in [Vector3(-4, 0, 52), Vector3(5, 0, 74), Vector3(-3, 0, 90)]:
		add_prop(Y + "streetlamp", p, Vector3(0.3, 6.5, 0.3), 90.0)
	add_bueno_line(Vector3(0, 0.8, 44), Vector3(0, 0.8, 58), 6)
	add_checkpoint(Vector3(0, 1.5, 46), Vector3(8, 3, 3))
	# засада пацанов посреди кооператива
	add_trigger(Vector3(0, 1.5, 64), Vector3(14, 3, 4), _on_ambush)
	add_sign(Vector3(0, 4.0, 70), "ГАРАЖНЫЙ КООПЕРАТИВ «РАССВЕТ»", 34)


func _on_ambush(_p: Node) -> void:
	if _ambush_started:
		return
	_ambush_started = true
	hud.show_big("ПАЦАНЫ С РАЙОНА", 1.6)
	hud.show_message("«Э, слышь! Есть позвонить?» — отбивайся! Перекат от ударов, E — лечиться за Bueno", 4.5)
	# проезд перекрыт с двух сторон, пока все не лягут
	for z in [61.0, 79.0]:
		var w := add_box(Vector3(0, 1.5, z), Vector3(14, 3, 0.3), Color.WHITE)
		w.get_child(0).visible = false
		_ambush_walls.append(w)
	for spec in [[Vector3(-3, 1, 72), Color(0.2, 0.25, 0.5)], [Vector3(3, 1, 73), Color(0.55, 0.15, 0.15)],
			[Vector3(0, 1, 76), Color(0.1, 0.1, 0.12)], [Vector3(-5, 1, 68), Color(0.55, 0.15, 0.15)]]:
		var e := add_normis(spec[0], "", spec[1], 1.0, "repair_worker" if spec[1].r > 0.3 else "")
		e.chase_radius = 20.0
		e.speed_chase = 4.4
		e.damage = 15.0
		e._calm = 0.6
		_ambush_left += 1
		e.defeated.connect(_on_ambush_dead)


func _on_ambush_dead() -> void:
	_ambush_left -= 1
	if _ambush_left > 0:
		return
	for w in _ambush_walls:
		if is_instance_valid(w):
			w.queue_free()
	Game.add_bueno(8)
	hud.show_message("Пацаны разбежались! +8 Bueno. Дальше — стройка", 3.5)
	if is_instance_valid(_objective):
		_objective.position = Vector3(0, 0, 100)


# ================================================================ стройка → остановка

func _build_construction() -> void:
	var V := "v3/"
	add_box(Vector3(0, 0.0, 119.0), Vector3(42, 0.06, 42), _m("dirt", 3.0, 0.95))
	# забор стройки по периметру (проём на входе z=98 и выходе z=140)
	for i in 14:
		var x := -19.5 + i * 3.0
		if absf(x) > 2.0:
			add_prop(V + "site_fence", Vector3(x, 0, 98.0), Vector3(3.0, 2.3, 0.2), 0.0)
			add_prop(V + "site_fence", Vector3(x, 0, 140.0), Vector3(3.0, 2.3, 0.2), 0.0)
	for i in 14:
		var z := 99.5 + i * 3.0
		add_prop(V + "site_fence", Vector3(-21.0, 0, z), Vector3(3.0, 2.3, 0.2), 90.0)
		add_prop(V + "site_fence", Vector3(21.0, 0, z), Vector3(3.0, 2.3, 0.2), 90.0)
	add_sign(Vector3(0, 3.2, 97.6), "СТРОЙКА. ВХОД ЗАПРЕЩЁН", 34)
	add_prop(V + "crane", Vector3(13.0, 0, 128.0), Vector3(1.6, 24.0, 1.6), -90.0)

	# недострой: каркас из колонн и двух перекрытий (x -16..-4, z 112..128)
	var conc := _m("concrete", 3.0, 0.95)
	for x in [-15.5, -10.0, -4.5]:
		for z in [112.5, 120.0, 127.5]:
			add_box(Vector3(x, 3.2, z), Vector3(0.5, 6.4, 0.5), conc)
	add_box(Vector3(-10.0, 3.35, 120.0), Vector3(12.0, 0.3, 16.0), conc)
	add_box(Vector3(-11.5, 6.55, 120.0), Vector3(9.0, 0.3, 16.0), conc)
	# подъём: поддоны → леса (2 м) → первое перекрытие (3.5) → леса на нём → второе (6.7)
	add_prop(V + "pallet_blocks", Vector3(-1.5, 0, 108.5), Vector3(1.2, 0.45, 0.9))
	add_prop(V + "scaffold", Vector3(-2.0, 0, 112.5), Vector3(1.2, 2.0, 3.0), 90.0)
	add_prop(V + "scaffold", Vector3(-2.0, 0, 115.6), Vector3(1.2, 2.0, 3.0), 90.0)
	add_prop(V + "scaffold", Vector3(-5.5, 3.5, 124.0), Vector3(3.0, 2.0, 1.2), 0.0)
	add_bueno_line(Vector3(-2.0, 2.9, 111.5), Vector3(-2.0, 2.9, 116.5), 4)
	add_bueno(Vector3(-14.0, 7.6, 126.0), true)
	add_item("tape", Vector3(-8.0, 6.9, 114.0))
	add_item("nails", Vector3(-12.0, 3.7, 125.0), 2)
	add_sign(Vector3(-2.0, 4.2, 110.5), "наверх по лесам ↑", 26)

	# двор стройки: кольца, бетономешалка, песок, арматура, доски
	for spec in [[Vector3(4.0, 0, 106.0), 0.0], [Vector3(6.0, 0, 109.0), 40.0], [Vector3(3.0, 0, 118.0), 90.0],
			[Vector3(8.0, 0, 122.0), 15.0], [Vector3(-1.0, 0, 133.0), 70.0]]:
		add_prop(V + "concrete_ring", spec[0], Vector3(1.5, 1.5, 1.0), spec[1])
	add_prop(V + "cement_mixer", Vector3(10.0, 0, 112.0), Vector3(1.0, 1.4, 1.3), 30.0)
	add_prop(V + "sand_pile", Vector3(15.0, 0, 106.0), Vector3(3.6, 0.9, 2.8), 0.0, false)
	_hidden_box(Vector3(15.0, 0.3, 106.0), Vector3(3.0, 0.6, 2.2))
	add_prop(V + "rebar", Vector3(8.0, 0, 134.0), Vector3(4.0, 0.2, 0.4), 10.0, false)
	add_prop(V + "wood_planks", Vector3(16.0, 0, 118.0), Vector3(3.0, 0.15, 0.7), 80.0)
	add_prop(V + "pallet_blocks", Vector3(17.0, 0, 132.0), Vector3(1.2, 0.45, 0.9), 20.0)
	add_bueno_line(Vector3(0, 0.8, 100), Vector3(0, 0.8, 110), 5)
	add_checkpoint(Vector3(0, 1.5, 101), Vector3(8, 3, 3))
	for spec in [[Vector3(6, 1, 115), Color(0.55, 0.15, 0.15)], [Vector3(-3, 1, 129), Color(0.2, 0.25, 0.5)],
			[Vector3(11, 1, 128), Color(0.1, 0.1, 0.12)]]:
		add_normis(spec[0], "", spec[1], 1.0, "repair_worker")
	for p in [Vector3(-18, 0.12, 104), Vector3(18, 0.12, 138), Vector3(-18, 0.12, 137)]:
		add_prop(Y + "bush", p, Vector3.ONE, randf() * 360.0, false)

	# выход: остановка за забором
	add_prop(V + "bus_stop", Vector3(0, 0, 147.0), Vector3(4.0, 2.7, 1.6), 180.0)
	add_sign(Vector3(0, 3.4, 146.0), "ОСТАНОВКА · БЫСТРО ДЕНЬГИ →", 36)
	add_trigger(Vector3(0, 1.5, 146.0), Vector3(5, 3, 3), func(_p: Node) -> void: complete_level("ДВОР ПРОЙДЕН!"))
	# дальние дома за стройкой
	_panelka(Vector3(0, 0, 162), 70.0, -1, 9, false, Color(0.82, 0.88, 1.0), Color(0.95, 0.45, 0.6))
