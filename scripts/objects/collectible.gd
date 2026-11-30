extends Area3D
## Kinder Bueno (обычный или золотой). Крутится, подпрыгивает, собирается при касании.

const Util = preload("res://scripts/core/util.gd")

var golden := false
var value := 1
var key := ""        # для золотых: уникальный ключ "уровень:номер"

var _base_y := 0.0
var _t := 0.0


func _ready() -> void:
	_base_y = position.y
	_t = randf() * TAU
	monitoring = true

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var s := 0.8 if golden else 0.45
	bm.size = Vector3(0.9, 0.18, 0.35) * s
	var m: StandardMaterial3D
	if golden:
		m = Util.make_mat(Color(1.0, 0.8, 0.15), false)
		m.metallic = 0.9
		m.roughness = 0.25
		m.emission_enabled = true
		m.emission = Color(1.0, 0.7, 0.1)
		m.emission_energy_multiplier = 0.6
	else:
		m = Util.make_mat(Color(0.55, 0.3, 0.12))
	bm.material = m
	mi.mesh = bm
	add_child(mi)

	# белая полоска сверху, чтобы было похоже на Bueno
	var stripe := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.92, 0.05, 0.12) * s
	sm.material = Util.make_mat(Color(1, 1, 1))
	stripe.mesh = sm
	stripe.position.y = 0.1 * s
	add_child(stripe)

	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.75 if golden else 0.55
	cs.shape = sphere
	add_child(cs)

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	rotation.y += delta * 2.0
	position.y = _base_y + sin(_t * 2.5) * 0.15


func _on_body_entered(body: Node) -> void:
	if body.has_method("collect"):
		body.collect(value, golden, key)
		queue_free()
