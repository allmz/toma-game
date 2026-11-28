extends Node3D
## Тома из примитивов: белый свитшот «Абибас» с полосками, джинсы, белые кроссы,
## тёмные волосы с хвостом, золотая цепь. Процедурная анимация: бег, прыжок, удары.
## Высота ~1.6 м, центр в середине капсулы (ноги на y = -0.8). Вперёд = -Z.

const Util = preload("res://scripts/core/util.gd")

const WHITE := Color(0.97, 0.97, 0.97)
const JEANS := Color(0.16, 0.2, 0.32)
const SKIN := Color(0.96, 0.8, 0.68)
const HAIR := Color(0.16, 0.1, 0.07)
const GOLD := Color(1.0, 0.78, 0.2)

var _leg_l: Node3D
var _leg_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _torso: Node3D
var _weapon_holder: Node3D
var _gnome_hat: MeshInstance3D
var _sweat_mat: StandardMaterial3D

var _phase := 0.0
var _speed := 0.0
var _on_floor := true
var _vy := 0.0
var _punch_t := 0.0
var _punch_arm := 0
var _flash := 0.0


func _ready() -> void:
	_torso = Node3D.new()
	add_child(_torso)

	# свитшот
	var body := Util.capsule(0.27, 0.8, WHITE, Vector3(0, 0.02, 0))
	_sweat_mat = body.mesh.material
	_torso.add_child(body)
	_torso.add_child(Util.sphere(0.2, WHITE, Vector3(0, 0.32, 0.17), 0.3))       # капюшон сзади
	var logo := Util.box(Vector3(0.16, 0.08, 0.02), Color(0.1, 0.1, 0.1), Vector3(0, 0.15, -0.265))
	_torso.add_child(logo)                                                        # «абибас» на груди
	# цепь
	var chain := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.15
	tm.outer_radius = 0.18
	var gm := Util.make_mat(GOLD, false)
	gm.metallic = 1.0
	gm.roughness = 0.2
	gm.emission_enabled = true
	gm.emission = GOLD
	gm.emission_energy_multiplier = 0.25
	tm.material = gm
	chain.mesh = tm
	chain.position = Vector3(0, 0.3, -0.06)
	chain.rotation_degrees = Vector3(-60, 0, 0)
	_torso.add_child(chain)

	# голова
	_torso.add_child(Util.sphere(0.07, SKIN, Vector3(0, 0.44, 0)))                # шея
	_torso.add_child(Util.sphere(0.2, SKIN, Vector3(0, 0.6, 0)))
	_torso.add_child(Util.sphere(0.215, HAIR, Vector3(0, 0.66, 0.03), 0.34))
	_torso.add_child(Util.capsule(0.07, 0.4, HAIR, Vector3(0, 0.45, 0.22)))      # хвост
	for x in [-0.075, 0.075]:
		_torso.add_child(Util.sphere(0.035, Color(0.05, 0.05, 0.05), Vector3(x, 0.6, -0.18)))
	_torso.add_child(Util.box(Vector3(0.08, 0.025, 0.02), Color(0.85, 0.35, 0.4), Vector3(0, 0.51, -0.185)))

	# колпак гнома (виден только в ульте)
	_gnome_hat = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.22
	cone.height = 0.5
	cone.material = Util.make_mat(Color(0.9, 0.15, 0.15))
	_gnome_hat.mesh = cone
	_gnome_hat.position = Vector3(0, 0.95, 0.02)
	_gnome_hat.visible = false
	_torso.add_child(_gnome_hat)

	# руки (пивот в плече)
	_arm_l = _make_arm(-1)
	_arm_r = _make_arm(1)
	_weapon_holder = Node3D.new()
	_weapon_holder.position = Vector3(0, -0.52, 0)
	_arm_r.add_child(_weapon_holder)

	# ноги (пивот в бедре)
	_leg_l = _make_leg(-1)
	_leg_r = _make_leg(1)


func _make_arm(side: int) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(0.33 * side, 0.28, 0)
	_torso.add_child(pivot)
	pivot.add_child(Util.capsule(0.08, 0.5, WHITE, Vector3(0, -0.22, 0)))
	for i in 3:   # три полоски «Абибас»
		pivot.add_child(Util.box(Vector3(0.02, 0.44, 0.03), Color(0.08, 0.08, 0.08), Vector3(0.075 * side, -0.22, -0.03 + i * 0.03)))
	pivot.add_child(Util.sphere(0.075, SKIN, Vector3(0, -0.5, 0)))
	return pivot


func _make_leg(side: int) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(0.12 * side, -0.32, 0)
	add_child(pivot)
	pivot.add_child(Util.capsule(0.1, 0.48, JEANS, Vector3(0, -0.2, 0)))
	pivot.add_child(Util.box(Vector3(0.16, 0.1, 0.28), WHITE, Vector3(0, -0.43, -0.04)))
	return pivot


# ---------------------------------------------------------------- API

func set_motion(speed: float, on_floor: bool, vy: float) -> void:
	_speed = speed
	_on_floor = on_floor
	_vy = vy


func punch(combo_index: int) -> void:
	_punch_t = 0.18
	_punch_arm = combo_index % 2


func flash_hurt() -> void:
	_flash = 0.25


func set_gnome(on: bool) -> void:
	_gnome_hat.visible = on


func set_weapon(w: String) -> void:
	for c in _weapon_holder.get_children():
		c.queue_free()
	if w == "stick":
		var stick := Util.cylinder(0.04, 1.0, Color(0.5, 0.32, 0.15), Vector3(0, -0.05, -0.4))
		stick.rotation_degrees = Vector3(90, 0, 0)
		_weapon_holder.add_child(stick)


# ---------------------------------------------------------------- анимация

func _process(delta: float) -> void:
	var run := clampf(_speed / 7.0, 0.0, 1.6)
	if _on_floor:
		_phase += delta * (6.0 + run * 6.0) * (1.0 if run > 0.05 else 0.0)
		var swing := sin(_phase) * 0.7 * run
		_leg_l.rotation.x = swing
		_leg_r.rotation.x = -swing
		_arm_l.rotation.x = -swing * 0.8
		_arm_r.rotation.x = swing * 0.8
		_torso.position.y = absf(sin(_phase)) * 0.05 * run
		_torso.rotation.x = -0.12 * run
		scale = scale.lerp(Vector3.ONE, 1.0 - exp(-12.0 * delta))
	else:
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, -0.6, 0.2)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.3, 0.2)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.6, 0.15)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.6, 0.15)
		var stretch := clampf(_vy / 25.0, -0.15, 0.15)
		scale = Vector3(1.0 - stretch * 0.5, 1.0 + stretch, 1.0 - stretch * 0.5)

	if _punch_t > 0.0:
		_punch_t -= delta
		var arm := _arm_r if _punch_arm == 0 else _arm_l
		arm.rotation.x = -1.6
		_torso.rotation.y = 0.35 if _punch_arm == 0 else -0.35
	else:
		_torso.rotation.y = lerpf(_torso.rotation.y, 0.0, 0.3)

	if _flash > 0.0:
		_flash -= delta
		_sweat_mat.albedo_color = Color(1, 0.4, 0.4)
	else:
		_sweat_mat.albedo_color = WHITE
