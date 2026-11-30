extends CharacterBody3D
## Тома. Бег, спринт, прыжок + двойной прыжок, койот-тайм, буфер прыжка,
## гринд по рельсам, комбо из 3 ударов, оружие, ульта «гном», камера от 3-го лица.

signal message(text: String)
signal died

const TomaModel = preload("res://scripts/player/toma_model.gd")
const RiggedCharacter = preload("res://scripts/characters/rigged_character.gd")
const HitFx = preload("res://scripts/objects/hit_fx.gd")

const WALK_SPEED := 5.8
const SPRINT_SPEED := 8.8
const GNOME_SPEED := 7.0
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


func _ready() -> void:
	add_to_group("player")
	collision_mask = 1 | 2
	spawn_point = global_position
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.3

	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.4
	_capsule.height = 1.6
	var cs := CollisionShape3D.new()
	cs.shape = _capsule
	add_child(cs)

	_body = Node3D.new()
	add_child(_body)
	if ResourceLoader.exists("res://assets/characters/toma.glb"):
		model = RiggedCharacter.new("toma")
	else:
		model = TomaModel.new()
	_body.add_child(model)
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
		cam_yaw -= event.relative.x * MOUSE_SENS
		cam_pitch = clampf(cam_pitch - event.relative.y * MOUSE_SENS, -1.3, 0.5)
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

	if controls_enabled and Input.is_action_just_pressed("attack"):
		attack()
	if controls_enabled and Input.is_action_just_pressed("ult"):
		_toggle_gnome()

	external_velocity = Vector3.ZERO
	if global_position.y < -25.0:
		message.emit("Тома упала. Назад к чекпоинту")
		respawn()


func _process(delta: float) -> void:
	var target := global_position + Vector3(0, 0.35 if is_gnome else 0.75, 0)
	_cam_pivot.global_position = _cam_pivot.global_position.lerp(target, 1.0 - exp(-15.0 * delta))
	_cam_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)
	_spring.spring_length = lerpf(_spring.spring_length, 2.2 if is_gnome else CAM_DIST, 1.0 - exp(-5.0 * delta))

	_punch_fx.visible = false

	var hv := Vector3(velocity.x, 0, velocity.z)
	model.set_motion(0.0 if grinding else hv.length(), is_on_floor() or grinding, velocity.y)


# ---------------------------------------------------------------- движение

func _process_move(delta: float) -> void:
	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Basis(Vector3.UP, cam_yaw) * Vector3(input.x, 0, input.y)
	if dir.length() > 1.0:
		dir = dir.normalized()

	var target_speed := WALK_SPEED
	if is_gnome:
		target_speed = GNOME_SPEED
	elif controls_enabled and Input.is_action_pressed("sprint"):
		target_speed = SPRINT_SPEED

	var on_floor := is_on_floor()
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

	if _jump_buffer > 0.0 and _coyote > 0.0:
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

func attack() -> void:
	if is_gnome or _attack_cd > 0.0:
		return
	var dmg: int = COMBO_DAMAGE[_combo_index]
	var finisher := _combo_index == 2
	var reach := 0.85
	if Game.weapon == "stick":
		dmg += 1
		reach = 1.25
	_punch_shape.radius = reach
	_punch_area.position = Vector3(0, 0.1, -0.45 - reach * 0.6)

	_aim_at_nearest_enemy()
	model.punch(_combo_index)
	_attack_cd = 0.42 if finisher else 0.28
	_attack_t = 0.45 if finisher else 0.32
	_combo_index = (_combo_index + 1) % 3
	_combo_timer = COMBO_WINDOW
	_pending_hit = HIT_DELAY
	_pending_dmg = dmg
	_pending_knock = 1.8 if finisher else 1.0
	# маленький рывок вперёд, как в action-играх
	if is_on_floor():
		var fwd := -_body.global_transform.basis.z
		velocity.x += fwd.x * 2.5
		velocity.z += fwd.z * 2.5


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
	if _hurt_cd > 0.0:
		return
	_hurt_cd = 0.8
	hp -= amount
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


func set_weapon(w: String) -> void:
	Game.set_weapon(w)
	model.set_weapon(w)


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


func respawn() -> void:
	_force_exit_gnome()
	grinding = false
	_rail = null
	hp = max_hp
	velocity = Vector3.ZERO
	global_position = spawn_point
