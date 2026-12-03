extends RefCounted
## Общий стиль интерфейса: шрифты, палитра, плашки и кнопки (сочный мультяшный стиль,
## толстые тёмные обводки, скруглённые формы).

const INK := Color(0.10, 0.07, 0.20)          # обводки и тени
const CREAM := Color(1.0, 0.97, 0.92)
const PINK := Color(1.0, 0.36, 0.63)
const TIFFANY := Color(0.37, 0.85, 0.81)
const YELLOW := Color(1.0, 0.82, 0.25)
const PURPLE := Color(0.48, 0.30, 1.0)
const GREEN := Color(0.45, 0.92, 0.45)
const RED := Color(1.0, 0.27, 0.27)
const ORANGE := Color(1.0, 0.55, 0.15)

const TIER_COLORS := {
	"ИЗИ": Color(0.45, 0.92, 0.45),
	"НОРМ": Color(1.0, 0.82, 0.25),
	"ОПАСНЫЙ": Color(1.0, 0.55, 0.15),
	"СМЕРТЕЛЬНЫЙ": Color(1.0, 0.22, 0.25),
}

static var _fonts := {}


## Шрифт: "Unbounded" — заголовки и цифры, "Rubik" — обычный текст.
static func font(weight := 800, family := "Unbounded") -> Font:
	var key := "%s:%d" % [family, weight]
	if _fonts.has(key):
		return _fonts[key]
	var path := "res://assets/fonts/%s.ttf" % family
	if not ResourceLoader.exists(path):
		return ThemeDB.fallback_font
	var fv := FontVariation.new()
	fv.base_font = load(path)
	fv.variation_opentype = {"wght": weight}
	_fonts[key] = fv
	return fv


static func ls(size: int, color := CREAM, weight := 800, family := "Unbounded", outline := -1) -> LabelSettings:
	var l := LabelSettings.new()
	l.font = font(weight, family)
	l.font_size = size
	l.font_color = color
	l.outline_size = outline if outline >= 0 else maxi(6, size / 4)
	l.outline_color = INK
	l.shadow_size = 0
	l.shadow_color = Color(INK, 0.6)
	l.shadow_offset = Vector2(0, maxf(2.0, size / 14.0))
	return l


static func label(text: String, size: int, color := CREAM, weight := 800, family := "Unbounded") -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = ls(size, color, weight, family)
	return l


static func box(bg: Color, radius := 18, border := INK, bw := 4, shadow := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(bw)
	s.shadow_color = Color(INK, 0.55)
	s.shadow_size = 0
	s.shadow_offset = Vector2(0, shadow)
	if shadow > 0:
		s.shadow_size = 1
	s.anti_aliasing = true
	return s


static func panel(bg := Color(0.16, 0.11, 0.30, 0.92), radius := 26) -> PanelContainer:
	var p := PanelContainer.new()
	var st := box(bg, radius, INK, 5, 8)
	st.content_margin_left = 22
	st.content_margin_right = 22
	st.content_margin_top = 18
	st.content_margin_bottom = 18
	p.add_theme_stylebox_override("panel", st)
	return p


## Толстая «конфетная» кнопка: подпрыгивает при наведении.
static func button(text: String, color := PINK, size := 30, min_w := 420.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, size * 2.1)
	b.add_theme_font_override("font", font(800))
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", CREAM)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", CREAM)
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 10)
	var n := box(color.darkened(0.08), 22, INK, 5, 7)
	var h := box(color.lightened(0.15), 22, INK, 5, 9)
	var p := box(color.darkened(0.25), 22, INK, 5, 2)
	var f := box(color.lightened(0.15), 22, CREAM, 5, 9)
	for s in [n, h, p, f]:
		s.content_margin_left = 28
		s.content_margin_right = 28
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", f)
	b.pivot_offset = b.custom_minimum_size / 2.0
	b.mouse_entered.connect(func() -> void: _pop(b, 1.05))
	b.mouse_exited.connect(func() -> void: _pop(b, 1.0))
	b.focus_entered.connect(func() -> void: _pop(b, 1.05))
	b.focus_exited.connect(func() -> void: _pop(b, 1.0))
	b.resized.connect(func() -> void: b.pivot_offset = b.size / 2.0)
	return b


static func _pop(c: Control, s: float) -> void:
	if not c.is_inside_tree():
		return
	var tw := c.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE * s, 0.16)


static func icon(id: String) -> Texture2D:
	var p := "res://assets/ui/icons/%s.png" % id
	if ResourceLoader.exists(p):
		return load(p)
	return null
