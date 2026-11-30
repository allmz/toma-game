extends CharacterBody3D
## Мини-босс «Апашка у подъезда». Медленно ходит за Томой, кидает тапки, бьёт тапком вблизи,
## задаёт вопросы (облачко над головой). На половине HP кидает по два тапка.
## После победы роняет палку.

signal hp_changed(hp: float)
signal defeated
signal said(text: String)

const Util = preload("res://scripts/core/util.gd")
const Projectile = preload("res://scripts/objects/projectile.gd")
const Puppet = preload("res://scripts/characters/puppet.gd")
const MODEL := "res://assets/models/people/apashka.glb"
const RiggedCharacter = preload("res://scripts/characters/rigged_character.gd")
const TRIPO := "res://assets/characters/apashka.glb"

const MAX_HP := 10.0
const GRAVITY := 28.0
const PHRASES := [
	"Ты чья?", "Шапку надень!", "Опять до утра гуляла?", "В наше время такого не было!",
	"Замуж когда?", "Что за свитшот такой?", "А ну стой!", "Я твоей маме всё расскажу!",
]

var hp := MAX_HP
var active := false
var dead := false

var _player: Node3D
var _throw_cd := 2.0
var _slap_cd := 0.0
var _phrase_cd := 1.0
var _stun := 0.0
var _flash := 0.0
var _body: Node3D
var _dress_mat: StandardMaterial3D
var _bubble: Label3D
var _puppet: Node3D
var _rig: Node3D
var _slap_t := -1.0


func _ready() -> void:
	add_to_group("bosses")
	collision_layer = 2
	collision_mask = 1 | 2
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 1.5
	cs.shape = cap
	add_child(cs)

	_body = Node3D.new()
	add_child(_body)
	if ResourceLoader.exists(TRIPO):
		_rig = RiggedCharacter.new("apashka")
		_rig.feet_y = -cap.height / 2.0
		_body.add_child(_rig)
		var slipper := Util.box(Vector3(0.1, 0.035, 0.26), Color(0.18, 0.5, 0.92))
		slipper.rotation_degrees = Vector3(0, 0, 90)
		slipper.position = Vector3(0.0, 0.09, 0.03)
		_rig.attach_to_hand(slipper)
	elif ResourceLoader.exists(MODEL):
		_puppet = Puppet.new(MODEL, -cap.height / 2.0)
		_puppet.old_lady = true
		_puppet.walk_rate = 3.2
		_body.add_child(_puppet)
		_puppet.ready.connect(_attach_slipper)
	else:
		var dress := Util.capsule(0.55, 1.5, Color(0.55, 0.3, 0.65))
		_dress_mat = dress.mesh.material
		_body.add_child(dress)
		_body.add_child(Util.sphere(0.24, Color(0.92, 0.75, 0.62), Vector3(0, 0.82, 0)))

	_bubble = Util.label3d("", Vector3(0, 1.9, 0), 52)
	_bubble.modulate = Color(1, 1, 0.8)
	add_child(_bubble)


func _attach_slipper() -> void:
	var arm: Node3D = _puppet._p.get("forearm_R")
	if arm == null:
		return
	var slipper := Util.box(Vector3(0.1, 0.035, 0.26), Color(0.18, 0.5, 0.92), Vector3(0.0, -0.27, 0.05))
	slipper.rotation_degrees = Vector3(-70, 0, 0)
	arm.add_child(slipper)


func activate() -> void:
	if active or dead:
		return
	active = true
	_player = get_tree().get_first_node_in_group("player")
	said.emit("АПАШКА: Куда это ты собралась?!")


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	_flash = maxf(_flash - delta, 0.0)
	if _dress_mat:
		_dress_mat.albedo_color = Color(1, 1, 1) if _flash > 0.0 else Color(0.55, 0.3, 0.65)
	if _puppet:
		_puppet.move_speed = 0.0 if _stun > 0.0 else Vector2(velocity.x, velocity.z).length()
	if _rig and not dead:
		_rig.set_motion(0.0 if _stun > 0.0 else Vector2(velocity.x, velocity.z).length(), is_on_floor(), velocity.y)

	if not active or dead or _player == null:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	_stun -= delta
	_throw_cd -= delta
	_slap_cd -= delta
	_phrase_cd -= delta
	var angry := hp <= MAX_HP / 2.0

	if _phrase_cd <= 0.0:
		_phrase_cd = 2.0 if angry else 3.0
		_bubble.text = PHRASES[randi() % PHRASES.size()]
		if _rig and not _rig.is_acting() and Vector2(velocity.x, velocity.z).length() < 0.5:
			_rig.play_action("angry_01", 1.4)

	var to := _player.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	var sees: bool = not _player.is_gnome

	if _stun <= 0.0 and sees:
		var d := to.normalized()
		_body.rotation.y = atan2(-d.x, -d.z)
		if dist > 1.6:
			var spd := 3.0 if angry else 2.3
			velocity.x = move_toward(velocity.x, d.x * spd, 15.0 * delta)
			velocity.z = move_toward(velocity.z, d.z * spd, 15.0 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 15.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 15.0 * delta)
			if _slap_cd <= 0.0:
				_slap_cd = 1.3
				if _rig:
					_rig.play_action("slash", 0.5)
				elif _puppet:
					_puppet.slap()
				_slap_t = 0.25
		if _slap_t >= 0.0:
			_slap_t -= delta
			if _slap_t < 0.0 and dist < 2.0:
				_player.take_damage(12.0, to)
				said.emit("*шлёп тапком*")
		if _throw_cd <= 0.0 and dist > 3.0:
			_throw_cd = 1.6 if angry else 2.2
			if _rig:
				_rig.play_action("slash", 0.55)
			elif _puppet:
				_puppet.throw()
			_throw_slipper(0.0)
			if angry:
				_throw_slipper(1.5)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
		if not sees and _phrase_cd > 1.5:
			_bubble.text = "Куда делась?.."
	move_and_slide()


func _throw_slipper(side: float) -> void:
	var p := Projectile.new()
	p.mesh = Util.box(Vector3(0.18, 0.08, 0.4), Color(0.2, 0.5, 0.95))
	p.damage = 8.0
	p.fall_gravity = 14.0
	var from := global_position + Vector3(0, 1.2, 0)
	var lead: Vector3 = Vector3(_player.velocity.x, 0, _player.velocity.z) * 0.5
	var right := Vector3.UP.cross(_player.global_position - global_position).normalized()
	var target: Vector3 = _player.global_position + lead + right * side
	p.velocity = Projectile.aim(from, target, 0.9, p.fall_gravity)
	p.spin = Vector3(0, 14, 0)
	get_parent().add_child(p)
	p.global_position = from


func take_hit(dir: Vector3, dmg := 1) -> void:
	if dead:
		return
	if not active:
		activate()
	hp = maxf(hp - dmg, 0.0)
	hp_changed.emit(hp)
	_stun = 0.35
	_flash = 0.15
	_slap_t = -1.0
	if _rig:
		_rig.flash_hurt()
	elif _puppet:
		_puppet.hurt()
	var flat := Vector3(dir.x, 0, dir.z)
	velocity = flat.normalized() * 5.0 + Vector3.UP * 3.0
	if hp <= 0.0:
		dead = true
		_bubble.text = "Ой, всё..."
		said.emit("Апашка ушла жаловаться маме. Путь свободен!")
		if _rig:
			_rig.set_motion(0.0, true, 0.0)
			_rig.play_death()
		elif _puppet:
			_puppet.move_speed = 0.0
			_puppet.knock_out()
		else:
			var tw := create_tween()
			tw.tween_property(_body, "rotation:x", -PI / 2, 0.5)
		defeated.emit()
