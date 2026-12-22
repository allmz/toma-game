extends RefCounted
## Steers the production car with the same input actions as keyboard and controller.


static func drive(level: Node, tick: int) -> void:
	var car = level.player_car
	var curve: Curve3D = level.track
	var off := curve.get_closest_offset(car.position)
	var look := 8.0 + absf(car.speed) * 0.30
	var target := curve.sample_baked(fposmod(off + look, level.track_len))
	var d: Vector3 = target - car.position
	var error := wrapf(atan2(-d.x,-d.z) - car._yaw, -PI, PI)
	var steer := clampf(error * 2.5, -1.0, 1.0)
	var p0 := curve.sample_baked(fposmod(off + 2.0, level.track_len))
	var p1 := curve.sample_baked(fposmod(off + 15.0, level.track_len))
	var p2 := curve.sample_baked(fposmod(off + 28.0, level.track_len))
	var bend := (p1 - p0).angle_to(p2 - p1)
	var target_speed := lerpf(36.5, 16.0, clampf(maxf(bend, absf(error) * 1.1), 0.0, 1.0))
	_action("move_forward", clampf(target_speed / car.max_speed, 0.32, 1.0) if car.speed < target_speed + 2.7 else 0.0)
	_action("move_back", 1.0 if car.speed > target_speed + 2.7 else 0.0)
	_action("move_left", maxf(0.0, steer))
	_action("move_right", maxf(0.0, -steer))
	_action("sprint", float(bend < 0.075 and absf(error) < 0.13 and car.nitro > 18.0 and car.speed > 25.0))
	_action("reset", float(car._stuck_t > 1.7 and tick % 10 == 0))


static func _action(id: String, amount: float) -> void:
	if amount > 0.0001:
		Input.action_press(id, amount)
	elif Input.is_action_pressed(id):
		Input.action_release(id)
