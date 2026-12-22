extends "res://scripts/race/race_02_koktobe.gd"


func _init() -> void:
	race_id = "race_medeu"
	race_title = "Дорога на Медеу"
	lap_count = 2


func _track_points() -> Array:
	return [
		Vector3(0, 0, -15), Vector3(0, 0, -53), Vector3(-13, 0, -98),
		Vector3(-43, 0, -125), Vector3(-44, 0, -158), Vector3(-22, 0, -176),
		Vector3(12, 0, -172), Vector3(41, 0, -149), Vector3(52, 0, -113),
		Vector3(71, 0, -82), Vector3(78, 0, -51), Vector3(55, 0, -23),
		Vector3(56, 0, 8), Vector3(41, 0, 34), Vector3(18, 0, 46), Vector3(0, 0, 35),
	]


func _continue_after_race() -> void:
	Game.start_level("medeu")
