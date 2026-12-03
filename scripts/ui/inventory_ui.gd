extends CanvasLayer
## Инвентарь (Tab / I / тачпад). Игра на паузе. Слева — сетка предметов, справа — описание
## и действие (взять оружие, съесть). Вкладка «Крафт» — собрать оружие из материалов.

const UIStyle = preload("res://scripts/ui/ui_style.gd")

var _root: Control
var _grid: GridContainer
var _info_title: Label
var _info_desc: Label
var _info_icon: TextureRect
var _action_btn: Button
var _craft_box: VBoxContainer
var _tab := "items"
var _selected := ""
var _tabs_btns := {}
var _stats: Label


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.14, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var title := UIStyle.label("ИНВЕНТАРЬ", 56, UIStyle.CREAM, 900)
	title.position = Vector2(90, 46)
	_root.add_child(title)
	_stats = UIStyle.label("", 20, UIStyle.TIFFANY, 600, "Rubik")
	_stats.position = Vector2(96, 128)
	_root.add_child(_stats)

	var tabs := HBoxContainer.new()
	tabs.position = Vector2(90, 172)
	tabs.add_theme_constant_override("separation", 14)
	_root.add_child(tabs)
	for t in [["items", "Вещи"], ["craft", "Крафт"]]:
		var b := UIStyle.button(t[1], UIStyle.PURPLE, 22, 180)
		b.pressed.connect(_set_tab.bind(t[0]))
		tabs.add_child(b)
		_tabs_btns[t[0]] = b

	var left := UIStyle.panel()
	left.position = Vector2(90, 250)
	left.custom_minimum_size = Vector2(800, 560)
	_root.add_child(left)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(760, 520)
	left.add_child(scroll)
	var holder := VBoxContainer.new()
	scroll.add_child(holder)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	holder.add_child(_grid)
	_craft_box = VBoxContainer.new()
	_craft_box.add_theme_constant_override("separation", 14)
	holder.add_child(_craft_box)

	var right := UIStyle.panel(Color(0.2, 0.13, 0.36, 0.95))
	right.position = Vector2(930, 250)
	right.custom_minimum_size = Vector2(580, 560)
	_root.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 14)
	right.add_child(rv)
	_info_icon = TextureRect.new()
	_info_icon.custom_minimum_size = Vector2(220, 220)
	_info_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_info_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rv.add_child(_info_icon)
	_info_title = UIStyle.label("", 32, UIStyle.YELLOW, 900)
	_info_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_title.custom_minimum_size.x = 530
	rv.add_child(_info_title)
	_info_desc = UIStyle.label("", 21, UIStyle.CREAM, 500, "Rubik")
	_info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_desc.custom_minimum_size.x = 530
	rv.add_child(_info_desc)
	_action_btn = UIStyle.button("", UIStyle.PINK, 24, 300)
	_action_btn.pressed.connect(_do_action)
	rv.add_child(_action_btn)

	var close := UIStyle.label("Tab / ◯ — закрыть", 18, Color(1, 1, 1, 0.7), 600)
	close.position = Vector2(1290, 840)
	_root.add_child(close)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		_toggle()
		get_viewport().set_input_as_handled()
	elif _root.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("dodge") or event.is_action_pressed("pause")):
		_toggle()
		get_viewport().set_input_as_handled()


func _toggle() -> void:
	var open := not _root.visible
	if open and get_tree().paused:
		return      # поверх меню паузы не открываем
	_root.visible = open
	get_tree().paused = open
	var hud = get_tree().current_scene.get("hud") if get_tree().current_scene else null
	if hud:
		hud.visible = not open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		_set_tab(_tab)


func _set_tab(t: String) -> void:
	_tab = t
	for k in _tabs_btns:
		(_tabs_btns[k] as Button).modulate = Color.WHITE if k == t else Color(1, 1, 1, 0.55)
	_refresh()


func _refresh() -> void:
	_stats.text = "Bueno: %d    Золотые Bueno: %d    В руках: %s" % [
		Game.bueno, Game.golden.size(), Game.ITEMS[Game.weapon].name if Game.ITEMS.has(Game.weapon) else "кулаки"]
	for c in _grid.get_children():
		c.queue_free()
	for c in _craft_box.get_children():
		c.queue_free()
	_grid.visible = _tab == "items"
	_craft_box.visible = _tab == "craft"
	if _tab == "items":
		var first := ""
		for id in Game.items:
			if Game.item_count(id) <= 0 or not Game.ITEMS.has(id):
				continue
			if first == "":
				first = id
			_grid.add_child(_slot(id))
		if _grid.get_child_count() > 0:
			(_grid.get_child(0) as Button).grab_focus()
		_select(_selected if Game.item_count(_selected) > 0 else first)
	else:
		for rid in Game.RECIPES:
			_craft_box.add_child(_recipe_row(rid))
		_select(Game.RECIPES.keys()[0])


func _slot(id: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(136, 136)
	var equipped := id == Game.weapon
	var st := UIStyle.box(Color(0.28, 0.2, 0.45) if not equipped else Color(0.3, 0.55, 0.55), 20, UIStyle.INK, 4, 5)
	var hv := UIStyle.box(Color(0.38, 0.28, 0.6), 20, UIStyle.YELLOW, 5, 5)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("focus", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.icon = UIStyle.icon(id)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", 104)
	var n := Game.item_count(id)
	if n > 1:
		var l := UIStyle.label("×%d" % n, 20, UIStyle.CREAM)
		l.position = Vector2(80, 100)
		b.add_child(l)
	b.pressed.connect(_select.bind(id))
	b.focus_entered.connect(_select.bind(id))
	b.mouse_entered.connect(_select.bind(id))
	return b


func _recipe_row(rid: String) -> Control:
	var p := PanelContainer.new()
	var ok := Game.can_craft(rid)
	p.add_theme_stylebox_override("panel", UIStyle.box(Color(0.25, 0.18, 0.42) if ok else Color(0.2, 0.15, 0.3), 18, UIStyle.INK, 4, 4))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	for k in Game.RECIPES[rid]:
		var need: int = Game.RECIPES[rid][k]
		var have := Game.item_count(k)
		var ic := TextureRect.new()
		ic.texture = UIStyle.icon(k)
		ic.custom_minimum_size = Vector2(64, 64)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.modulate = Color.WHITE if have >= need else Color(1, 1, 1, 0.35)
		h.add_child(ic)
		h.add_child(UIStyle.label("%d/%d" % [have, need], 18, UIStyle.GREEN if have >= need else UIStyle.RED, 700))
	h.add_child(UIStyle.label("  →  ", 26, UIStyle.CREAM))
	var res := TextureRect.new()
	res.texture = UIStyle.icon(rid)
	res.custom_minimum_size = Vector2(76, 76)
	res.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	res.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(res)
	var b := UIStyle.button("Собрать" if ok else "Мало", UIStyle.GREEN.darkened(0.2) if ok else Color(0.4, 0.35, 0.5), 18, 140)
	b.disabled = not ok
	b.pressed.connect(func() -> void:
		if Game.craft(rid):
			_selected = rid
			_tab = "items"
			_set_tab("items"))
	b.focus_entered.connect(_select.bind(rid))
	b.mouse_entered.connect(_select.bind(rid))
	h.add_child(b)
	return p


func _select(id: String) -> void:
	_selected = id
	if id == "" or not Game.ITEMS.has(id):
		_info_title.text = "Пусто"
		_info_desc.text = "Собирай материалы на уровнях — из них можно сделать оружие."
		_info_icon.texture = null
		_action_btn.visible = false
		return
	var it: Dictionary = Game.ITEMS[id]
	_info_icon.texture = UIStyle.icon(id)
	_info_title.text = it.name
	var desc: String = it.desc
	if _tab == "craft":
		var parts := []
		for k in Game.RECIPES.get(id, {}):
			parts.append("%s ×%d" % [Game.ITEMS[k].name, Game.RECIPES[id][k]])
		desc += "\n\nНужно: " + ", ".join(parts)
	_info_desc.text = desc
	_action_btn.visible = _tab == "items" and it.type in ["weapon", "food"]
	if it.type == "weapon":
		_action_btn.text = "В руках" if Game.weapon == id else "Взять в руки"
		_action_btn.disabled = Game.weapon == id
	elif it.type == "food":
		_action_btn.text = "Съесть"
		_action_btn.disabled = false


func _do_action() -> void:
	var id := _selected
	if not Game.ITEMS.has(id):
		return
	var p := get_tree().get_first_node_in_group("player")
	match Game.ITEMS[id].type:
		"weapon":
			if p and p.has_method("set_weapon"):
				p.set_weapon(id)
			else:
				Game.set_weapon(id)
		"food":
			if p:
				p.heal(25.0)
			Game.add_item(id, -1)
	_refresh()
