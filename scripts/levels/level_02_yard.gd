extends "res://scripts/core/level_base.gd"
## Уровень 2 — Двор. Ясный день. Тома выходит из подъезда и идёт к арке в дальнем доме.
## Паркур по гаражам, гринд по теплотрассе, детская площадка, пацаны во дворе,
## гном пролезает под «Жигули» на кирпичах. У арки — мини-босс «Апашка», после неё — палка и выход.
##
## План (метры, -Z — север):
##   Дом Томы       z = -32 (фасад на юг), подъезд на x = 0
##   Дом с аркой    z = +36 (фасад на север), арка x -2.2..2.2
##   Теплотрасса    x = -30, гаражи x = +30, площадка (-12, 4), «Жигули» на кирпичах (10, -6)

const BossApashka = preload("res://scripts/enemies/boss_apashka.gd")
const WeaponPickup = preload("res://scripts/objects/weapon_pickup.gd")

const T2 := "res://assets/textures/v2/"
const Y := "yard/"

var boss: CharacterBody3D
var _gate: StaticBody3D
var _swing: Node3D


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

func _panelka(center: Vector3, length: float, facing: float, floors := 5, arch := false) -> void:
	## Хрущёвка: длина length, глубина 12, этаж 2.8 м. Фасад смотрит в facing (+1 → +Z, -1 → -Z).
	var fh := 2.8
	var h := floors * fh + 0.6
	var depth := 12.0
	var facade := _m("panel_facade", 6.0, 0.9)
	if arch:
		var half := length / 2.0
		add_box(center + Vector3(-(half + 2.2) / 2.0, h / 2, 0), Vector3(half - 2.2, h, depth), facade)
		add_box(center + Vector3((half + 2.2) / 2.0, h / 2, 0), Vector3(half - 2.2, h, depth), facade)
		add_box(center + Vector3(0, (h + 4.6) / 2.0, 0), Vector3(4.4, h - 4.6, depth), facade)
		add_box(center + Vector3(0, -0.2, 0), Vector3(4.4, 0.4, depth), _m("asphalt", 4.0))
		add_light(center + Vector3(0, 4.0, 0), Color(1, 0.92, 0.8), 1.2, 7.0)
	else:
		add_box(center + Vector3(0, h / 2, 0), Vector3(length, h, depth), facade)
	# крыша и цоколь
	add_box(center + Vector3(0, h + 0.15, 0), Vector3(length + 0.4, 0.3, depth + 0.4), Util.make_mat(Color(0.35, 0.33, 0.32)))
	add_deco(Util.box(Vector3(length + 0.05, 0.6, depth + 0.05), Color(0.55, 0.52, 0.5)), center + Vector3(0, 0.3, 0))
	var face_z := center.z + facing * (depth / 2.0 + 0.02)
	var rot := 0.0 if facing > 0 else 180.0
	var cols := int(length / 3.2)
	for f in floors:
		for c in cols:
			var x := center.x - length / 2.0 + 1.6 + c * 3.2
			if arch and absf(x - center.x) < 3.0 and f < 2:
				continue
			var y := 0.6 + f * fh + 1.55
			add_prop(Y + "window_frame", Vector3(x, y, face_z), Vector3.ONE, rot, false)
			if f > 0 and (c * 3 + f * 5) % 4 == 0:
				add_prop(Y + "balcony", Vector3(x, y - 0.95, face_z), Vector3.ONE, rot, false)


func _side_panelka(center: Vector3, length: float, facing_x: float, floors := 5) -> void:
	## Дом вдоль оси Z (боковая сторона двора), фасад смотрит в facing_x (+1 → +X).
	var fh := 2.8
	var h := floors * fh + 0.6
	add_box(center + Vector3(0, h / 2, 0), Vector3(12, h, length), _m("panel_facade", 6.0, 0.9))
	add_box(center + Vector3(0, h + 0.15, 0), Vector3(12.4, 0.3, length + 0.4), Util.make_mat(Color(0.35, 0.33, 0.32)))
	var face_x := center.x + facing_x * 6.02
	var rot := 90.0 if facing_x > 0 else -90.0
	for f in floors:
		for c in int(length / 3.2):
			var z := center.z - length / 2.0 + 1.6 + c * 3.2
			var y := 0.6 + f * fh + 1.55
			add_prop(Y + "window_frame", Vector3(face_x, y, z), Vector3.ONE, rot, false)
			if f > 0 and (c * 3 + f * 5) % 4 == 1:
				add_prop(Y + "balcony", Vector3(face_x, y - 0.95, z), Vector3.ONE, rot, false)


func _build_buildings() -> void:
	_panelka(Vector3(0, 0, -32), 60.0, 1)
	add_prop(Y + "entrance_canopy", Vector3(0, 2.4, -25.98), Vector3.ONE, 0.0, false)
	add_box(Vector3(0, 1.2, -26.05), Vector3(2.3, 2.4, 0.2), Color(0.3, 0.22, 0.16))   # коллизия двери
	add_sign(Vector3(0, 3.0, -25.9), "ПОДЪЕЗД 3", 40)
	add_prop(Y + "bench", Vector3(-2.6, 0, -24.8), Vector3(1.9, 0.9, 0.55), 0.0)
	add_prop(Y + "bench", Vector3(2.6, 0, -24.8), Vector3(1.9, 0.9, 0.55), 0.0)
	_panelka(Vector3(0, 0, 36), 64.0, -1, 5, true)
	add_sign(Vector3(0, 5.2, 29.9), "АРКА → НА УЛИЦУ", 48)
	# боковые дома, замыкающие двор
	_side_panelka(Vector3(-47, 0, 2), 56.0, 1)
	_side_panelka(Vector3(47, 0, 2), 56.0, -1)
	add_box(Vector3(-40, 1.5, 2), Vector3(0.3, 3, 56), Util.make_mat(Color(0.5, 0.55, 0.5)))   # забор-граница
	add_box(Vector3(40, 1.5, 2), Vector3(0.3, 3, 56), Util.make_mat(Color(0.5, 0.55, 0.5)))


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
	add_trigger(Vector3(0, 1.5, 34), Vector3(4, 3, 3), func(_p: Node) -> void: complete_level("ДВОР ПРОЙДЕН!"))


func _on_enter_arena(_p: Node) -> void:
	hud.show_boss("АПАШКА У ПОДЪЕЗДА", BossApashka.MAX_HP)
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
	hud.show_message("Подбери палку и иди в арку!", 4.0)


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
		["tree_birch", Vector3(18, 0.12, 14)], ["tree_round", Vector3(10, 0.12, 9)], ["tree_poplar", Vector3(20, 0.12, -22)],
		["tree_round", Vector3(-20, 0.12, 25)], ["tree_birch", Vector3(-14, 0.12, 23)], ["tree_poplar", Vector3(-5, 0.12, 12)],
		["tree_birch", Vector3(-20, 0.12, 9)], ["tree_round", Vector3(6, 0.12, 15)]]
	for t in trees:
		add_prop(Y + t[0], t[1], Vector3(0.6, 6.0, 0.6), randf() * 360.0)
	for p in [Vector3(-8, 0.12, -24), Vector3(8, 0.12, -24), Vector3(-26, 0.12, 22), Vector3(12, 0.12, 16), Vector3(-17, 0.12, -14)]:
		add_prop(Y + "bush", p, Vector3.ONE, randf() * 360.0, false)
	# фонари вдоль дороги
	for p in [Vector3(-6, 0, -16), Vector3(6, 0, 2), Vector3(-6, 0, 18), Vector3(22, 0, 0)]:
		add_prop(Y + "streetlamp", p, Vector3(0.3, 6.5, 0.3), 90.0)
	add_bueno_line(Vector3(0, 0.8, -18), Vector3(0, 0.8, 10), 8)


func _process(delta: float) -> void:
	if _swing:
		_swing.rotation.x = sin(Time.get_ticks_msec() * 0.0022) * 0.5
