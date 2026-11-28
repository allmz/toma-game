extends "res://scripts/core/level_base.gd"
## Тестовая площадка механик: рампы, прыжки, движущаяся платформа, рельса,
## комната гнома, ящики, нормисы, душ.

const Shower = preload("res://scripts/objects/shower.gd")
const WeaponPickup = preload("res://scripts/objects/weapon_pickup.gd")

const GROUND := Color(0.32, 0.68, 0.28)
const STONE := Color(0.78, 0.72, 0.62)
const PINK := Color(1.0, 0.55, 0.75)
const PURPLE := Color(0.6, 0.45, 0.95)
const ORANGE := Color(1.0, 0.65, 0.25)


func _init() -> void:
	level_id = "test"
	level_title = "Тестовая локация"
	spawn_position = Vector3(0, 1.2, 2)


func build() -> void:
	add_box(Vector3(0, -0.5, 0), Vector3(100, 1, 100), GROUND)

	# рампы 20° и 55°
	add_box(Vector3(0, 1.82, -10), Vector3(4, 0.5, 12), STONE, Vector3(20, 0, 0))
	add_box(Vector3(0, 3.6, -19), Vector3(6, 0.5, 6), STONE)
	add_box(Vector3(6, 4.6, -10), Vector3(3, 0.5, 12), Color(0.75, 0.7, 0.65), Vector3(55, 0, 0))
	add_sign(Vector3(0, 2.6, -5), "рампа 20°")
	add_sign(Vector3(6, 2.6, -5), "55° — не забежать")
	for i in 4:
		add_bueno(Vector3(0, 1.4 + i * 0.9, -6.5 - i * 2.5))

	# прыжки
	for p in [Vector3(0, 4.5, -25), Vector3(3, 5.5, -30), Vector3(-1, 6.5, -35), Vector3(2, 8.0, -40)]:
		add_box(p, Vector3(3, 0.5, 3), PINK)
		add_bueno(p + Vector3(0, 1.0, 0))

	# движущаяся платформа + финиш
	add_mover(Vector3(2, 8.0, -46), Vector3(12, 8.0, -46), Vector3(3, 0.5, 3), PURPLE, 0.12)
	add_box(Vector3(17, 8.0, -46), Vector3(5, 0.5, 5), ORANGE)
	add_bueno(Vector3(17, 9.3, -46), true)
	add_sign(Vector3(17, 11, -46), "ФИНИШ")

	# рельса
	add_rail([Vector3(6, 1.2, 4), Vector3(14, 2.2, 5), Vector3(22, 3.8, 1),
			Vector3(28, 4.5, -7), Vector3(28, 3.5, -17), Vector3(22, 2.0, -24), Vector3(15, 1.0, -26)])
	add_sign(Vector3(6, 3.5, 4), "РЕЛЬСА")
	for p in [Vector3(14, 3.2, 5), Vector3(22, 4.8, 1), Vector3(28, 5.5, -7), Vector3(28, 4.5, -17)]:
		add_bueno(p)

	# комната гнома (вход 0.7 м)
	var c := Vector3(-20, 0, -8)
	var h := 6.0
	add_box(c + Vector3(0, h / 2, -3), Vector3(6.4, h, 0.4), STONE)
	add_box(c + Vector3(-3, h / 2, 0), Vector3(0.4, h, 6.4), STONE)
	add_box(c + Vector3(3, h / 2, 0), Vector3(0.4, h, 6.4), STONE)
	add_box(c + Vector3(-1.95, h / 2, 3), Vector3(2.5, h, 0.4), STONE)
	add_box(c + Vector3(1.95, h / 2, 3), Vector3(2.5, h, 0.4), STONE)
	add_box(c + Vector3(0, 0.7 + (h - 0.7) / 2, 3), Vector3(1.4, h - 0.7, 0.4), STONE)
	add_box(c + Vector3(0, h + 0.2, 0), Vector3(6.4, 0.4, 6.4), STONE)
	add_bueno(c + Vector3(0, 0.8, -1), true)
	add_sign(c + Vector3(0, h + 1.2, 3), "КОМНАТА ГНОМА: Q")

	# ящики
	for x in 3:
		for y in 3:
			add_crate(Vector3(-10 + x * 1.05, 0.5 + y * 1.0, 6))

	# нормисы + палка
	add_sign(Vector3(0, 3.5, 18), "НОРМИСЫ")
	for p in [Vector3(0, 1.0, 20), Vector3(3, 1.0, 22), Vector3(-3, 1.0, 22)]:
		add_normis(p)
	var stick := WeaponPickup.new()
	stick.position = Vector3(-4, 1, 12)
	add_child(stick)

	# душ
	var shower := Shower.new()
	shower.position = Vector3(10, 0, 14)
	add_child(shower)
