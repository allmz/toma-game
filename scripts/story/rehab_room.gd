extends Node3D
## Одна комната для приезда ночью и пробуждения после Небес.

const Util = preload("res://scripts/core/util.gd")
const Rigged = preload("res://scripts/characters/rigged_character.gd")
const BEDSIDE := Vector3(-1.45, 0, 0.55)
const ASLEEP := Vector3(0, 0.85, 0.91)

var camera: Camera3D
var toma: Node3D
var _bueno: Node3D
var _window: MeshInstance3D
var _door: Node3D


func _ready() -> void:
	var wall := Color(0.63, 0.73, 0.70)
	var wood := Color(0.25, 0.27, 0.26)
	add_child(Util.box(Vector3(7, .16, 6.6), wood, Vector3(0, -.08, 0)))
	add_child(Util.box(Vector3(.57, 3.1, .16), wall, Vector3(-3.215, 1.55, -2.98)))
	add_child(Util.box(Vector3(5.28, 3.1, .16), wall, Vector3(.86, 1.55, -2.98)))
	add_child(Util.box(Vector3(1.18, .94, .16), wall, Vector3(-2.35, 2.63, -2.98)))
	add_child(Util.box(Vector3(7, .16, 6.6), wall, Vector3(0, 3.18, 0)))
	add_child(Util.box(Vector3(.16, 3.1, 6), wall, Vector3(3.45, 1.55, 0)))
	add_child(Util.box(Vector3(5.28, .18, .06), wood, Vector3(.86, .1, -2.87)))
	add_child(Util.box(Vector3(1.6, .026, 2.6), Color(0.46, 0.55, 0.54), Vector3(-1.72, .015, .05)))
	_window = Util.box(Vector3(2.32, 1.1, .035), Color.WHITE, Vector3(0, 1.98, -2.86))
	_window.material_override = Util.glow_mat(Color(0.24, 0.33, 0.51), .52)
	add_child(_window)
	for x in [-1.19, 0.0, 1.19]:
		add_child(Util.box(Vector3(.07, 1.17, .075), wood, Vector3(x, 1.98, -2.82)))
	for y in [1.41, 2.55]:
		add_child(Util.box(Vector3(2.44, .07, .08), wood, Vector3(0, y, -2.82)))
	_build_door(wall, wood)
	_place("apartment2/bed_frame", Vector3.ZERO)
	_place("apartment2/bed_mattress", Vector3(0, .35, 0))
	_place("apartment2/bed_blanket", Vector3(0, .515, .29))
	_place("apartment2/bed_headboard", Vector3(0, 0, -1.1))
	_place("apartment2/bed_pillow", Vector3(0, .59, -.79))
	_place("apartment2/nightstand", Vector3(1.54, 0, -.82))
	_place("apartment2/table_lamp", Vector3(1.61, .60, -.92))
	add_child(Util.box(Vector3(.31, .07, .24), Color(0.89, 0.91, 0.86), Vector3(1.54, .655, -.71)))
	_bueno = _place("items/bueno", Vector3(.36, .74, -.77))
	_bueno.hide()

	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1, 0.81, 0.63)
	lamp.light_energy = 2.0
	lamp.omni_range = 5.5
	lamp.position = Vector3(1.55, 1.23, -.80)
	add_child(lamp)

	toma = Rigged.new("toma")
	toma.feet_y = 0.0
	toma.position = BEDSIDE
	toma.rotation.y = -PI / 2
	add_child(toma)
	toma.set_weapon(Game.SWORD)

	camera = Camera3D.new()
	camera.position = Vector3(-3.85, 2.64, 3.0)
	camera.fov = 48
	add_child(camera)
	camera.look_at(to_global(Vector3(-.52, .90, -.52)))


func _build_door(wall: Color, wood: Color) -> void:
	var center := Vector3(-2.35, 0, -2.99)
	for side in [-1.0, 1.0]:
		add_child(Util.box(Vector3(.082, 2.2, .24), wood, center + Vector3(side * .57, 1.1, 0)))
	add_child(Util.box(Vector3(1.24, .09, .24), wood, center + Vector3(0, 2.16, 0)))
	add_child(Util.box(Vector3(1.45, 2.35, .12), wall, center + Vector3(0, 1.175, -1.44)))
	add_child(Util.box(Vector3(1.45, .15, 1.6), wood, center + Vector3(0, -.075, -.82)))
	var light := OmniLight3D.new()
	light.position = center + Vector3(0, 1.85, -.88)
	light.light_color = Color(1.0, .89, .71)
	light.light_energy = 1.5
	light.omni_range = 2.6
	add_child(light)
	_door = Node3D.new()
	_door.position = center + Vector3(-.54, 0, .08)
	add_child(_door)
	_door.add_child(Util.box(Vector3(1.08, 2.075, .085), Color(.42, .31, .23), Vector3(.54, 1.044, 0)))
	_door.add_child(Util.box(Vector3(.77, 1.82, .042), Color(.49, .39, .28), Vector3(.54, 1.05, .049)))
	_door.add_child(Util.box(Vector3(.12, .042, .10), Color(.73, .56, .29), Vector3(.935, 1.04, .087)))


func _place(model: String, at: Vector3) -> Node3D:
	var prop: Node3D = load("res://assets/models/%s.glb" % model).instantiate()
	prop.position = at
	add_child(prop)
	return prop


func sleep() -> void:
	toma.set_weapon("")
	var move := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	move.tween_property(toma, "position", Vector3(-.58, .45, .68), .55)
	move.parallel().tween_property(toma, "rotation:y", 0.0, .55)
	move.tween_property(toma, "position", ASLEEP, .83)
	move.parallel().tween_property(toma, "rotation:x", -PI / 2, .83)
	await move.finished


func wake() -> void:
	toma.set_weapon("")
	_window.material_override = Util.glow_mat(Color(0.83, 0.87, 0.93), 1.25)
	toma.position = ASLEEP
	toma.rotation = Vector3(-PI / 2, 0, 0)
	_bueno.show()


func stand() -> void:
	var move := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	move.tween_property(toma, "position", BEDSIDE, .85)
	move.parallel().tween_property(toma, "rotation", Vector3(0, -PI / 2, 0), .85)
	await move.finished



func leave() -> void:
	toma.set_weapon(Game.SWORD)
	toma.rotation.y = .28
	toma.play_loop("walk", .92)
	var approach := create_tween()
	approach.tween_property(toma, "position", Vector3(-2.32, 0, -2.45), 1.68)
	await approach.finished
	toma.play_loop("idle")
	var open := create_tween().set_trans(Tween.TRANS_SINE)
	open.tween_property(_door, "rotation:y", PI * .43, .52)
	await open.finished
	toma.rotation.y = 0
	toma.play_loop("walk", .9)
	var exit := create_tween()
	exit.tween_property(toma, "position:z", -3.9, .82)
	await exit.finished
