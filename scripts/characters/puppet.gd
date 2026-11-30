extends Node3D
## Процедурная анимация «шарнирных» NPC из tools/blender/people.py (пацаны, апашка).
## Части: hips → torso → head / upper_arm_L|R → forearm_L|R, hips → thigh_L|R → shin_L|R.
## Владелец каждый кадр задаёт move_speed / airborne; действия: punch(), throw(), hurt(), knock_out().

var model_path := ""
var feet_y := -0.85
var move_speed := 0.0
var airborne := false
var squat := false          # гопник «на кортах», пока не заметил Тому
var walk_rate := 2.4        # шагов в секунду при скорости 1 м/с (масштабируется)
var old_lady := false        # апашка: сутулится, ходит вперевалку

var _p := {}                 # имя части → Node3D
var _rest := {}              # имя → Vector3 (rest rotation)
var _rest_hips_y := 0.0
var _phase := 0.0
var _t := 0.0
var _squat_w := 0.0
var _act := ""
var _act_t := 0.0
var _act_len := 0.0
var _hurt := 0.0
var _ko := 0.0
var _flash := 0.0
var _overlay: StandardMaterial3D
var _cur := {}               # сглаженные углы


func _init(path := "", feet := -0.85) -> void:
	model_path = path
	feet_y = feet


func _ready() -> void:
	var inst: Node3D = load(model_path).instantiate()
	inst.rotation.y = PI
	inst.position.y = feet_y
	add_child(inst)
	_overlay = StandardMaterial3D.new()
	_overlay.albedo_color = Color(1, 1, 1, 0)
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for n in inst.find_children("*", "Node3D", true, false):
		var key := String(n.name)
		if key in ["hips", "torso", "head", "upper_arm_L", "upper_arm_R", "forearm_L", "forearm_R",
				"thigh_L", "thigh_R", "shin_L", "shin_R"]:
			_p[key] = n
			_rest[key] = (n as Node3D).rotation
			_cur[key] = Vector3.ZERO
		if n is MeshInstance3D:
			(n as MeshInstance3D).material_overlay = _overlay
			# голова без тени: козырёк кепки даёт «рябь» самозатенения на лице
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if key == "head" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _p.has("hips"):
		_rest_hips_y = (_p["hips"] as Node3D).position.y
	_phase = randf() * TAU
	_t = randf() * 10.0


func punch() -> void:
	_start("punch", 0.42)


func throw() -> void:
	_start("throw", 0.55)


func slap() -> void:
	_start("slap", 0.45)


func hurt() -> void:
	_hurt = 1.0
	_flash = 0.15


func knock_out() -> void:
	_ko = 0.001


func is_acting() -> bool:
	return _act != ""


func _start(n: String, len: float) -> void:
	_act = n
	_act_t = 0.0
	_act_len = len


## 0→1→0 «пик» внутри окна действия
static func _bump(x: float, a: float, peak: float, b: float) -> float:
	if x <= a or x >= b:
		return 0.0
	if x < peak:
		return smoothstep(a, peak, x)
	return 1.0 - smoothstep(peak, b, x)


func _process(delta: float) -> void:
	if _p.is_empty():
		return
	_t += delta
	_flash = maxf(_flash - delta, 0.0)
	_overlay.albedo_color = Color(1, 1, 1, 0.75 if _flash > 0.0 else 0.0)
	_hurt = maxf(_hurt - delta * 3.5, 0.0)
	_squat_w = move_toward(_squat_w, 1.0 if (squat and move_speed < 0.3) else 0.0, delta * 3.0)
	if _act != "":
		_act_t += delta
		if _act_t >= _act_len:
			_act = ""

	var spd := clampf(move_speed, 0.0, 7.0)
	var amt := clampf(spd / 3.5, 0.0, 1.0)
	_phase += delta * (1.2 + spd * walk_rate * 0.5) * PI
	var s := sin(_phase)
	var c := cos(_phase)

	var r := {}
	for k in _p.keys():
		r[k] = Vector3.ZERO
	var hips_drop := 0.0

	# --- дыхание и база
	var breath := sin(_t * 1.8) * 0.03
	r["torso"].x += breath * 0.5
	r["head"].x += -breath * 0.3
	r["upper_arm_L"].z = -0.09
	r["upper_arm_R"].z = 0.09
	r["forearm_L"].x = -0.15
	r["forearm_R"].x = -0.15
	if old_lady:
		r["torso"].x += 0.18
		r["head"].x -= 0.15
		r["forearm_L"].x = -0.9    # руки сложены перед собой
		r["forearm_R"].x = -0.9
		r["upper_arm_L"].x = -0.15
		r["upper_arm_R"].x = -0.15

	# --- ходьба/бег
	var stride := 0.55 + 0.25 * clampf((spd - 3.0) / 3.0, 0.0, 1.0)
	r["thigh_L"].x += -s * stride * amt
	r["thigh_R"].x += s * stride * amt
	r["shin_L"].x += maxf(0.0, -c) * 1.1 * amt + 0.05
	r["shin_R"].x += maxf(0.0, c) * 1.1 * amt + 0.05
	r["upper_arm_L"].x += s * 0.55 * amt
	r["upper_arm_R"].x += -s * 0.55 * amt
	r["forearm_L"].x += -0.45 * amt
	r["forearm_R"].x += -0.45 * amt
	r["torso"].y += s * 0.12 * amt
	r["torso"].x += 0.12 * amt * clampf(spd / 5.0, 0.0, 1.0)
	r["hips"].y += -s * 0.08 * amt
	if old_lady:
		r["hips"].z += s * 0.06 * amt   # вперевалку
	hips_drop -= absf(c) * 0.035 * amt

	# --- «на кортах»
	if _squat_w > 0.0:
		var w := _squat_w
		r["thigh_L"] = r["thigh_L"].lerp(Vector3(-1.75, 0, -0.28), w)
		r["thigh_R"] = r["thigh_R"].lerp(Vector3(-1.75, 0, 0.28), w)
		r["shin_L"] = r["shin_L"].lerp(Vector3(2.25, 0, 0), w)
		r["shin_R"] = r["shin_R"].lerp(Vector3(2.25, 0, 0), w)
		r["torso"] = r["torso"].lerp(Vector3(0.55, 0, 0), w)
		r["head"] = r["head"].lerp(Vector3(-0.45, sin(_t * 0.6) * 0.4, 0), w)
		r["upper_arm_L"] = r["upper_arm_L"].lerp(Vector3(-0.9, 0, -0.2), w)
		r["upper_arm_R"] = r["upper_arm_R"].lerp(Vector3(-0.9, 0, 0.2), w)
		r["forearm_L"] = r["forearm_L"].lerp(Vector3(-0.5, 0, 0), w)
		r["forearm_R"] = r["forearm_R"].lerp(Vector3(-0.9 - absf(sin(_t * 1.3)) * 0.6, 0, 0), w)   # семечки ко рту
		hips_drop -= 0.5 * w

	# --- в воздухе
	if airborne:
		r["thigh_L"].x = -0.6
		r["thigh_R"].x = 0.1
		r["shin_L"].x = 0.9
		r["shin_R"].x = 0.5
		r["upper_arm_L"].z = -0.9
		r["upper_arm_R"].z = 0.9

	# --- действия
	if _act != "":
		var x := _act_t / _act_len
		match _act:
			"punch":
				var wind := _bump(x, 0.0, 0.3, 0.45)
				var hit := _bump(x, 0.3, 0.45, 1.0)
				r["upper_arm_R"] += Vector3(-0.5, 0, 0.3) * wind + Vector3(-1.45, 0, -0.05) * hit
				r["forearm_R"] += Vector3(-1.6, 0, 0) * wind + Vector3(0.1, 0, 0) * hit
				r["upper_arm_L"] += Vector3(-0.9, 0, 0) * (wind + hit) * 0.7
				r["forearm_L"] += Vector3(-1.4, 0, 0) * (wind + hit) * 0.7
				r["torso"] += Vector3(0.1, 0.45, 0) * wind + Vector3(0.2, -0.5, 0) * hit
				r["thigh_L"].x += -0.35 * hit
				r["shin_L"].x += 0.3 * hit
			"throw", "slap":
				var up := _bump(x, 0.0, 0.4, 0.55)
				var go := _bump(x, 0.4, 0.55, 1.0)
				r["upper_arm_R"] += Vector3(-2.7, 0, 0.2) * up + Vector3(-1.3, 0, 0) * go
				r["forearm_R"] += Vector3(-1.2, 0, 0) * up
				r["torso"] += Vector3(-0.15, 0.3, 0) * up + Vector3(0.35, -0.35, 0) * go

	# --- удар по ней/нему
	if _hurt > 0.0:
		var h := sin(_hurt * PI) * _hurt
		r["torso"] += Vector3(-0.55, 0.2, 0) * h
		r["head"] += Vector3(-0.5, 0, 0.2) * h
		r["upper_arm_L"] += Vector3(-0.6, 0, -0.5) * h
		r["upper_arm_R"] += Vector3(-0.6, 0, 0.5) * h

	# --- сглаживание и применение
	var k := 1.0 - exp(-delta * 16.0)
	for key in _p.keys():
		_cur[key] = (_cur[key] as Vector3).lerp(r[key], k)
		(_p[key] as Node3D).rotation = _rest[key] + _cur[key]
	var hp: Node3D = _p["hips"]
	hp.position.y = lerpf(hp.position.y, _rest_hips_y + hips_drop, k)

	if _ko > 0.0:
		_ko = minf(_ko + delta * 2.5, 1.0)
		rotation.x = lerpf(0.0, -PI / 2, ease(_ko, 0.4))
		position.y = lerpf(0.0, feet_y + 0.25, _ko)
