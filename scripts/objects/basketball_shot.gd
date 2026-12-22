extends Node3D

const Util = preload("res://scripts/core/util.gd")

var shooter: CharacterBody3D
var direction := Vector3.FORWARD
var _remaining := 0.75


func _ready() -> void:
	add_child(Util.sphere(0.21, Color(0.91, 0.38, 0.11)))
	add_child(Util.cylinder(0.214, 0.018, Color(0.24, 0.10, 0.06)))


func _physics_process(delta: float) -> void:
	if not is_instance_valid(shooter):
		queue_free()
		return
	var destination := global_position + direction * 17.0 * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, destination, 1 | 2, [shooter.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var target := hit.collider as Node
		if target and target.has_method("take_hit"):
			target.take_hit(direction * 0.45, 3.0)
			shooter.add_ult(12.0)
		queue_free()
		return
	global_position = destination
	rotation.x += 12.0 * delta
	_remaining -= delta
	if _remaining <= 0.0:
		queue_free()
