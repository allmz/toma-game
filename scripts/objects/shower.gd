extends Node3D
## Душевая кабина — сквозной гэг: Тома пытается помыться, но каждый раз облом.

const Util = preload("res://scripts/core/util.gd")

var reason := "воды нет"
var _used := false


func _ready() -> void:
	var glass := Color(0.75, 0.92, 1.0)
	for spec in [[Vector3(0, 1.25, 0.8), Vector3(1.8, 2.5, 0.12)],
				[Vector3(-0.9, 1.25, 0), Vector3(0.12, 2.5, 1.7)],
				[Vector3(0.9, 1.25, 0), Vector3(0.12, 2.5, 1.7)]]:
		var b := StaticBody3D.new()
		b.position = spec[0]
		b.add_child(Util.box(spec[1], glass))
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = spec[1]
		cs.shape = sh
		b.add_child(cs)
		add_child(b)
	add_child(Util.box(Vector3(1.8, 0.1, 1.7), Color(0.9, 0.9, 0.95), Vector3(0, 0.05, 0)))
	add_child(Util.cylinder(0.04, 0.6, Color(0.7, 0.7, 0.75), Vector3(0, 2.4, 0.6)))
	add_child(Util.cylinder(0.18, 0.06, Color(0.75, 0.75, 0.8), Vector3(0, 2.1, 0.45)))
	add_child(Util.label3d("ДУШ", Vector3(0, 3.0, 0), 56))

	var zone := Area3D.new()
	zone.position = Vector3(0, 1, 0)
	var cs2 := CollisionShape3D.new()
	var sh2 := BoxShape3D.new()
	sh2.size = Vector3(1.5, 2, 1.4)
	cs2.shape = sh2
	zone.add_child(cs2)
	add_child(zone)
	zone.body_entered.connect(_on_enter)


func _on_enter(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if not _used:
		_used = true
		body.message.emit("*включает душ*... %s. Фу, буду грязнулькой" % reason)
	else:
		body.message.emit("Ну ладно. Буду грязнулькой")
