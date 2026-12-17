extends "res://scripts/race/race_01_alfarabi.gd"
## Ночная гонка по серпантину Кок-Тобе: узкие повороты и плотный поток.


func _init() -> void:
	race_id = "race_koktobe"


func _track_points() -> Array:
	return [
		Vector3(0, 0, 0), Vector3(-15, 0, -30), Vector3(-48, 0, -48),
		Vector3(-60, 0, -75), Vector3(-39, 0, -92), Vector3(-7, 0, -82),
		Vector3(30, 0, -106), Vector3(68, 0, -98), Vector3(80, 0, -68),
		Vector3(55, 0, -51), Vector3(18, 0, -55), Vector3(-5, 0, -35),
		Vector3(23, 0, -16), Vector3(55, 0, -24), Vector3(78, 0, 2),
		Vector3(61, 0, 27), Vector3(29, 0, 22), Vector3(8, 0, 37),
		Vector3(-14, 0, 22),
	]


func _spawn_cars() -> void:
	super._spawn_cars()
	for car in cars:
		if car.is_ai:
			car.ai_speed += 1.8
