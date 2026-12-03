extends CharacterBody3D
## Босс «Апашка у подъезда» — уровень «ОПАСНЫЙ».
## Атаки (все с предупреждением — уворачивайся перекатом):
##   • тапок в лицо (во 2-й фазе — веером по три);
##   • шлепок вблизи: замах с «!» над головой → удар;
##   • «тапочный дождь»: красные круги на земле, через секунду туда падают тапки;
##   • «А НУ СТОЙ!»: присела, засветилась — и рывок по прямой.
## На половине HP — ярость: быстрее, больше тапок, рывок дважды. После победы роняет палку.

signal hp_changed(hp: float)
signal defeated
signal said(text: String)

const Util = preload("res://scripts/core/util.gd")
const Projectile = preload("res://scripts/objects/projectile.gd")
const AoeMarker = preload("res://scripts/objects/aoe_marker.gd")
const Puppet = preload("res://scripts/characters/puppet.gd")
const MODEL := "res://assets/models/people/apashka.glb"
const RiggedCharacter = preload("res://scripts/characters/rigged_character.gd")
const TRIPO := "res://assets/characters/apashka.glb"

const MAX_HP := 22.0
const TIER := "ОПАСНЫЙ"
const LEVEL := 3
const GRAVITY := 28.0
const PHRASES := [
	"Ты чья?", "Шапку надень!", "Опять до утра гуляла?", "В наше время такого не было!",
	"Замуж когда?", "Что за свитшот такой?", "А ну стой!", "Я твоей маме всё расскажу!",
]

enum Act { CHASE, SLAP_WINDUP, SLAP, THROW, RAIN, CHARGE_WINDUP, CHARGE, RECOVER }

var hp := MAX_HP
var max_hp := MAX_HP
var active := false
var dead := false

var _player: Node3D
var _act := Act.CHASE
var _act_t := 0.0
var _next_cd := 2.0           # пауза до следующей «большой» атаки
var _pattern := 0
var _charges_left := 0
var _charge_dir := Vector3.ZERO
var _charge_hit := false
var _phrase_cd := 1.0
var _stun := 0.0
var _frozen := 0.0
var _flash := 0.0
var _angry_announced := false
var _body: Node3D
var _dress_mat: StandardMaterial3D
var _bubble: Label3D
var _warn: Label3D
var _glow: OmniLight3D
var _puppet: Node3D
var _rig: Node3D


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
	else:
		var dress := Util.capsule(0.55, 1.5, Color(0.55, 0.3, 0.65))
		_dress_mat = dress.mesh.material
		_body.add_child(dress)

	_bubble = Util.label3d("", Vector3(0, 1.9, 0), 52)
	_bubble.modulate = Color(1, 1, 0.8)
	add_child(_bubble)
	_warn = Util.label3d("!", Vector3(0, 2.4, 0), 160)
	_warn.modulate = Color(1, 0.25, 0.2)
	_warn.visible = false
	add_child(_warn)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1, 0.3, 0.2)
	_glow.light_energy = 0.0
	_glow.omni_range = 3.5
	_glow.position.y = 0.6
	add_child(_glow)


func activate() -> void:
	if active or dead:
		return
	active = true
	_player = get_tree().get_first_node_in_group("player")
	said.emit("АПАШКА: Куда это ты собралась?! (◯/Ctrl — перекат от атак)")


func _angry() -> bool:
	return hp <= max_hp / 2.0


# ---------------------------------------------------------------- для супер-ульты Томы

func freeze(t: float) -> void:
	_frozen = t
	_set_act(Act.RECOVER, t)


func take_percent(frac: float) -> void:
	_apply_damage(max_hp * frac, Vector3.ZERO)


# ---------------------------------------------------------------- логика

func _set_act(a: Act, t: float) -> void:
	_act = a
	_act_t = t
	_warn.visible = a == Act.SLAP_WINDUP or a == Act.CHARGE_WINDUP
	_glow.light_energy = 2.5 if a == Act.CHARGE_WINDUP else 0.0


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	_flash = maxf(_flash - delta, 0.0)
	_frozen = maxf(_frozen - delta, 0.0)
	if _dress_mat:
		_dress_mat.albedo_color = Color(1, 1, 1) if _flash > 0.0 else Color(0.55, 0.3, 0.65)
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if _puppet:
		_puppet.move_speed = 0.0 if _stun > 0.0 else hspeed
	if _rig and not dead:
		_rig.set_motion(0.0 if (_stun > 0.0 or _frozen > 0.0) else hspeed, is_on_floor(), velocity.y)
	if _warn.visible:
		_warn.scale = Vector3.ONE * (1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.025))

	if not active or dead or _player == null:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	_stun -= delta
	_act_t -= delta
	_next_cd -= delta
	_phrase_cd -= delta
	var angry := _angry()
	if angry and not _angry_announced:
		_angry_announced = true
		said.emit("АПАШКА В ЯРОСТИ! «Я ВСЁ ВИДЕЛА!»")
		_next_cd = 0.6

	if _phrase_cd <= 0.0 and _act == Act.CHASE:
		_phrase_cd = 2.2 if angry else 3.2
		_bubble.text = PHRASES[randi() % PHRASES.size()]

	var to := _player.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	var d := to.normalized() if dist > 0.01 else Vector3.FORWARD
	var sees: bool = not _player.is_gnome

	if _stun > 0.0 or _frozen > 0.0:
		_slow(delta, 12.0)
		move_and_slide()
		return

	match _act:
		Act.CHASE:
			if not sees:
				_slow(delta, 10.0)
				if _phrase_cd > 1.5:
					_bubble.text = "Куда делась?.."
			else:
				_face(d)
				if dist > 1.7:
					var spd := 3.4 if angry else 2.6
					velocity.x = move_toward(velocity.x, d.x * spd, 15.0 * delta)
					velocity.z = move_toward(velocity.z, d.z * spd, 15.0 * delta)
				else:
					_slow(delta, 15.0)
					_set_act(Act.SLAP_WINDUP, 0.38 if angry else 0.5)
					if _rig:
						_rig.play_action("angry_01", 0.5)
				if _next_cd <= 0.0 and _act == Act.CHASE:
					_choose_big_attack(dist)
		Act.SLAP_WINDUP:
			_slow(delta, 20.0)
			_face(d)
			if _act_t <= 0.0:
				_set_act(Act.SLAP, 0.3)
				if _rig:
					_rig.play_action("slash", 0.45)
				elif _puppet:
					_puppet.slap()
		Act.SLAP:
			if _act_t <= 0.15 and _act_t + delta > 0.15:
				if dist < 2.1:
					_player.take_damage(16.0 if angry else 13.0, to)
					_bubble.text = "*ШЛЁП*"
			if _act_t <= 0.0:
				_set_act(Act.RECOVER, 0.45 if angry else 0.7)
		Act.THROW:
			_slow(delta, 20.0)
			_face(d)
			if _act_t <= 0.0:
				if angry:
					for s in [-2.2, 0.0, 2.2]:
						_throw_slipper(s)
				else:
					_throw_slipper(0.0)
				_set_act(Act.RECOVER, 0.5)
		Act.RAIN:
			_slow(delta, 20.0)
			if _act_t <= 0.0:
				_set_act(Act.RECOVER, 1.0)
		Act.CHARGE_WINDUP:
			_slow(delta, 25.0)
			_face(d)
			_charge_dir = d
			if _act_t <= 0.0:
				_set_act(Act.CHARGE, 0.9)
				_charge_hit = false
				_bubble.text = "А НУ СТОЙ!!!"
		Act.CHARGE:
			velocity.x = _charge_dir.x * 10.5
			velocity.z = _charge_dir.z * 10.5
			if not _charge_hit and dist < 1.5:
				_charge_hit = true
				_player.take_damage(20.0, to + _charge_dir)
			if _act_t <= 0.0 or (get_slide_collision_count() > 0 and _hit_wall()):
				_charges_left -= 1
				if _charges_left > 0:
					_set_act(Act.CHARGE_WINDUP, 0.45)
				else:
					_set_act(Act.RECOVER, 1.1)
					_bubble.text = "Ох, спина..."
		Act.RECOVER:
			_slow(delta, 12.0)
			if _act_t <= 0.0:
				_set_act(Act.CHASE, 0.0)
	move_and_slide()


func _hit_wall() -> bool:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if absf(c.get_normal().y) < 0.5 and c.get_collider() != _player:
			return true
	return false


func _choose_big_attack(dist: float) -> void:
	var angry := _angry()
	_pattern += 1
	var pick := _pattern % 3
	if pick == 0 or dist > 9.0:
		_set_act(Act.THROW, 0.35)
		if _rig:
			_rig.play_action("slash", 0.55)
		elif _puppet:
			_puppet.throw()
		_next_cd = 1.6 if angry else 2.4
	elif pick == 1:
		_set_act(Act.RAIN, 1.6)
		_slipper_rain(7 if angry else 5)
		_bubble.text = "ТАПКИ!"
		_next_cd = 3.0 if angry else 4.0
	else:
		_charges_left = 2 if angry else 1
		_set_act(Act.CHARGE_WINDUP, 0.6 if angry else 0.8)
		_bubble.text = "Ну всё..."
		_next_cd = 3.0 if angry else 4.0


func _slow(delta: float, k: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, k * delta)
	velocity.z = move_toward(velocity.z, 0.0, k * delta)


func _face(d: Vector3) -> void:
	_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-d.x, -d.z), 0.25)


func _slipper_mesh() -> Node3D:
	return Util.box(Vector3(0.18, 0.08, 0.4), Color(0.2, 0.5, 0.95))


func _throw_slipper(side: float) -> void:
	var p := Projectile.new()
	p.mesh = _slipper_mesh()
	p.damage = 10.0
	p.fall_gravity = 14.0
	var from := global_position + Vector3(0, 1.2, 0)
	var lead: Vector3 = Vector3(_player.velocity.x, 0, _player.velocity.z) * 0.45
	var right := Vector3.UP.cross(_player.global_position - global_position).normalized()
	var target: Vector3 = _player.global_position + lead + right * side
	p.velocity = Projectile.aim(from, target, 0.8, p.fall_gravity)
	p.spin = Vector3(0, 14, 0)
	get_parent().add_child(p)
	p.global_position = from


func _slipper_rain(n: int) -> void:
	## Круги вокруг Томы (один — прямо под ней), через 1.1 с туда падают тапки.
	var base := _player.global_position
	for i in n:
		var off := Vector3.ZERO
		if i > 0:
			var a := randf() * TAU
			off = Vector3(cos(a), 0, sin(a)) * randf_range(1.8, 4.5)
		var m := AoeMarker.new()
		m.radius = 1.5
		m.delay = 1.1 + i * 0.12
		m.damage = 12.0
		m.color = Color(1.0, 0.35, 0.2)
		get_parent().add_child(m)
		m.global_position = _ground(base + off)
		_drop_visual_slipper(m.global_position, m.delay)


func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 6.0, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.position if r else Vector3(p.x, p.y - 0.8, p.z)


func _drop_visual_slipper(at: Vector3, t: float) -> void:
	var s := _slipper_mesh()
	get_parent().add_child(s)
	s.global_position = at + Vector3(0, 12.0, 0)
	s.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	var tw := s.create_tween()
	tw.tween_property(s, "global_position", at + Vector3(0, 0.1, 0), t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.8)
	tw.tween_property(s, "scale", Vector3.ONE * 0.01, 0.3)
	tw.tween_callback(s.queue_free)


func take_hit(dir: Vector3, dmg := 1.0) -> void:
	if dead:
		return
	if not active:
		activate()
	_apply_damage(dmg, dir)
	# во время рывка удары её не останавливают
	if _act != Act.CHARGE:
		_stun = 0.3
		if _act == Act.SLAP_WINDUP:
			_set_act(Act.CHASE, 0.0)


func _apply_damage(dmg: float, dir: Vector3) -> void:
	if dead:
		return
	hp = maxf(hp - dmg, 0.0)
	hp_changed.emit(hp)
	_flash = 0.15
	if _rig:
		_rig.flash_hurt()
	elif _puppet:
		_puppet.hurt()
	var flat := Vector3(dir.x, 0, dir.z)
	if flat.length() > 0.01 and _act != Act.CHARGE:
		velocity = flat.normalized() * 4.0 + Vector3.UP * 2.5
	if hp <= 0.0:
		dead = true
		_set_act(Act.RECOVER, 99.0)
		_warn.visible = false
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
