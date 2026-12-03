extends Node
## Ветер: покачивает деревья, кусты и бельё. Один узел на уровень, без физики — только повороты.

var _items: Array = []   # [node, base_rot, amp_rad, speed, phase]
var _t := 0.0


func add(node: Node3D, amp_deg: float, speed: float) -> void:
	var p := node.global_position if node.is_inside_tree() else node.position
	_items.append([node, node.rotation, deg_to_rad(amp_deg), speed, p.x * 0.21 + p.z * 0.17])


func _process(delta: float) -> void:
	_t += delta
	# порывы: ветер то сильнее, то слабее
	var gust := 0.65 + 0.35 * sin(_t * 0.31) * sin(_t * 0.17 + 1.3)
	for it in _items:
		var n: Node3D = it[0]
		if not is_instance_valid(n):
			continue
		var ph: float = it[4]
		var s: float = it[3]
		var amp: float = it[2] * gust
		var base: Vector3 = it[1]
		n.rotation = base + Vector3(sin(_t * 1.3 * s + ph) * amp, 0, cos(_t * 1.05 * s + ph * 1.3) * amp * 0.7)
