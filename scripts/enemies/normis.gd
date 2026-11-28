extends CharacterBody3D
## Нормис: гоняется за Томой, бьёт при контакте. HP 3. Падает и роняет Bueno.
## Гнома не видит — возвращается домой.

signal defeated

const Util = preload("res://scripts/core/util.gd")
const Collectible = preload("res://scripts/objects/collectible.gd")

const GRAVITY := 28.0

var hp := 3
var label_text := "нормис"
var base_color := Color(0.85, 0.32, 0.3)
var chase_radius := 12.0
var speed_chase := 3.8
var damage := 10.0
var drop_bueno := 3
var size := 1.0               # 0.4 — таракан, 1 — человек

var _player: Node3D
var _home := Vector3.ZERO
var _stun := 0.0
var _attack_cd := 0.0
var _flash := 0.0
var _mat: StandardMaterial3D
var _body: Node3D


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 2       # слой 2 — враги (камера сквозь них не упирается)
	collision_mask = 1 | 2
	_home = global_position

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4 * size
	cap.height = 1.7 * size
	cs.shape = cap
	add_child(cs)

	_body = Node3D.new()
	_body.scale = Vector3.ONE * size
	add_child(_body)
	var torso := Util.capsule(0.4, 1.7, base_color)
	_mat = torso.mesh.material
	_body.add_child(torso)
	_body.add_child(Util.box(Vector3(0.6, 0.12, 0.7), Color(0.1, 0.1, 0.1), Vector3(0, 0.85, -0.12)))   # кепка
	for x in [-0.12, 0.12]:
		_body.add_child(Util.sphere(0.05, Color(0.05, 0.05, 0.05), Vector3(x, 0.5, -0.37)))
	add_child(Util.label3d(label_text, Vector3(0, 1.45 * size + 0.2, 0), 44))


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	_attack_cd -= delta
	_stun -= delta
	if _flash > 0.0:
		_flash -= delta
		_mat.albedo_color = Color(1, 1, 1)
	else:
		_mat.albedo_color = base_color

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var target := _home
	var chasing := false
	if _player and not _player.is_gnome and global_position.distance_to(_player.global_position) < chase_radius:
		target = _player.global_position
		chasing = true

	if _stun <= 0.0:
		var to := target - global_position
		to.y = 0.0
		var speed := speed_chase if chasing else 2.0
		if to.length() > 0.7 + 0.4 * size:
			var d := to.normalized()
			velocity.x = move_toward(velocity.x, d.x * speed, 20.0 * delta)
			velocity.z = move_toward(velocity.z, d.z * speed, 20.0 * delta)
			_body.rotation.y = atan2(-d.x, -d.z)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
			if chasing and _attack_cd <= 0.0:
				_attack_cd = 1.2
				_player.take_damage(damage, _player.global_position - global_position)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)

	move_and_slide()
	if global_position.y < -25.0:
		queue_free()


func take_hit(dir: Vector3, dmg := 1) -> void:
	hp -= dmg
	_stun = 0.5
	_flash = 0.15
	var flat := Vector3(dir.x, 0, dir.z)
	velocity = flat.normalized() * 9.0 * maxf(flat.length(), 1.0) + Vector3.UP * 4.0
	if hp <= 0:
		for i in drop_bueno:
			var c := Collectible.new()
			c.position = global_position + Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1))
			get_parent().call_deferred("add_child", c)
		defeated.emit()
		queue_free()
