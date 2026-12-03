extends CharacterBody3D
## Аркадная машина. Игрок: W/S — газ/тормоз, A/D — руль, Space — ручник (дрифт), Shift — нитро.
## Бот: едет по кривой трассы. Прогресс по трассе считает race-скрипт через update_progress().

const Util = preload("res://scripts/core/util.gd")

const GRAVITY := 30.0

var is_ai := false
var is_traffic := false        # мирный поток: медленно, своей полосой, в зачёт не идёт
var headlights := false
var model_path := ""           # реальная модель машины (GLB); пусто — простая коробочная
var driver_name := "Тома"
var body_color := Color(0.506, 0.847, 0.816)   # Тиффани
var max_speed := 38.0
var accel := 16.0
var controls_enabled := false

# ИИ
var track: Curve3D
var track_length := 1.0
var lane := 0.0
var ai_speed := 29.0
var ai_bonus := 0.0
var target_lane := 0.0        # куда перестраивается бот (гонка задаёт: блок, обгон, объезд потока)
var on_straight := false

# прогресс
var progress := 0.0
var finished := false
var finish_time := 0.0
var _last_offset := -1.0

var speed := 0.0
var nitro := 100.0
var boosting := false
var drifting := false
var _yaw := 0.0
var _vel := Vector3.ZERO
var _wheels: Array = []
var _wheel_spin := 0.0
var _stuck_t := 0.0


func _ready() -> void:
	_yaw = rotation.y
	rotation = Vector3.ZERO
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.9, 0.9, 4.4)
	cs.shape = sh
	cs.position = Vector3(0, 0.45, 0)
	add_child(cs)
	_build_visual()


func _build_visual() -> void:
	var v := Node3D.new()
	v.name = "Visual"
	add_child(v)
	if model_path != "" and ResourceLoader.exists(model_path):
		_build_model(v)
	else:
		_build_box_car(v)
	if headlights:
		for x in [-0.6, 0.6]:
			var sl := SpotLight3D.new()
			sl.position = Vector3(x, 0.7, -2.1)
			sl.rotation_degrees = Vector3(-6, 0, 0)
			sl.light_color = Color(1.0, 0.95, 0.85)
			sl.light_energy = 6.0
			sl.spot_range = 45.0
			sl.spot_angle = 28.0
			sl.shadow_enabled = false
			v.add_child(sl)
	if is_ai and not is_traffic:
		var l := Util.label3d(driver_name, Vector3(0, 2.3, 0), 40)
		l.modulate = Color(1, 0.9, 0.5)
		l.no_depth_test = false
		v.add_child(l)


func _build_model(v: Node3D) -> void:
	var inst: Node3D = load(model_path).instantiate()
	v.add_child(inst)
	# подгоняем длину под 4.4 м, колёса на землю; модель смотрит в +Z → разворачиваем
	var box := AABB()
	var first := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var bb := mi.transform * mi.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	var long := maxf(box.size.z, box.size.x)
	var k := 4.4 / maxf(long, 0.01)
	inst.scale = Vector3.ONE * k
	if box.size.x > box.size.z:
		inst.rotation.y = PI / 2
	else:
		inst.rotation.y = PI
	inst.position.y = -box.position.y * k
	# фары и стопы светятся поверх модели
	for x in [-0.62, 0.62]:
		var hl := Util.box(Vector3(0.3, 0.08, 0.04), Color(1, 1, 0.9), Vector3(x, 0.72, -2.2))
		hl.mesh.material = Util.glow_mat(Color(1, 1, 0.85), 3.0)
		v.add_child(hl)
		var tl := Util.box(Vector3(0.36, 0.07, 0.04), Color(1, 0.1, 0.1), Vector3(x, 0.8, 2.2))
		tl.mesh.material = Util.glow_mat(Color(1, 0.08, 0.08), 2.5)
		v.add_child(tl)


func _build_box_car(v: Node3D) -> void:
	v.add_child(Util.box(Vector3(1.9, 0.55, 4.4), body_color, Vector3(0, 0.55, 0)))
	v.add_child(Util.box(Vector3(1.6, 0.25, 1.4), body_color, Vector3(0, 0.9, -1.4)))       # капот
	var glass := Util.box(Vector3(1.45, 0.5, 1.9), Color(0.12, 0.15, 0.2), Vector3(0, 1.08, 0.2))
	v.add_child(glass)
	if not is_traffic:
		v.add_child(Util.box(Vector3(0.08, 0.5, 0.2), Color(0.1, 0.1, 0.1), Vector3(-0.55, 1.05, 1.95)))
		v.add_child(Util.box(Vector3(0.08, 0.5, 0.2), Color(0.1, 0.1, 0.1), Vector3(0.55, 1.05, 1.95)))
		v.add_child(Util.box(Vector3(1.9, 0.07, 0.5), Color(0.1, 0.1, 0.1), Vector3(0, 1.32, 2.0)))
	for x in [-0.65, 0.65]:
		var hl := Util.box(Vector3(0.35, 0.15, 0.05), Color(1, 1, 0.9), Vector3(x, 0.65, -2.21))
		hl.mesh.material = Util.glow_mat(Color(1, 1, 0.85), 3.0)
		v.add_child(hl)
		var tl := Util.box(Vector3(0.4, 0.1, 0.05), Color(1, 0.1, 0.1), Vector3(x, 0.7, 2.21))
		tl.mesh.material = Util.glow_mat(Color(1, 0.1, 0.1), 2.0)
		v.add_child(tl)
	for x in [-0.95, 0.95]:
		for z in [-1.4, 1.4]:
			var w := Util.cylinder(0.38, 0.3, Color(0.08, 0.08, 0.08), Vector3(x, 0.38, z))
			w.rotation_degrees = Vector3(0, 0, 90)
			v.add_child(w)
			_wheels.append(w)


func forward() -> Vector3:
	return Vector3(-sin(_yaw), 0, -cos(_yaw))


func set_heading(yaw: float) -> void:
	_yaw = yaw


func _physics_process(delta: float) -> void:
	var throttle := 0.0
	var steer := 0.0
	var handbrake := false
	boosting = false

	if controls_enabled and not finished:
		if is_ai:
			var cmd := _ai_drive()
			throttle = cmd.x
			steer = cmd.y
		else:
			throttle = Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
			steer = Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
			handbrake = Input.is_action_pressed("jump")
			boosting = Input.is_action_pressed("sprint") and nitro > 0.0 and throttle > 0.0
	elif finished:
		throttle = 0.0

	var top := (ai_speed + ai_bonus) if is_ai else max_speed
	if is_ai and on_straight and not is_traffic:
		top += 2.5       # на прямых соперники «дожимают»
	if is_traffic:
		top = ai_speed
	var acc := accel
	if boosting:
		top += 12.0
		acc += 14.0
		nitro = maxf(nitro - 35.0 * delta, 0.0)

	if throttle > 0.0:
		speed = move_toward(speed, top * throttle, acc * delta)
	elif throttle < 0.0:
		if speed > 0.5:
			speed = move_toward(speed, 0.0, 32.0 * delta)
		else:
			speed = move_toward(speed, -8.0, 10.0 * delta)
	else:
		speed = move_toward(speed, 0.0, 6.0 * delta)
	if speed > top + 0.5:
		speed = move_toward(speed, top, 20.0 * delta)

	drifting = handbrake and absf(speed) > 10.0
	var steer_rate := 1.9 if not drifting else 2.8
	var speed_factor := clampf(absf(speed) / 12.0, 0.0, 1.0) * (1.0 - clampf((absf(speed) - 25.0) / 40.0, 0.0, 0.35))
	_yaw += steer * steer_rate * speed_factor * signf(speed if absf(speed) > 0.1 else 1.0) * delta
	if drifting:
		speed = move_toward(speed, 0.0, 6.0 * delta)
		nitro = minf(nitro + 18.0 * delta, 100.0)

	var desired := forward() * speed
	var grip := 2.2 if drifting else 9.0
	var flat := Vector3(_vel.x, 0, _vel.z).lerp(desired, clampf(grip * delta, 0.0, 1.0))
	_vel.x = flat.x
	_vel.z = flat.z
	if is_on_floor():
		_vel.y = -1.0
	else:
		_vel.y -= GRAVITY * delta

	velocity = _vel
	move_and_slide()
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var n := col.get_normal()
		if absf(n.y) < 0.5:
			speed *= 0.992
			_vel = _vel.slide(n) + Vector3(n.x, 0, n.z) * 1.5

	get_node("Visual").rotation.y = _yaw
	var cs: CollisionShape3D = get_child(0)
	cs.rotation.y = _yaw
	_wheel_spin += speed * delta / 0.38
	for w in _wheels:
		w.rotation.x = _wheel_spin

	if global_position.y < -20.0 and track:
		_reset_to_track()
	# застрял (носом в отбойник) — бот сам возвращается на трассу
	var real_v := get_real_velocity()
	if controls_enabled and not finished and Vector2(real_v.x, real_v.z).length() < 3.0:
		_stuck_t += delta
		if is_ai and _stuck_t > 2.0:
			_reset_to_track()
			_stuck_t = 0.0
	else:
		_stuck_t = 0.0


func _ai_drive() -> Vector2:
	var local := global_position
	var off := track.get_closest_offset(local)
	var look := 10.0 + absf(speed) * 0.35
	var p: Vector3 = track.sample_baked(fposmod(off + look, track_length))
	var t0: Vector3 = track.sample_baked(fposmod(off + look + 1.0, track_length)) - p
	var right := Vector3.UP.cross(t0).normalized() * -1.0
	p += right * lane
	var to := p - global_position
	to.y = 0.0
	var want_yaw := atan2(-to.x, -to.z)
	var diff := wrapf(want_yaw - _yaw, -PI, PI)
	var steer := clampf(diff * 2.5, -1.0, 1.0)
	# сбрасываем скорость перед крутыми поворотами
	var a: Vector3 = track.sample_baked(fposmod(off + 5.0, track_length))
	var b: Vector3 = track.sample_baked(fposmod(off + 30.0, track_length))
	var c: Vector3 = track.sample_baked(fposmod(off + 55.0, track_length))
	var bend := (b - a).normalized().angle_to((c - b).normalized())
	var throttle := 1.0
	on_straight = bend < 0.12
	if absf(speed) > lerpf(ai_speed + ai_bonus, 17.0, clampf(bend / 1.2, 0.0, 1.0)):
		throttle = -0.4
	lane = move_toward(lane, target_lane, 2.2 * get_physics_process_delta_time())
	return Vector2(throttle, steer)


func update_progress() -> void:
	if track == null:
		return
	var off := track.get_closest_offset(global_position)
	if _last_offset < 0.0:
		_last_offset = off
		if off > track_length * 0.5:
			progress = off - track_length
		else:
			progress = off
		return
	var d := off - _last_offset
	if d < -track_length * 0.5:
		d += track_length
	elif d > track_length * 0.5:
		d -= track_length
	progress += d
	_last_offset = off


func _reset_to_track() -> void:
	var off := track.get_closest_offset(global_position)
	var p := track.sample_baked(off)
	var p2 := track.sample_baked(fposmod(off + 2.0, track_length))
	global_position = p + Vector3(0, 1.0, 0)
	var d := p2 - p
	_yaw = atan2(-d.x, -d.z)
	speed = 0.0
	_vel = Vector3.ZERO
