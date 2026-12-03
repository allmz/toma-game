extends Control
## Скошенная «мультяшная» полоска: толстая обводка, градиент, след урона (белая полоса),
## деления и блик. Используется для HP, танца и босса.

const UIStyle = preload("res://scripts/ui/ui_style.gd")

var max_value := 100.0
var value := 100.0
var color_a := UIStyle.PINK
var color_b := Color(1.0, 0.55, 0.75)
var segments := 10
var skew := 14.0
var pulse := false          # мигает (готово!)
var _ghost := 1.0
var _shown := 1.0
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	var target := clampf(value / maxf(max_value, 0.001), 0.0, 1.0)
	_shown = move_toward(_shown, target, delta * 2.5) if absf(_shown - target) < 0.002 else lerpf(_shown, target, 1.0 - exp(-14.0 * delta))
	if _ghost < _shown:
		_ghost = _shown
	else:
		_ghost = move_toward(_ghost, _shown, delta * 0.45)
	queue_redraw()


func _quad(x0: float, x1: float, y0: float, y1: float) -> PackedVector2Array:
	var k := skew / maxf(size.y, 1.0)
	return PackedVector2Array([
		Vector2(x0 + (size.y - y0) * k, y0), Vector2(x1 + (size.y - y0) * k, y0),
		Vector2(x1 + (size.y - y1) * k, y1), Vector2(x0 + (size.y - y1) * k, y1)])


func _draw() -> void:
	var w := size.x - skew
	var h := size.y
	var ink := UIStyle.INK
	# тень + обводка
	draw_colored_polygon(_shift(_quad(-5, w + 5, -5, h + 5), Vector2(0, 5)), Color(ink, 0.55))
	draw_colored_polygon(_quad(-5, w + 5, -5, h + 5), ink)
	draw_colored_polygon(_quad(0, w, 0, h), Color(0.22, 0.17, 0.33))
	# след урона
	if _ghost > _shown + 0.002:
		draw_colored_polygon(_quad(w * _shown, w * _ghost, 0, h), Color(1, 0.97, 0.85))
	# заливка-градиент
	if _shown > 0.001:
		var q := _quad(0, w * _shown, 0, h)
		var ca := color_a
		var cb := color_b
		if pulse:
			var p := 0.5 + 0.5 * sin(_t * 7.0)
			ca = ca.lerp(Color.WHITE, p * 0.35)
			cb = cb.lerp(Color.WHITE, p * 0.35)
		draw_polygon(q, PackedColorArray([cb, cb, ca, ca]))
		# блик
		draw_colored_polygon(_quad(2, maxf(w * _shown - 2, 2), 3, h * 0.38), Color(1, 1, 1, 0.28))
	# деления
	if segments > 1:
		for i in range(1, segments):
			var x := w * float(i) / segments
			var a := _quad(x - 1.5, x + 1.5, h * 0.55, h)
			draw_colored_polygon(a, Color(ink, 0.35))


func _shift(p: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in p:
		out.append(v + d)
	return out
