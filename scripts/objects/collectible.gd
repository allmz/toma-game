extends Area3D
## Kinder Bueno (обычный или золотой). Крутится, подпрыгивает, собирается при касании.

const Util = preload("res://scripts/core/util.gd")

var golden := false
var value := 1
var key := ""        # для золотых: уникальный ключ "уровень:номер"

const MODEL := "res://assets/models/items/bueno.glb"
static var _gold_mat: StandardMaterial3D

var _base_y := 0.0
var _t := 0.0


func _ready() -> void:
	add_to_group("collectibles")
	_base_y = position.y
	_t = randf() * TAU
	monitoring = true

	var s := 0.8 if golden else 0.45
	if ResourceLoader.exists(MODEL):
		_build_model(s)
	else:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.9, 0.18, 0.35) * s
		bm.material = Util.make_mat(Color(1.0, 0.8, 0.15) if golden else Color(0.55, 0.3, 0.12))
		mi.mesh = bm
		add_child(mi)

	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.75 if golden else 0.55
	cs.shape = sphere
	add_child(cs)

	body_entered.connect(_on_body_entered)


func _build_model(s: float) -> void:
	var inst: Node3D = load(MODEL).instantiate()
	inst.scale = Vector3.ONE * s * 1.6
	inst.rotation_degrees = Vector3(0, 0, 18)    # чуть наклонён — красивее крутится
	add_child(inst)
	if golden:
		if _gold_mat == null:
			_gold_mat = StandardMaterial3D.new()
			_gold_mat.albedo_color = Color(1.0, 0.78, 0.25)
			_gold_mat.metallic = 1.0
			_gold_mat.roughness = 0.22
			_gold_mat.emission_enabled = true
			_gold_mat.emission = Color(1.0, 0.65, 0.12)
			_gold_mat.emission_energy_multiplier = 0.9
			_gold_mat.rim_enabled = true
			_gold_mat.rim = 0.6
		for n in inst.find_children("*", "MeshInstance3D", true, false):
			(n as MeshInstance3D).material_override = _gold_mat
		var glow := OmniLight3D.new()
		glow.light_color = Color(1, 0.8, 0.35)
		glow.light_energy = 0.9
		glow.omni_range = 2.2
		glow.shadow_enabled = false
		add_child(glow)
		var sparks := CPUParticles3D.new()
		sparks.amount = 10
		sparks.lifetime = 1.2
		sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		sparks.emission_sphere_radius = 0.45
		sparks.direction = Vector3.UP
		sparks.spread = 30.0
		sparks.initial_velocity_min = 0.2
		sparks.initial_velocity_max = 0.6
		sparks.gravity = Vector3.ZERO
		sparks.scale_amount_min = 0.5
		sparks.scale_amount_max = 1.0
		var qm := QuadMesh.new()
		qm.size = Vector2(0.035, 0.035)
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pm.albedo_color = Color(1, 0.92, 0.5)
		pm.emission_enabled = true
		pm.emission = Color(1, 0.85, 0.3)
		pm.emission_energy_multiplier = 3.0
		qm.material = pm
		sparks.mesh = qm
		add_child(sparks)


func _process(delta: float) -> void:
	_t += delta
	rotation.y += delta * 2.0
	position.y = _base_y + sin(_t * 2.5) * 0.15


func _on_body_entered(body: Node) -> void:
	if body.has_method("collect"):
		body.collect(value, golden, key)
		queue_free()
