extends "res://scripts/characters/girl_model.gd"
## Тома — пресет TOMA из character_presets.gd.

const Presets = preload("res://scripts/characters/character_presets.gd")


func _init() -> void:
	preset = Presets.TOMA
