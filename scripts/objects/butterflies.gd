extends Node3D
## Бабочки: порхают над клумбами по петляющим траекториям. Вся группа — один MultiMesh (крылья).

var count := 4
var radius := 5.0

const COLORS := [Color(1.0, 0.85, 0.2), Color(1, 1, 1), Color(1.0, 0.55, 0.2), Color(0.45, 0.7, 1.0), Color(1.0, 0.55, 0.8)]
var _flies: Array = []   # {seed, speed, pos}
var _t := 0.0
var _mm: MultiMesh
static var _wing_mesh: QuadMesh


func _ready() -> void:
	if _wing_mesh == null:
		_wing_mesh = QuadMesh.new()
		_wing_mesh.size = Vector2(0.11, 0.11)
		_wing_mesh.center_offset = Vector3(0.055, 0, 0)    # шарнир — у левого края
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/textures/life/butterfly_wing.png")
		m.vertex_color_use_as_albedo = true                 # цвет экземпляра красит крыло
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.7
		_wing_mesh.material = m
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = _wing_mesh
	_mm.instance_count = count * 2
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 40.0
	mi.extra_cull_margin = radius + 2.0
	add_child(mi)
	for i in count:
		var c: Color = COLORS[randi() % COLORS.size()]
		_mm.set_instance_color(i * 2, c)
		_mm.set_instance_color(i * 2 + 1, c)
		_flies.append({"seed": randf() * 100.0, "speed": randf_range(0.5, 0.9), "pos": Vector3.ZERO})


func _process(delta: float) -> void:
	_t += delta
	for i in _flies.size():
		var f: Dictionary = _flies[i]
		var tt: float = _t * f.speed + f.seed
		var p := Vector3(sin(tt * 0.7) * radius * 0.8 + sin(tt * 1.9) * 0.6,
				0.6 + 0.5 * sin(tt * 1.3) + 0.25 * sin(tt * 4.1),
				cos(tt * 0.53) * radius * 0.8 + cos(tt * 2.3) * 0.5)
		var v: Vector3 = p - f.pos
		f.pos = p
		var yaw := atan2(v.x, v.z) if v.length() > 0.0001 else 0.0
		var body := Transform3D(Basis(Vector3.UP, yaw), p)
		var flap := 0.25 + sin(_t * 24.0 + f.seed) * 0.95
		for side in 2:
			var s := -1.0 if side == 0 else 1.0
			# крыло лежит в плоскости XZ (поворот на -90° по X), машет вокруг оси тела (Z)
			var wb := Basis(Vector3.BACK, flap * s) * Basis.from_scale(Vector3(s, 1, 1)) * Basis(Vector3.RIGHT, -PI / 2.0)
			_mm.set_instance_transform(i * 2 + side, body * Transform3D(wb, Vector3.ZERO))
