extends Area3D
## Невидимая зона: вызывает callback, когда Тома входит. once = только один раз.

var size := Vector3(2, 2, 2)
var once := true
var callback: Callable
var _fired := false


func _ready() -> void:
	monitoring = true
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	add_child(cs)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if once and _fired:
		return
	_fired = true
	if callback.is_valid():
		callback.call(body)
