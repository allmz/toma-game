extends CharacterBody3D
## Нормис: гоняется за Томой, бьёт при контакте, 3 удара — и падает, роняя Bueno.
## Гнома не видит.

const Util = preload("res://util.gd")
const Collectible = preload("res://collectible.gd")

const GRAVITY := 28.0
const CHASE_RADIUS := 12.0

var hp := 3
var _player: Node3D
var _home := Vector3.ZERO
var _stun := 0.0
var _attack_cd := 0.0
var _flash := 0.0
var _mat: StandardMaterial3D
var _body: Node3D


func _ready() -> void:
	_home = global_position

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.7
	cs.shape = cap
	add_child(cs)

	_body = Node3D.new()
	add_child(_body)
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.4
	cm.height = 1.7
	_mat = Util.make_mat(Color(0.85, 0.32, 0.3))
	cm.material = _mat
	mi.mesh = cm
	_body.add_child(mi)
	var cap_mi := MeshInstance3D.new()
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(0.6, 0.12, 0.7)
	cap_mesh.material = Util.make_mat(Color(0.1, 0.1, 0.1))
	cap_mi.mesh = cap_mesh
	cap_mi.position = Vector3(0, 0.85, -0.12)
	_body.add_child(cap_mi)

	var label := Label3D.new()
	label.text = "нормис"
	label.position = Vector3(0, 1.4, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.outline_size = 10
	add_child(label)


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	_attack_cd -= delta
	_stun -= delta
	if _flash > 0.0:
		_flash -= delta
		_mat.albedo_color = Color(1, 1, 1)
	else:
		_mat.albedo_color = Color(0.85, 0.32, 0.3)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var target := _home
	var chasing := false
	if _player and not _player.is_gnome and global_position.distance_to(_player.global_position) < CHASE_RADIUS:
		target = _player.global_position
		chasing = true

	if _stun <= 0.0:
		var to := target - global_position
		to.y = 0.0
		var speed := 3.8 if chasing else 2.0
		if to.length() > 1.1:
			var d := to.normalized()
			velocity.x = move_toward(velocity.x, d.x * speed, 20.0 * delta)
			velocity.z = move_toward(velocity.z, d.z * speed, 20.0 * delta)
			_body.rotation.y = atan2(-d.x, -d.z)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
			if chasing and _attack_cd <= 0.0:
				_attack_cd = 1.2
				_player.take_damage(10.0, _player.global_position - global_position)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)

	move_and_slide()
	if global_position.y < -20.0:
		queue_free()


func take_hit(dir: Vector3) -> void:
	hp -= 1
	_stun = 0.5
	_flash = 0.15
	velocity = Vector3(dir.x, 0, dir.z).normalized() * 9.0 + Vector3.UP * 4.0
	if hp <= 0:
		for i in 3:
			var c := Collectible.new()
			c.position = global_position + Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1))
			get_parent().call_deferred("add_child", c)
		queue_free()
