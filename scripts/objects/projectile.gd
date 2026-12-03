extends Area3D
## Летящий снаряд (подушка, тапок, шот). Летит по параболе, бьёт Тому при касании.

var velocity := Vector3.ZERO
var fall_gravity := 12.0
var damage := 10.0
var lifetime := 4.0
var spin := Vector3(6, 4, 0)
var mesh: Node3D          # визуал задаёт тот, кто стреляет


func _ready() -> void:
	monitoring = true
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.45
	cs.shape = sh
	add_child(cs)
	if mesh:
		add_child(mesh)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	velocity.y -= fall_gravity * delta
	global_position += velocity * delta
	if mesh:
		mesh.rotation += spin * delta
	lifetime -= delta
	if lifetime <= 0.0 or global_position.y < -5.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		if body.get("invulnerable"):
			body.take_damage(damage, velocity)    # перекат: снаряд пролетает насквозь (+идеальный уворот)
			return
		body.take_damage(damage, velocity)
		queue_free()
	elif body is StaticBody3D and lifetime < 3.7:
		queue_free()


## Скорость, чтобы попасть из from в to за время t по параболе.
static func aim(from: Vector3, to: Vector3, t: float, g: float) -> Vector3:
	var d := to - from
	return Vector3(d.x / t, d.y / t + 0.5 * g * t, d.z / t)
