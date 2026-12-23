extends CharacterBody3D
## Тома. Бег, спринт, прыжок + двойной прыжок, койот-тайм, буфер прыжка,
## гринд по рельсам, комбо из 3 ударов, оружие, ульта «гном», камера от 3-го лица.

signal message(text: String)
signal died

const TomaModel = preload("res://scripts/player/toma_model.gd")
const RiggedCharacter = preload("res://scripts/characters/rigged_character.gd")
const HitFx = preload("res://scripts/objects/hit_fx.gd")
const HealFx = preload("res://scripts/objects/heal_fx.gd")
const SuperDance = preload("res://scripts/player/super_dance.gd")

const WALK_SPEED := 4.7
const SPRINT_SPEED := 7.7
const GNOME_SPEED := 6.4
const GROUND_ACCEL := 45.0
const AIR_ACCEL := 18.0
const GRAVITY := 28.0
const JUMP_VELOCITY := 9.6
const DOUBLE_JUMP_VELOCITY := 8.6
const GNOME_JUMP_VELOCITY := 7.5
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.12
const GRIND_SPEED_MIN := 9.0
const GRIND_SPEED_MAX := 16.0
const FEET_NORMAL := 0.8
const FEET_GNOME := 0.3
const GNOME_DURATION := 8.0
const MOUSE_SENS := 0.0025
const COMBO_WINDOW := 0.75
const HIT_DELAY := 0.13          # удар засчитывается в момент «попадания» анимации
const ATTACK_SLOW := 0.35        # насколько замедляемся во время удара на земле
const CAM_DIST := 3.3
const AIM_RADIUS := 3.2
const COMBO_DAMAGE := [1, 1, 2]
const ROLL_TIME := 0.5
const ROLL_SPEED := 11.5
const ROLL_IFRAMES := 0.38
const ROLL_COOLDOWN := 0.22
const HEAL_PER_BUENO := 6.0
const HEAL_INTERVAL := 0.07
const PAD_LOOK_SPEED := 2.8
const CROUCH_SPEED := 3.0
const CROUCH_HEIGHT := 1.0

var spawn_point := Vector3.ZERO
var max_hp := 100.0
var hp := 100.0
var ult := 0.0
var ult_passive := 4.0           # ед./сек; на уровнях можно поменять
var is_gnome := false
var gnome_timer := 0.0
var grinding := false
var controls_enabled := true
var external_velocity := Vector3.ZERO   # толкает/тянет извне (боссы, ветер); сбрасывается каждый кадр
var super_meter := 0.0           # 0..100 — «бразильский танец» (R1 / X)
var dancing := false
var rolling: bool:
	get:
		return _roll_t > 0.0
## Неуязвима: перекат (i-frames), гном-ульта, танец
var invulnerable: bool:
	get:
		return _roll_iframe > 0.0 or is_gnome or dancing

var crouching := false
var _cs: CollisionShape3D
var _roll_t := 0.0
var _roll_iframe := 0.0
var _roll_cd := 0.0
var _roll_dir := Vector3.FORWARD
var _perfect_used := false
var _roll_pivot: Node3D
var _heal_cd := 0.0
var _dance: Node

var _want_exit_gnome := false
var _coyote := 0.0
var _jump_buffer := 0.0
var _can_double_jump := true
var _attack_cd := 0.0
var _hurt_cd := 0.0
var _combo_index := 0
var _combo_timer := 0.0
var _attack_t := 0.0            # сколько ещё длится текущий удар (для замедления)
var _pending_hit := -1.0        # таймер до засчитывания удара
var _pending_dmg := 1
var _pending_knock := 1.0

var _rail: Path3D = null
var _grind_offset := 0.0
var _grind_dir := 1.0
var _grind_speed := 0.0
var _grind_cooldown := 0.0

var cam_yaw := 0.0
var cam_pitch := -0.35

var model: Node3D
var _body: Node3D
var _capsule: CapsuleShape3D
var _cam_pivot: Node3D
var _spring: SpringArm3D
var camera: Camera3D
var _punch_area: Area3D
var _punch_shape: SphereShape3D
var _punch_fx: MeshInstance3D
var _punch_fx_t := 0.0
var _swing_sound: AudioStreamPlayer3D
var _impact_sound: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("player")
	if DisplayServer.get_name() != "headless":
		_swing_sound = _sword_sound("sword_swing", -11.0)
		_impact_sound = _sword_sound("sword_hit", -9.0)
	collision_mask = 1 | 2
	spawn_point = global_position
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.3

	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.4
	_capsule.height = 1.6
	_cs = CollisionShape3D.new()
	_cs.shape = _capsule
	add_child(_cs)

	_body = Node3D.new()
	add_child(_body)
	# точка вращения переката — примерно центр «клубочка» Томы
	_roll_pivot = Node3D.new()
	_roll_pivot.position = Vector3(0, -0.35, 0)
	_body.add_child(_roll_pivot)
	if ResourceLoader.exists("res://assets/characters/toma.glb"):
		model = RiggedCharacter.new("toma")
	else:
		model = TomaModel.new()
	model.position = Vector3(0, 0.35, 0)
	_roll_pivot.add_child(model)
	model.set_weapon(Game.weapon)

	_punch_area = Area3D.new()
	_punch_area.position = Vector3(0, 0, -0.9)
	_punch_area.collision_mask = 1 | 2
	var pcs := CollisionShape3D.new()
	_punch_shape = SphereShape3D.new()
	_punch_shape.radius = 0.85
	pcs.shape = _punch_shape
	_punch_area.add_child(pcs)
	_body.add_child(_punch_area)

	_punch_fx = MeshInstance3D.new()
	var fxm := SphereMesh.new()
	fxm.radius = 0.3
	fxm.height = 0.6
	var fxmat := StandardMaterial3D.new()
	fxmat.albedo_color = Color(1, 1, 0.7, 0.7)
	fxmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fxmat.emission_enabled = true
	fxmat.emission = Color(1, 0.9, 0.4)
	fxm.material = fxmat
	_punch_fx.mesh = fxm
	_punch_fx.position = Vector3(0, 0.1, -0.95)
	_punch_fx.visible = false
	_body.add_child(_punch_fx)

	_cam_pivot = Node3D.new()
	_cam_pivot.top_level = true
	add_child(_cam_pivot)
	_cam_pivot.global_position = global_position + Vector3(0, 0.9, 0)
	_spring = SpringArm3D.new()
	_spring.spring_length = CAM_DIST
	_spring.margin = 0.2
	_spring.collision_mask = 1
	_spring.add_excluded_object(get_rid())
	_cam_pivot.add_child(_spring)
	camera = Camera3D.new()
	camera.fov = 64.0
	camera.h_offset = 0.35          # камера чуть из-за плеча — Тома не загораживает обзор
	var cam_shape := SphereShape3D.new()
	cam_shape.radius = 0.18
	_spring.shape = cam_shape
	_spring.add_child(camera)
	camera.current = true


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sensitivity := MOUSE_SENS * Game.camera_sensitivity
		cam_yaw -= event.screen_relative.x * sensitivity
		cam_pitch = clampf(cam_pitch - event.screen_relative.y * sensitivity, -1.3, 0.5)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_hurt_cd = maxf(_hurt_cd - delta, 0.0)
	_grind_cooldown = maxf(_grind_cooldown - delta, 0.0)
	_combo_timer = maxf(_combo_timer - delta, 0.0)
	if _combo_timer <= 0.0:
		_combo_index = 0
	_attack_t = maxf(_attack_t - delta, 0.0)
	_roll_cd = maxf(_roll_cd - delta, 0.0)
	_roll_iframe = maxf(_roll_iframe - delta, 0.0)
	_heal_cd = maxf(_heal_cd - delta, 0.0)
	if _pending_hit >= 0.0:
		_pending_hit -= delta
		if _pending_hit < 0.0:
			_resolve_hit()

	if controls_enabled and Input.is_action_just_pressed("jump"):
		_jump_buffer = JUMP_BUFFER
	else:
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)

	if controls_enabled and Input.is_action_just_pressed("reset"):
		respawn()
		return

	_update_ult(delta)

	if grinding:
		_process_grind(delta)
	else:
		_process_move(delta)
		_try_start_grind()

	if controls_enabled and not rolling and Input.is_action_just_pressed("attack"):
		attack()
	if controls_enabled and Input.is_action_just_pressed("ult"):
		_toggle_gnome()
	if controls_enabled and Input.is_action_just_pressed("dodge"):
		start_roll()
	if controls_enabled and Input.is_action_just_pressed("heal"):
		try_heal()
	if controls_enabled and Input.is_action_just_pressed("super"):
		try_super()

	external_velocity = Vector3.ZERO
	if global_position.y < -25.0:
		message.emit("Тома упала. Назад к чекпоинту")
		respawn()


func _process(delta: float) -> void:
	var look := Game.pad_look()
	if look != Vector2.ZERO and not get_tree().paused and not dancing:
		var sensitivity := PAD_LOOK_SPEED * Game.camera_sensitivity
		cam_yaw -= look.x * sensitivity * delta
		cam_pitch = clampf(cam_pitch - look.y * sensitivity * 0.7 * delta, -1.3, 0.5)
	_update_roll_visual()
	var head_y := 0.75
	if is_gnome:
		head_y = 0.35
	elif crouching:
		head_y = 0.3
	var target := global_position + Vector3(0, head_y, 0)
	_cam_pivot.global_position = _cam_pivot.global_position.lerp(target, 1.0 - exp(-15.0 * delta))
	_cam_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)
	var want_len := CAM_DIST
	if is_gnome:
		want_len = 2.2
	elif dancing:
		want_len = 4.6
	_spring.spring_length = lerpf(_spring.spring_length, want_len, 1.0 - exp(-5.0 * delta))

	_punch_fx.visible = false

	var hv := Vector3(velocity.x, 0, velocity.z)
	model.set_motion(0.0 if grinding else hv.length(), is_on_floor() or grinding, velocity.y)


# ---------------------------------------------------------------- движение

func _process_move(delta: float) -> void:
	if _roll_t > 0.0:
		_process_roll(delta)
		return
	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Basis(Vector3.UP, cam_yaw) * Vector3(input.x, 0, input.y)
	if dir.length() > 1.0:
		dir = dir.normalized()

	var on_floor := is_on_floor()
	_update_crouch(on_floor)
	var target_speed := WALK_SPEED
	if is_gnome:
		target_speed = GNOME_SPEED
	elif crouching:
		target_speed = CROUCH_SPEED
	elif controls_enabled and Input.is_action_pressed("sprint"):
		target_speed = SPRINT_SPEED
	if not is_gnome and not crouching and Game.item_count("earbuds") > 0:
		target_speed *= 1.05

	if on_floor:
		_coyote = COYOTE_TIME
		_can_double_jump = true
	else:
		_coyote = maxf(_coyote - delta, 0.0)
		velocity.y -= GRAVITY * delta
		if velocity.y > 0.0 and not Input.is_action_pressed("jump"):
			velocity.y -= GRAVITY * 0.8 * delta

	if _attack_t > 0.0 and on_floor:
		target_speed *= ATTACK_SLOW
	var accel := GROUND_ACCEL if on_floor else AIR_ACCEL
	var hv := Vector3(velocity.x, 0, velocity.z).move_toward(dir * target_speed, accel * delta)
	velocity.x = hv.x
	velocity.z = hv.z

	if _jump_buffer > 0.0 and _coyote > 0.0 and crouching:
		_jump_buffer = 0.0      # под потолком из приседа не прыгнуть
	elif _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = GNOME_JUMP_VELOCITY if is_gnome else JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0
	elif controls_enabled and Input.is_action_just_pressed("jump") and _coyote <= 0.0 and _can_double_jump and not is_gnome:
		velocity.y = DOUBLE_JUMP_VELOCITY
		_can_double_jump = false
		if model.has_method("double_jump"):
			model.double_jump()
		_jump_buffer = 0.0

	velocity += external_velocity
	move_and_slide()
	velocity -= Vector3(external_velocity.x, 0, external_velocity.z)

	if dir.length() > 0.1 and _attack_t <= 0.0:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-12.0 * delta))


# ---------------------------------------------------------------- рельсы

func _feet() -> float:
	return FEET_GNOME if is_gnome else FEET_NORMAL


func _try_start_grind() -> void:
	if _grind_cooldown > 0.0 or velocity.y > 2.0:
		return
	var feet := global_position - Vector3(0, _feet(), 0)
	for node in get_tree().get_nodes_in_group("rails"):
		var path := node as Path3D
		if path == null:
			continue
		var local := path.to_local(feet)
		var closest := path.curve.get_closest_point(local)
		if closest.distance_to(local) < 0.55:
			grinding = true
			_rail = path
			_grind_offset = path.curve.get_closest_offset(local)
			var hv := Vector3(velocity.x, 0, velocity.z)
			_grind_dir = 1.0 if hv.dot(_rail_tangent()) >= 0.0 else -1.0
			_grind_speed = clampf(hv.length(), GRIND_SPEED_MIN, GRIND_SPEED_MAX)
			_can_double_jump = true
			return


func _rail_tangent() -> Vector3:
	var c := _rail.curve
	var total := c.get_baked_length()
	var a := c.sample_baked(clampf(_grind_offset - 0.2, 0.0, total))
	var b := c.sample_baked(clampf(_grind_offset + 0.2, 0.0, total))
	return (_rail.global_transform.basis * (b - a)).normalized()


func _process_grind(delta: float) -> void:
	var c := _rail.curve
	var total := c.get_baked_length()
	var tangent := _rail_tangent() * _grind_dir
	_grind_speed = clampf(_grind_speed - tangent.y * GRAVITY * 0.5 * delta + 2.0 * delta, GRIND_SPEED_MIN, GRIND_SPEED_MAX)
	_grind_offset += _grind_dir * _grind_speed * delta

	if _grind_offset <= 0.0 or _grind_offset >= total:
		_end_grind(tangent * _grind_speed + Vector3.UP * 4.0)
		return

	global_position = _rail.to_global(c.sample_baked(_grind_offset)) + Vector3(0, _feet(), 0)
	velocity = tangent * _grind_speed
	_body.rotation.y = atan2(-tangent.x, -tangent.z)

	if controls_enabled and Input.is_action_just_pressed("jump"):
		_end_grind(tangent * _grind_speed + Vector3.UP * JUMP_VELOCITY)
		_jump_buffer = 0.0


func _end_grind(v: Vector3) -> void:
	grinding = false
	_rail = null
	velocity = v
	_grind_cooldown = 0.35


# ---------------------------------------------------------------- бой

var gnome_attack: Callable


func attack() -> void:
	if dancing or _attack_cd > 0.0:
		return
	if is_gnome:
		if gnome_attack.is_valid() and gnome_attack.call():
			model.punch(0)
			_attack_cd = 0.34
		return
	var dmg: int = COMBO_DAMAGE[_combo_index]
	var finisher := _combo_index == 2
	var ws := Game.SWORD_STATS
	dmg += int(ws.dmg)
	var reach: float = ws.reach
	_punch_shape.radius = reach
	_punch_area.position = Vector3(0, 0.1, -0.45 - reach * 0.6)

	_aim_at_nearest_enemy()
	model.punch(_combo_index)
	if _swing_sound:
		_swing_sound.pitch_scale = [1.03, 1.10, .91][_combo_index]
		_swing_sound.play()
	_attack_cd = (0.42 if finisher else 0.28) * float(ws.speed)
	_attack_t = (0.45 if finisher else 0.32) * float(ws.speed)
	_combo_index = (_combo_index + 1) % 3
	_combo_timer = COMBO_WINDOW
	_pending_hit = HIT_DELAY
	_pending_dmg = dmg
	_pending_knock = 1.8 if finisher else 1.0
	# маленький рывок вперёд, как в action-играх
	if is_on_floor():
		var fwd := -_body.global_transform.basis.z
		velocity.x += fwd.x * 1.8
		velocity.z += fwd.z * 1.8


func _sword_sound(id: String, gain: float) -> AudioStreamPlayer3D:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = load("res://assets/audio/foley/%s.wav" % id)
	sound.volume_db = gain
	sound.unit_size = 4.0
	add_child(sound)
	return sound


func _aim_at_nearest_enemy() -> void:
	## Автонаведение: разворачиваемся к ближайшему врагу перед ударом.
	var best: Node3D = null
	var best_d := AIM_RADIUS
	for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("bosses"):
		var n := e as Node3D
		if n == null or not n.is_inside_tree():
			continue
		var d := n.global_position - global_position
		d.y = 0.0
		if d.length() < best_d:
			best_d = d.length()
			best = n
	if best:
		var d2 := best.global_position - global_position
		_body.rotation.y = atan2(-d2.x, -d2.z)


func _resolve_hit() -> void:
	_punch_fx_t = 0.15
	var fwd := -_body.global_transform.basis.z
	var knock := _pending_knock
	var hit_any := false
	for b in _punch_area.get_overlapping_bodies():
		if b == self:
			continue
		_spawn_hit_fx(b as Node3D, knock)
		if b is RigidBody3D:
			(b as RigidBody3D).apply_central_impulse((fwd * 6.0 + Vector3.UP * 2.5) * knock)
			add_ult(4.0)
			hit_any = true
		elif b.has_method("take_hit"):
			b.take_hit(fwd * knock, _pending_dmg)
			add_ult(12.0)
			hit_any = true
	if hit_any:
		if _impact_sound:
			_impact_sound.play()
		_hitstop(0.06 if knock < 1.5 else 0.1)


func _spawn_hit_fx(b: Node3D, knock: float) -> void:
	if b == null or not (b is RigidBody3D or b.has_method("take_hit")):
		return
	var fx := HitFx.new()
	fx.strength = 0.8 if knock < 1.5 else 1.25
	get_parent().add_child(fx)
	# точка между Томой и целью, на уровне груди цели
	var p := b.global_position.lerp(global_position, 0.3)
	p.y = maxf(b.global_position.y + 0.2, global_position.y + 0.1)
	fx.global_position = p


func _hitstop(t: float) -> void:
	## «Стоп-кадр» при попадании — удар ощущается тяжелее.
	Engine.time_scale = 0.05
	await get_tree().create_timer(t, true, false, true).timeout
	Engine.time_scale = 1.0


func take_damage(amount: float, from_dir: Vector3) -> void:
	if invulnerable:
		if _roll_iframe > 0.0 and not _perfect_used:
			_perfect_dodge()
		return
	if _hurt_cd > 0.0:
		return
	add_super(3.0)
	_hurt_cd = 0.8
	var armor := 0.05 * (int(Game.item_count("sweatshirt") > 0) + int(Game.item_count("gold_chain") > 0))
	hp -= amount * (1.0 - armor)
	model.flash_hurt()
	if grinding:
		_end_grind(Vector3.ZERO)
	var flat := Vector3(from_dir.x, 0, from_dir.z)
	if flat.length() > 0.01:
		velocity = flat.normalized() * 8.0 + Vector3.UP * 5.0
	if hp <= 0.0:
		message.emit("Тома упала... назад к чекпоинту")
		died.emit()
		respawn()


func heal(amount: float) -> void:
	hp = minf(hp + amount, max_hp)


func collect(value: int, golden: bool, key := "") -> void:
	if golden:
		if Game.add_golden(key):
			message.emit("ЗОЛОТОЙ BUENO!")
	else:
		Game.add_bueno(value)


func set_checkpoint(p: Vector3) -> void:
	spawn_point = p


# ---------------------------------------------------------------- ульта «гном»

func add_ult(v: float) -> void:
	ult = minf(ult + v, 100.0)


func _update_ult(delta: float) -> void:
	if is_gnome:
		gnome_timer -= delta
		heal(15.0 * delta)
		if gnome_timer <= 0.0:
			_want_exit_gnome = true
		if _want_exit_gnome:
			_try_exit_gnome()
	else:
		ult = minf(ult + ult_passive * delta, 100.0)


func _toggle_gnome() -> void:
	if is_gnome:
		_want_exit_gnome = true
		return
	if grinding:
		return
	if ult < 100.0:
		message.emit("Ульта ещё не накопилась (%d%%)" % int(ult))
		return
	if crouching:
		_set_crouch(false)
	ult = 0.0
	is_gnome = true
	gnome_timer = GNOME_DURATION
	_want_exit_gnome = false
	_capsule.radius = 0.18
	_capsule.height = 0.6
	global_position.y -= FEET_NORMAL - FEET_GNOME
	_body.scale = Vector3.ONE * 0.375
	model.set_gnome(true)
	message.emit("Тома стала гномом! Враги её не видят, HP лечится")


func _try_exit_gnome() -> void:
	var up := FEET_NORMAL - FEET_GNOME
	var params := PhysicsShapeQueryParameters3D.new()
	var test_shape := CapsuleShape3D.new()
	test_shape.radius = 0.17
	test_shape.height = 1.6
	params.shape = test_shape
	params.transform = Transform3D(Basis(), global_position + Vector3(0, up + 0.05, 0))
	params.exclude = [get_rid()]
	if get_world_3d().direct_space_state.intersect_shape(params, 1).size() > 0:
		return
	_force_exit_gnome()


func _force_exit_gnome() -> void:
	if not is_gnome:
		return
	is_gnome = false
	_want_exit_gnome = false
	_capsule.radius = 0.4
	_capsule.height = 1.6
	global_position.y += FEET_NORMAL - FEET_GNOME
	_body.scale = Vector3.ONE
	model.set_gnome(false)


# ---------------------------------------------------------------- присед

func _update_crouch(on_floor: bool) -> void:
	var want := controls_enabled and Input.is_action_pressed("crouch") and not is_gnome and not dancing
	if want and not crouching and on_floor:
		_set_crouch(true)
	elif crouching and (not want or not on_floor):
		if _can_stand():
			_set_crouch(false)
		elif not on_floor:
			pass


func _set_crouch(on: bool) -> void:
	crouching = on
	_capsule.height = CROUCH_HEIGHT if on else 1.6
	_cs.position.y = -(1.6 - CROUCH_HEIGHT) / 2.0 if on else 0.0
	if model.has_method("set_crouch"):
		model.set_crouch(on)


func _can_stand() -> bool:
	var params := PhysicsShapeQueryParameters3D.new()
	var test := CapsuleShape3D.new()
	test.radius = 0.36
	test.height = 1.5
	params.shape = test
	params.transform = Transform3D(Basis(), global_position + Vector3(0, 0.05, 0))
	params.exclude = [get_rid()]
	params.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()


# ---------------------------------------------------------------- перекат

func start_roll() -> void:
	if _roll_t > 0.0 or _roll_cd > 0.0 or is_gnome or dancing or grinding:
		return
	if not is_on_floor() and _coyote <= 0.0:
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Basis(Vector3.UP, cam_yaw) * Vector3(input.x, 0, input.y)
	if dir.length() < 0.2:
		dir = -_body.global_transform.basis.z     # без направления — катимся вперёд
	_roll_dir = Vector3(dir.x, 0, dir.z).normalized()
	_body.rotation.y = atan2(-_roll_dir.x, -_roll_dir.z)
	if crouching and _can_stand():
		_set_crouch(false)
	_roll_t = ROLL_TIME
	_roll_iframe = ROLL_IFRAMES
	_perfect_used = false
	_attack_t = 0.0
	_pending_hit = -1.0
	_combo_index = 0
	if model.has_method("has_anim") and model.has_anim("roll"):
		model.force_full_body = true
		model.play_action("roll", ROLL_TIME)


func _process_roll(delta: float) -> void:
	_roll_t -= delta
	var k := 1.0 - _roll_t / ROLL_TIME
	var spd := ROLL_SPEED * (1.0 - 0.55 * k * k)
	velocity.x = _roll_dir.x * spd
	velocity.z = _roll_dir.z * spd
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	velocity += external_velocity * 0.4
	move_and_slide()
	if _roll_t <= 0.0:
		_roll_t = 0.0
		_roll_cd = ROLL_COOLDOWN
		if "force_full_body" in model:
			model.force_full_body = false


func _update_roll_visual() -> void:
	## Без отдельной анимации — мультяшный кувырок всей модели вокруг центра.
	if _roll_t > 0.0 and not (model.has_method("has_anim") and model.has_anim("roll")):
		var k := clampf(1.0 - _roll_t / ROLL_TIME, 0.0, 1.0)
		var e := k * k * (3.0 - 2.0 * k)
		_roll_pivot.rotation.x = -TAU * e
		var squash := sin(k * PI)
		_roll_pivot.scale = Vector3(1.0 + 0.1 * squash, 1.0 - 0.3 * squash, 1.0 + 0.1 * squash)
		_roll_pivot.position.y = -0.35 - 0.25 * squash
	else:
		_roll_pivot.rotation.x = 0.0
		_roll_pivot.scale = Vector3.ONE
		_roll_pivot.position.y = -0.35


func _perfect_dodge() -> void:
	## Увернулась в последний момент: замедление времени и бонус к танцу.
	_perfect_used = true
	add_super(8.0)
	message.emit("Идеальный уворот!")
	Engine.time_scale = 0.35
	await get_tree().create_timer(0.35, true, false, true).timeout
	if Engine.time_scale < 1.0:
		Engine.time_scale = 1.0


# ---------------------------------------------------------------- лечение за Bueno

func try_heal() -> void:
	if _heal_cd > 0.0 or dancing:
		return
	_heal_cd = HEAL_INTERVAL
	if hp >= max_hp:
		message.emit("HP и так полное")
		return
	if Game.bueno <= 0:
		message.emit("Нет Bueno — нечем лечиться")
		return
	Game.add_bueno(-1)
	heal(HEAL_PER_BUENO)
	var fx := HealFx.new()
	add_child(fx)
	fx.position = Vector3(0, 0.2, 0)


# ---------------------------------------------------------------- супер-ульта: танец

func add_super(v: float) -> void:
	if not dancing:
		super_meter = minf(super_meter + v, 100.0)


func try_super() -> void:
	if dancing or is_gnome or grinding:
		return
	if super_meter < 100.0:
		message.emit("Танец ещё не готов (%d%%)" % int(super_meter))
		return
	if not is_on_floor():
		return
	super_meter = 0.0
	dancing = true
	controls_enabled = false
	velocity = Vector3.ZERO
	_dance = SuperDance.new()
	_dance.player = self
	get_parent().add_child(_dance)
	_dance.finished.connect(_on_dance_finished)


func _on_dance_finished() -> void:
	dancing = false
	controls_enabled = true
	_dance = null


func respawn() -> void:
	if _dance and is_instance_valid(_dance):
		_dance.stop()
	_roll_t = 0.0
	_force_exit_gnome()
	grinding = false
	_rail = null
	hp = max_hp
	velocity = Vector3.ZERO
	global_position = spawn_point
