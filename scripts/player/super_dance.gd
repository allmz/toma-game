extends Node3D
## Супер-ульта «Бразильский танец». Тома танцует ~5.6 с под свою песню, враги вокруг замирают,
## на каждый «бит» волна бьёт всех в радиусе на 5% их максимального HP — всего 20%.
## Песня: res://assets/music/super_ult.ogg (пока её нет — играет трек из радио).

signal finished

const DURATION := 5.6
const RADIUS := 16.0
const PULSES := [1.3, 2.5, 3.7, 4.9]
const PER_PULSE := 0.05

const FLOOR_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add;
uniform float fade = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;
	float a = atan(p.y, p.x);
	float ring = floor(r * 6.0);
	float sector = floor((a + 3.14159) / 6.28318 * 12.0);
	float cell = mod(ring + sector + floor(TIME * 4.0), 3.0);
	vec3 c = cell < 1.0 ? vec3(1.0, 0.3, 0.65) : (cell < 2.0 ? vec3(0.35, 0.9, 0.85) : vec3(1.0, 0.85, 0.25));
	float edge = smoothstep(1.0, 0.85, r);
	float grid = step(0.08, fract(r * 6.0)) * step(0.06, fract((a + 3.14159) / 6.28318 * 12.0));
	ALBEDO = c * (0.35 + 0.65 * grid);
	ALPHA = 0.55 * edge * fade;
}
"""

var player: Node3D
var _t := 0.0
var _pulse_i := 0
var _targets: Array = []
var _music: AudioStreamPlayer
var _lights: Array = []
var _floor_mat: ShaderMaterial
var _done := false


func _ready() -> void:
	global_position = player.global_position + Vector3(0, -0.78, 0)
	# кто попал под танец
	for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("bosses"):
		var n := e as Node3D
		if n == null or not n.is_inside_tree():
			continue
		if n.global_position.distance_to(player.global_position) <= RADIUS:
			_targets.append(n)
			if n.has_method("freeze"):
				n.freeze(DURATION + 0.4)
	# танец
	var m = player.model
	if m and m.has_method("hold"):
		m.hold("samba" if m.has_anim("samba") else "dance_01")
	# музыка
	var audio = get_parent().get("stage_audio")
	if DisplayServer.get_name() != "headless" and (audio == null or not audio.combat_active()):
		var track: Dictionary = preload("res://scripts/audio/playlist.gd").draw()
		_music = AudioStreamPlayer.new()
		_music.stream = load(track.path)
		_music.volume_db = float(track.gain)
		add_child(_music)
		_music.play()
	_build_floor()
	_build_lights()
	_build_confetti()
	var hud = get_tree().current_scene.get("hud") if get_tree().current_scene else null
	if hud and hud.has_method("show_big"):
		hud.show_big("Я ТЕБЯ МОГНУ!", 1.6)


func _build_floor() -> void:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(RADIUS * 0.7, RADIUS * 0.7)
	mi.mesh = q
	var sh := Shader.new()
	sh.code = FLOOR_SHADER
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = sh
	mi.material_override = _floor_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.03
	add_child(mi)


func _build_lights() -> void:
	for i in 3:
		var l := OmniLight3D.new()
		l.light_color = [Color(1, 0.3, 0.7), Color(0.3, 0.95, 0.9), Color(1, 0.85, 0.3)][i]
		l.light_energy = 3.0
		l.omni_range = 7.0
		l.shadow_enabled = false
		add_child(l)
		_lights.append(l)


func _build_confetti() -> void:
	var p := CPUParticles3D.new()
	p.amount = 90
	p.lifetime = 2.2
	p.position.y = 5.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(4, 0.2, 4)
	p.direction = Vector3.DOWN
	p.spread = 25.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.5
	p.gravity = Vector3(0, -2.5, 0)
	p.angular_velocity_min = -360
	p.angular_velocity_max = 360
	var qm := QuadMesh.new()
	qm.size = Vector2(0.09, 0.05)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	qm.material = mat
	p.mesh = qm
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.35, 0.7))
	g.add_point(0.33, Color(0.35, 0.95, 0.9))
	g.add_point(0.66, Color(1, 0.88, 0.3))
	g.set_color(g.get_point_count() - 1, Color(0.6, 0.45, 1.0))
	p.color_initial_ramp = g
	add_child(p)


func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	for i in _lights.size():
		var a := _t * 2.2 + i * TAU / 3.0
		(_lights[i] as OmniLight3D).position = Vector3(cos(a) * 3.0, 2.2 + sin(_t * 3.0 + i) * 0.5, sin(a) * 3.0)
	if is_instance_valid(player):
		player.cam_yaw += 0.75 * delta
		player.cam_pitch = lerpf(player.cam_pitch, -0.22, 1.0 - exp(-3.0 * delta))
	if _pulse_i < PULSES.size() and _t >= PULSES[_pulse_i]:
		_pulse_i += 1
		_pulse()
	if _t >= DURATION:
		stop()


func _pulse() -> void:
	# волна
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.92
	tor.outer_radius = 1.0
	ring.mesh = tor
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = [Color(1, 0.4, 0.75, 0.9), Color(0.4, 1, 0.9, 0.9), Color(1, 0.9, 0.35, 0.9)][_pulse_i % 3]
	ring.material_override = rm
	ring.position.y = 0.6
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var tw := ring.create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector3(RADIUS, 6.0, RADIUS), 0.55).from(Vector3(1, 6, 1))
	tw.tween_property(rm, "albedo_color:a", 0.0, 0.55)
	tw.chain().tween_callback(ring.queue_free)
	# урон: 5% от максимального HP каждого врага в радиусе
	for e in _targets:
		if not is_instance_valid(e):
			continue
		if e.has_method("take_percent"):
			e.take_percent(PER_PULSE)
		elif e.has_method("take_hit"):
			e.take_hit(Vector3.ZERO, 1)


func stop() -> void:
	if _done:
		return
	_done = true
	if is_instance_valid(player) and player.model and player.model.has_method("release"):
		player.model.release()
	finished.emit()
	var tw := create_tween().set_parallel()
	if _music and _music.stream:
		tw.tween_property(_music, "volume_db", -40.0, 0.8)
	tw.tween_method(func(v: float) -> void: _floor_mat.set_shader_parameter("fade", v), 1.0, 0.0, 0.8)
	for l in _lights:
		tw.tween_property(l, "light_energy", 0.0, 0.8)
	tw.chain().tween_callback(queue_free)
