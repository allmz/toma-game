extends Area3D
## Оружие на земле. Подбирается при касании.

const Util = preload("res://scripts/core/util.gd")

var weapon := "stick"
var title := "Палка"
var _t := 0.0
var _vis: Node3D


func _ready() -> void:
	monitoring = true
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.0
	cs.shape = sh
	add_child(cs)
	_vis = Node3D.new()
	add_child(_vis)
	var stick := Util.cylinder(0.06, 1.2, Color(0.5, 0.32, 0.15))
	stick.rotation_degrees = Vector3(0, 0, 70)
	_vis.add_child(stick)
	var glow := Util.sphere(0.5, Color(1, 1, 0.6))
	var gm := Util.glow_mat(Color(1, 0.95, 0.5), 0.6)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color.a = 0.25
	glow.mesh.material = gm
	_vis.add_child(glow)
	add_child(Util.label3d(title, Vector3(0, 1.3, 0), 48))
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	_vis.rotation.y += delta * 1.5
	_vis.position.y = sin(_t * 2.0) * 0.15


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("set_weapon"):
		body.set_weapon(weapon)
		body.message.emit("Тома подобрала: %s! Урон и дальность удара выше" % title)
		queue_free()
