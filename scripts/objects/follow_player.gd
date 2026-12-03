extends Node3D
## Узел держится рядом с игроком (облако пуха, эффекты вокруг Томы). Сами частицы живут в мире.

var _player: Node3D


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	global_position = _player.global_position + Vector3(0, 1.5, 0)
