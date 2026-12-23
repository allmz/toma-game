extends CharacterBody3D
## Нормис: гоняется за Томой, бьёт при контакте. Падает и роняет Bueno.
## Гнома не видит — возвращается домой.

signal defeated
signal hp_changed(hp: float)

const Util = preload("res://scripts/core/util.gd")
const Collectible = preload("res://scripts/objects/collectible.gd")
const Puppet = preload("res://scripts/characters/puppet.gd")
const RiggedCharacter = preload("res://scripts/characters/rigged_character.gd")
const HpBar3D = preload("res://scripts/ui/hp_bar_3d.gd")
const ItemPickup = preload("res://scripts/objects/item_pickup.gd")

const GRAVITY := 28.0

var hp := 3.0
var max_hp := 0.0
var drops: Dictionary = {}    # предметы при победе: id -> шанс (0..1)
var _hp_bar: Node3D
var _frozen := 0.0
var label_text := "нормис"
var base_color := Color(0.85, 0.32, 0.3)
var chase_radius := 12.0
var _calm := 2.0          # первые секунды уровня враги не нападают
var speed_chase := 3.8
var damage := 10.0
var attacks_enabled := true
var drop_bueno := 3
var size := 1.0               # 0.4 — таракан, 1 — человек
var model := ""               # people/<model>.glb; пусто — по цвету
var rig_id := "patsan"         # можно назначить существующего персонажа конкретному врагу
var visual_scene: PackedScene
var damage_filter: Callable
var return_on_fall := false
var _puppet: Node3D
var _rig: Node3D             # Tripo-модель (RiggedCharacter), если есть
var _squat := true
var _punch_t := -1.0
var bark_line := ""
var bark_mixer: Node
var _bark_in := randf_range(1.2, 3.2)
var _limbs: Array[Node3D] = []
var _styled_model: Node3D
var _stride := 0.0

var _player: Node3D
var _home := Vector3.ZERO
var _stun := 0.0
var _attack_cd := 0.0
var _flash := 0.0
var _mat: StandardMaterial3D
var _body: Node3D


func _ready() -> void:
	add_to_group("enemies")
	if max_hp <= 0.0:
		max_hp = hp
	_hp_bar = HpBar3D.new()
	_hp_bar.position = Vector3(0, 1.25 * size + 0.15, 0)
	add_child(_hp_bar)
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
	add_child(_body)
	if size < 0.7 and ResourceLoader.exists("res://assets/models/enemies/cockroach.glb"):
		_build_roach(cap.height)
		return
	_body.scale = Vector3.ONE * size
	if visual_scene:
		_styled_model = visual_scene.instantiate() as Node3D
		_styled_model.position.y = -0.85
		_styled_model.rotation.y = PI
		_body.add_child(_styled_model)
		for limb_name in ["ArmLeft", "ArmRight", "LegLeft", "LegRight"]:
			var limb := _styled_model.find_child(limb_name, true, false) as Node3D
			if limb:
				_limbs.append(limb)
		return
	if _build_puppet(cap.height / size):
		return
	var torso := Util.capsule(0.4, 1.7, base_color)
	_mat = torso.mesh.material
	_body.add_child(torso)
	_body.add_child(Util.box(Vector3(0.6, 0.12, 0.7), Color(0.1, 0.1, 0.1), Vector3(0, 0.85, -0.12)))   # кепка
	for x in [-0.12, 0.12]:
		_body.add_child(Util.sphere(0.05, Color(0.05, 0.05, 0.05), Vector3(x, 0.5, -0.37)))
	if label_text != "" and _puppet == null and _rig == null:
		add_child(Util.label3d(label_text, Vector3(0, 1.45 * size + 0.2, 0), 44))


func _build_puppet(height: float) -> bool:
	if ResourceLoader.exists("res://assets/characters/%s.glb" % rig_id):
		_rig = RiggedCharacter.new(rig_id)
		_rig.target_height = randf_range(1.72, 1.84)
		_rig.feet_y = -height / 2.0
		_rig.idle_name = "squat"
		_body.add_child(_rig)
		# небольшой разброс, чтобы толпа не выглядела клонами
		_rig.scale = Vector3(randf_range(0.95, 1.08), 1.0, randf_range(0.95, 1.05))
		_mat = null
		return true
	if model == "":
		model = "patsan_red" if base_color.r > base_color.b + 0.15 else ("patsan_blue" if base_color.b > base_color.r + 0.1 else "patsan_black")
	var path := "res://assets/models/people/%s.glb" % model
	if not ResourceLoader.exists(path):
		return false
	_puppet = Puppet.new(path, -height / 2.0)
	_puppet.squat = true
	_body.add_child(_puppet)
	return true


var _legs: Array = []
var _antennae: Array = []
var _roach := false
var _anim_t := 0.0


func _build_roach(height: float) -> void:
	_roach = true
	var inst: Node3D = load("res://assets/models/enemies/cockroach.glb").instantiate()
	inst.scale = Vector3.ONE * 1.1
	inst.rotation.y = PI
	inst.position.y = -height / 2.0
	_body.add_child(inst)
	_mat = StandardMaterial3D.new()   # для вспышки при ударе — через overlay
	_mat.albedo_color = Color(1, 1, 1, 0.0)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for n in inst.find_children("*", "Node3D", true, false):
		if n.name.begins_with("leg_"):
			_legs.append(n)
		elif n.name.begins_with("antenna_"):
			_antennae.append(n)
		if n is MeshInstance3D:
			(n as MeshInstance3D).material_overlay = _mat


func _animate_roach(delta: float) -> void:
	var moving := Vector2(velocity.x, velocity.z).length() > 0.3
	_anim_t += delta * (22.0 if moving else 4.0)
	for i in _legs.size():
		var leg: Node3D = _legs[i]
		leg.rotation.x = sin(_anim_t + i * 2.1) * (0.6 if moving else 0.08)
	for i in _antennae.size():
		(_antennae[i] as Node3D).rotation.z = sin(_anim_t * 0.7 + i) * 0.25
	_body.position.y = absf(sin(_anim_t)) * (0.02 if moving else 0.0)


func _animate_limbs(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	_stride += delta * (4.0 + speed * 2.0)
	var stride := sin(_stride) * minf(speed * 0.11, 0.42)
	var strike := clampf(1.0 - _punch_t / 0.25, 0.0, 1.0) if _punch_t >= 0.0 else 0.0
	_limbs[0].rotation.x = stride
	_limbs[1].rotation.x = -stride - strike * 1.35
	if _limbs.size() == 4:
		_limbs[2].rotation.x = -stride
		_limbs[3].rotation.x = stride
	else:
		_styled_model.position.y = -0.77 + 0.10 * sin(_stride * 0.55)


func _update_bark(delta: float) -> void:
	if not bark_mixer or bark_line.is_empty():
		return
	_bark_in -= delta
	if _bark_in <= 0.0:
		_bark_in = randf_range(14.0, 20.0) if bark_mixer.say_mob(bark_line) else 1.0


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	_attack_cd -= delta
	_stun -= delta
	_frozen = maxf(_frozen - delta, 0.0)
	if _roach:
		_animate_roach(delta)
		_flash = maxf(_flash - delta, 0.0)
		_mat.albedo_color = Color(1, 1, 1, 0.8 if _flash > 0.0 else 0.0)
	elif _rig:
		_flash = maxf(_flash - delta, 0.0)
		var rv := Vector2(velocity.x, velocity.z).length()
		_rig.set_motion(0.0 if _stun > 0.0 else rv, is_on_floor(), velocity.y)
	elif _puppet:
		_flash = maxf(_flash - delta, 0.0)
		var hv := Vector2(velocity.x, velocity.z).length()
		_puppet.move_speed = 0.0 if _stun > 0.0 else hv
		_puppet.airborne = not is_on_floor() and velocity.y > 1.0
	elif _limbs.size() >= 2:
		_animate_limbs(delta)
	elif _mat and _flash > 0.0:
		_flash -= delta
		_mat.albedo_color = Color(1, 1, 1)
	elif _mat:
		_mat.albedo_color = base_color

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	_calm = maxf(_calm - delta, 0.0)
	var target := _home
	var chasing := false
	var notice := chase_radius * (0.4 if _player and _player.get("crouching") and not chasing_now() else 1.0)
	if _calm <= 0.0 and _player and not _player.is_gnome and global_position.distance_to(_player.global_position) < notice:
		target = _player.global_position
		chasing = true
		_update_bark(delta)
	_was_chasing = chasing
	_squat = not chasing and global_position.distance_to(_home) < 1.0
	if _puppet:
		_puppet.squat = _squat
	if _rig:
		_rig.idle_name = "squat" if _squat else "idle"
	if _punch_t >= 0.0:
		_punch_t -= delta
		if attacks_enabled and _punch_t < 0.0 and _stun <= 0.0 and _player and global_position.distance_to(_player.global_position) < 1.9:
			_player.take_damage(damage, _player.global_position - global_position)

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
			if attacks_enabled and chasing and _attack_cd <= 0.0:
				_attack_cd = 1.2
				if _rig:
					_rig.play_action("box_01", 0.45)
					_punch_t = 0.2
				elif _puppet:
					_puppet.punch()
					_punch_t = 0.18    # урон — в момент выноса кулака
				elif _limbs.size() >= 2:
					_punch_t = 0.25
				else:
					_player.take_damage(damage, _player.global_position - global_position)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)

	move_and_slide()
	if global_position.y < -25.0:
		if return_on_fall:
			velocity = Vector3.ZERO
			global_position = _home
		else:
			queue_free()


var _was_chasing := false


## Уже гонится — присед не помогает спрятаться.
func chasing_now() -> bool:
	return _was_chasing


func add_rig_prop(scene: PackedScene, bone: String, offset: Vector3) -> void:
	if _rig:
		_rig.attach_prop(scene, bone, offset)


## Временно останавливает врага и сбрасывает замах.
func freeze(t: float) -> void:
	_frozen = t
	_stun = maxf(_stun, t)
	_punch_t = -1.0


## Урон в долях максимального HP (танец Томы — 5% за волну).
func take_percent(frac: float) -> void:
	take_hit(Vector3.ZERO, maxf(max_hp * frac, 0.01))


func take_hit(dir: Vector3, dmg := 1.0) -> void:
	if hp <= 0:
		return
	if damage_filter.is_valid():
		dmg = damage_filter.call(dmg)
		if dmg <= 0.0:
			return
	hp -= dmg
	hp_changed.emit(maxf(hp, 0.0))
	_hp_bar.set_value(hp / max_hp)
	_stun = maxf(0.5, _frozen)
	_flash = 0.15
	_punch_t = -1.0
	if _rig:
		_rig.flash_hurt()
	elif _puppet:
		_puppet.hurt()
	var flat := Vector3(dir.x, 0, dir.z)
	if flat.length() > 0.01:
		velocity = flat.normalized() * 9.0 * maxf(flat.length(), 1.0) + Vector3.UP * 4.0
	if hp <= 0:
		_hp_bar.visible = false
		for id in drops:
			if randf() < float(drops[id]):
				var it := ItemPickup.new()
				it.item_id = id
				it.position = global_position + Vector3(randf_range(-0.6, 0.6), 0.2, randf_range(-0.6, 0.6))
				get_parent().call_deferred("add_child", it)
		for i in drop_bueno:
			var c := Collectible.new()
			c.position = global_position + Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1))
			get_parent().call_deferred("add_child", c)
		defeated.emit()
		if _rig or _puppet:
			# падает навзничь, потом исчезает
			remove_from_group("enemies")
			collision_layer = 0
			set_physics_process(false)
			if _rig:
				_rig.play_death()
			else:
				_puppet.knock_out()
			var tw := create_tween()
			tw.tween_interval(1.4)
			tw.tween_property(self, "scale", Vector3(1, 0.01, 1), 0.25)
			tw.tween_callback(queue_free)
		else:
			queue_free()
