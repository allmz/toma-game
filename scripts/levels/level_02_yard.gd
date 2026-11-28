extends "res://scripts/core/level_base.gd"
## Уровень 2 — Двор и подъезд. Закат. Тома выходит из подъезда и идёт к арке на улицу.
## Паркур по гаражам, гринд по теплотрассе, детская площадка, пацаны во дворе,
## гном пролезает под машину. У арки — мини-босс «Апашка», после неё — палка и выход.

const Shower = preload("res://scripts/objects/shower.gd")
const BossApashka = preload("res://scripts/enemies/boss_apashka.gd")
const WeaponPickup = preload("res://scripts/objects/weapon_pickup.gd")

const ASPHALT := Color(0.38, 0.38, 0.42)
const GRASS := Color(0.35, 0.62, 0.3)
const PANEL := Color(0.82, 0.78, 0.7)
const WINDOW := Color(0.25, 0.3, 0.45)
const WINDOW_LIT := Color(1.0, 0.85, 0.5)
const GARAGE := Color(0.55, 0.58, 0.5)
const RUST := Color(0.6, 0.35, 0.2)

var boss: CharacterBody3D
var _gate: StaticBody3D


func _init() -> void:
	level_id = "yard"
	level_title = "2. Двор и подъезд"
	environment_preset = "sunset"
	spawn_position = Vector3(0, 1.2, -22)
	spawn_yaw = PI


func build() -> void:
	add_box(Vector3(0, -0.5, 0), Vector3(90, 1, 90), ASPHALT)
	add_box(Vector3(-12, 0.02, 4), Vector3(18, 0.05, 16), GRASS)
	add_box(Vector3(24, 0.02, -14), Vector3(10, 0.05, 10), GRASS)
	_build_buildings()
	_build_garages()
	_build_heating_pipe()
	_build_playground()
	_build_car()
	_build_boss_area()
	_build_props()


func after_spawn() -> void:
	hud.show_message("Двор. Выход на улицу — через арку в дальнем доме", 4.0)


# ---------------------------------------------------------------- дома

func _panelka(center: Vector3, size: Vector3, facing_z: float, arch := false) -> void:
	## Хрущёвка: блок + сетка окон на фасаде, который смотрит в сторону facing_z (+1/-1)
	if arch:
		var half := size.x / 2.0
		add_box(center + Vector3(-half / 2 - 1.5, size.y / 2, 0), Vector3(half - 3, size.y, size.z), PANEL)
		add_box(center + Vector3(half / 2 + 1.5, size.y / 2, 0), Vector3(half - 3, size.y, size.z), PANEL)
		add_box(center + Vector3(0, size.y / 2 + 2.5, 0), Vector3(6, size.y - 5, size.z), PANEL)
	else:
		add_box(center + Vector3(0, size.y / 2, 0), size, PANEL)
	var floors := int(size.y / 3.0)
	var cols := int(size.x / 3.5)
	var z := center.z + facing_z * (size.z / 2 + 0.06)
	for f in floors:
		for c in cols:
			var x := center.x - size.x / 2 + 1.75 + c * 3.5
			if arch and absf(x - center.x) < 3.2 and f < 2:
				continue
			var lit := (f * 7 + c * 3) % 5 == 0
			add_deco(Util.box(Vector3(1.4, 1.6, 0.1), WINDOW_LIT if lit else WINDOW), Vector3(x, 1.8 + f * 3.0, z))


func _build_buildings() -> void:
	# дом Томы (сзади, с подъездом)
	_panelka(Vector3(0, 0, -32), Vector3(42, 15, 10), 1)
	add_box(Vector3(0, 1.5, -26.6), Vector3(3, 3, 0.4), Color(0.3, 0.2, 0.15))       # дверь подъезда
	add_box(Vector3(0, 3.2, -25.8), Vector3(4.5, 0.3, 2.2), Color(0.5, 0.5, 0.5))     # козырёк
	add_sign(Vector3(0, 4.4, -26.4), "ПОДЪЕЗД 3", 48)
	add_light(Vector3(0, 3.0, -25), Color(1, 0.8, 0.5), 2.0, 8.0)
	# дальний дом с аркой
	_panelka(Vector3(0, 0, 36), Vector3(50, 15, 10), -1, true)
	add_sign(Vector3(0, 6.5, 30.6), "АРКА → НА УЛИЦУ", 56)
	# боковые стены двора
	add_box(Vector3(-40, 2, 0), Vector3(1, 4, 80), Color(0.6, 0.55, 0.5))
	add_box(Vector3(40, 2, 0), Vector3(1, 4, 80), Color(0.6, 0.55, 0.5))


# ---------------------------------------------------------------- гаражи (паркур)

func _build_garages() -> void:
	for i in 6:
		var z := -14.0 + i * 5.0
		var h := 2.6 + (i % 3) * 0.6
		add_box(Vector3(30, h / 2, z), Vector3(6, h, 4.8), GARAGE if i % 2 == 0 else RUST)
		add_deco(Util.box(Vector3(0.1, h - 0.6, 3.6), Color(0.35, 0.37, 0.33)), Vector3(26.95, (h - 0.6) / 2, z))
		add_bueno(Vector3(30, h + 0.7, z))
	add_box(Vector3(25.8, 0.6, -17.5), Vector3(2.0, 1.2, 1.4), Color(0.2, 0.45, 0.25))   # мусорный бак-ступенька
	add_box(Vector3(27.5, 1.6, -17.5), Vector3(1.2, 0.25, 1.4), Color(0.4, 0.4, 0.4))    # приступок
	# сарай повыше в конце — золотой
	add_box(Vector3(30, 3.0, 16.5), Vector3(4, 6.0, 4), Color(0.45, 0.3, 0.2))
	add_box(Vector3(30, 4.2, 12.6), Vector3(2.2, 0.3, 1.4), Color(0.4, 0.4, 0.4))         # полочка
	add_bueno(Vector3(30, 7.0, 16.5), true)
	add_sign(Vector3(30, 5.5, -16), "ГАРАЖИ", 56)
	for p in [Vector3(22, 1, -8), Vector3(21, 1, 2)]:
		add_normis(p, "пацан")


# ---------------------------------------------------------------- теплотрасса (рельса)

func _build_heating_pipe() -> void:
	var pts := [Vector3(-34, 1.2, -20), Vector3(-30, 1.2, -10), Vector3(-30, 4.2, -5),
			Vector3(-30, 4.2, 1), Vector3(-30, 1.2, 6), Vector3(-30, 1.2, 14), Vector3(-24, 1.2, 22)]
	add_rail(pts, Color(0.8, 0.82, 0.85), 0.5, false)
	for p in pts:   # опоры
		if p.y > 1.0:
			add_deco(Util.box(Vector3(0.3, p.y, 0.3), Color(0.45, 0.45, 0.45)), Vector3(p.x, p.y / 2 - 0.3, p.z))
	add_bueno_line(Vector3(-30, 2.4, -9), Vector3(-30, 2.4, 13), 9)
	add_bueno(Vector3(-30, 6.2, -2), true)
	add_box(Vector3(-33, 0.5, -21.5), Vector3(1.4, 1.0, 1.4), Color(0.4, 0.4, 0.4))     # ступенька
	add_sign(Vector3(-31, 3.2, -18), "ТЕПЛОТРАССА: запрыгни и скользи", 44)
	add_sign(Vector3(-30, 7.6, -2), "прыгай на арке!", 36)


# ---------------------------------------------------------------- детская площадка

func _build_playground() -> void:
	var c := Vector3(-12, 0, 4)
	# горка: башня + скат
	add_box(c + Vector3(0, 1.75, 0), Vector3(2.4, 0.3, 2.4), Color(1, 0.4, 0.3))
	for x in [-1.1, 1.1]:
		for z in [-1.1, 1.1]:
			add_deco(Util.box(Vector3(0.15, 1.9, 0.15), Color(0.3, 0.5, 0.9)), c + Vector3(x, 0.9, z))
	add_box(c + Vector3(0, 0.95, 3.0), Vector3(1.4, 0.2, 4.0), Color(1, 0.8, 0.2), Vector3(-25, 0, 0))
	add_box(c + Vector3(0, 3.9, -0.3), Vector3(1.2, 0.25, 1.2), Color(0.3, 0.5, 0.9))    # крыша башни
	add_box(c + Vector3(-2.2, 2.9, 0), Vector3(0.8, 0.2, 0.8), Color(1, 0.4, 0.3))      # перекладина
	add_bueno(c + Vector3(0, 4.8, -0.3), true)
	# качели как движущаяся платформа
	add_mover(c + Vector3(6, 1.0, -2), c + Vector3(6, 1.0, 2), Vector3(1.6, 0.2, 0.8), Color(0.9, 0.3, 0.6), 0.35)
	add_deco(Util.box(Vector3(0.15, 3.2, 0.15), Color(0.3, 0.3, 0.3)), c + Vector3(5.2, 1.6, 0))
	add_deco(Util.box(Vector3(0.15, 3.2, 0.15), Color(0.3, 0.3, 0.3)), c + Vector3(6.8, 1.6, 0))
	# песочница
	add_box(c + Vector3(-5, 0.15, 4), Vector3(3, 0.3, 3), Color(0.95, 0.85, 0.55))
	add_bueno_line(c + Vector3(-6, 0.9, 4), c + Vector3(-4, 0.9, 4), 3)
	add_sign(c + Vector3(0, 5.6, 0), "ДЕТСКАЯ ПЛОЩАДКА", 48)
	add_normis(c + Vector3(3, 1, 7), "пацан")


# ---------------------------------------------------------------- машина (гном пролезает)

func _build_car() -> void:
	var c := Vector3(10, 0, -6)
	add_box(c + Vector3(0, 1.15, 0), Vector3(4.2, 0.8, 1.9), Color(0.85, 0.85, 0.8))    # кузов «Лады»
	add_box(c + Vector3(0.2, 1.9, 0), Vector3(2.2, 0.7, 1.7), Color(0.85, 0.85, 0.8))
	add_deco(Util.box(Vector3(2.0, 0.55, 1.75), Color(0.4, 0.55, 0.7)), c + Vector3(0.2, 1.9, 0))
	for x in [-1.5, 1.5]:
		for z in [-0.85, 0.85]:
			add_box(c + Vector3(x, 0.38, z), Vector3(0.7, 0.76, 0.3), Color(0.1, 0.1, 0.1))
	add_bueno(c + Vector3(0, 0.35, 0), true)
	add_sign(c + Vector3(0, 3.2, 0), "под машиной что-то блестит... (Q)", 36)


# ---------------------------------------------------------------- Апашка и арка

func _build_boss_area() -> void:
	add_box(Vector3(-4, 0.4, 25), Vector3(3, 0.8, 0.8), Color(0.55, 0.35, 0.2))         # лавочка
	boss = BossApashka.new()
	boss.position = Vector3(-4, 1.0, 26.5)
	add_child(boss)
	boss.said.connect(hud.show_message)
	boss.hp_changed.connect(hud.set_boss_hp)
	boss.defeated.connect(_on_boss_defeated)

	# невидимый барьер в арке, пока жива Апашка
	_gate = add_box(Vector3(0, 2.5, 31.3), Vector3(6, 5, 0.5), Color(1, 0.3, 0.3))
	_gate.get_child(0).visible = false
	add_trigger(Vector3(0, 1.5, 20), Vector3(16, 3, 6), _on_enter_arena)
	add_checkpoint(Vector3(0, 1.5, 16), Vector3(10, 3, 3))
	add_trigger(Vector3(0, 1.5, 34), Vector3(5, 3, 3), func(_p: Node) -> void: complete_level("ДВОР ПРОЙДЕН!"))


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


func _build_props() -> void:
	for p in [Vector3(14, 0.6, 12), Vector3(15.2, 0.6, 12), Vector3(14.6, 1.8, 12)]:
		add_crate(p, 1.1, Color(0.2, 0.45, 0.25))
	for p in [Vector3(-20, 0, -14), Vector3(18, 0, 22), Vector3(-22, 0, 20)]:
		add_deco(Util.cylinder(0.25, 4.0, Color(0.45, 0.3, 0.2)), p + Vector3(0, 2, 0))
		add_deco(Util.sphere(1.8, Color(0.25, 0.55, 0.25)), p + Vector3(0, 4.8, 0))
	for p in [Vector3(-8, 0, -18), Vector3(8, 0, 14)]:
		add_deco(Util.cylinder(0.08, 5.0, Color(0.3, 0.3, 0.3)), p + Vector3(0, 2.5, 0))
		add_light(p + Vector3(0, 5.2, 0), Color(1, 0.8, 0.5), 2.5, 14.0)
	add_bueno_line(Vector3(0, 0.8, -18), Vector3(0, 0.8, 10), 8)
