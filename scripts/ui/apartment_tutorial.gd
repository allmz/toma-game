extends PanelContainer
## Подсказки появляются рядом с действием, которому они учат.

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const STEPS := {
	"leave": ["Доехать до рехаба", "Успей до 06:00. Найди ключи и выйди из квартиры.\n\nWASD / левый стик — идти. Мышь / правый стик — осмотреться."],
	"keys": ["Достань ключи", "Ключи лежат высоко на полке в зале. Space / A — прыжок. Нажми ещё раз в воздухе, чтобы допрыгнуть."],
	"fight": ["Расчисти проход", "Здесь тараканы не кусаются. Попробуй удар мечом — ЛКМ / F или X на геймпаде. Три удара подряд образуют комбо."],
	"recover": ["Собирай Bueno", "Одна конфета восстанавливает 6 HP. Когда Тома ранена, нажми E / Y, чтобы потратить одну. Ищи ключи на полке в зале."],
	"bed": ["Как победить Кровать", "Уклоняйся от прыжков и бей, когда Кровать устанет. При полном кольце портрета Q / LB превращает Тому в гнома и лечит её. Удары заряжают кольцо быстрее."],
	"out": ["Путь свободен", "Выйди из квартиры и спустись по лестнице во двор. Подбирай Bueno по дороге, пригодятся в следующей драке."],
}

var _title: Label
var _body: Label
var _step := "leave"
var _expanded := false


func _ready() -> void:
	position = Vector2(24, 198)
	custom_minimum_size.x = 355
	size.x = 355
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UIStyle.box(Color(0.07, 0.05, 0.12, 0.90), 16, UIStyle.TIFFANY.darkened(.42), 2, 4)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	add_theme_stylebox_override("panel", style)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 8)
	add_child(content)
	_title = UIStyle.label("", 19, UIStyle.TIFFANY, 800, "Rubik")
	_body = UIStyle.label("", 17, UIStyle.CREAM, 500, "Rubik")
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_title)
	content.add_child(_body)
	content.add_child(UIStyle.label("H / → на крестовине  ·  все приёмы", 12, Color(0.8, 0.8, 0.87), 550, "Rubik"))
	show_step(_step)


func show_step(step: String) -> void:
	_step = step
	if _expanded:
		return
	_title.text = STEPS[step][0]
	_body.text = STEPS[step][1]
	size.y = 0


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("tutorial") or get_tree().paused:
		return
	_expanded = not _expanded
	if _expanded:
		_title.text = "Управление"
		_body.text = (
			"WASD / стик — идти, Shift / LS — спринт.\n" +
			"Space / A — прыгнуть. Нажми ещё раз в воздухе для двойного прыжка.\n\n" +
			"ЛКМ, F / X — удар мечом, Ctrl / B — перекат.\n" +
			"E / Y — съесть Bueno и вернуть 6 HP.\n\n" +
			"Q / LB — гном при полном кольце. Гном лечится и не получает урон.\n" +
			"X / RB — начать или остановить танец.\nГном доступен с самого начала.")
		size.y = 0
	else:
		show_step(_step)
	get_viewport().set_input_as_handled()
