extends Panel

# Все окна планирования собираются из общих элементов и работают на паузе.
# Здесь нет мутаций модели. Каждая команда передаётся в main.gd.
signal command(action: String)

const Game = preload("res://sim/game.gd")
const Layout = preload("res://sim/layout.gd")
const Evidence = preload("res://data/evidence.gd")
const Studies = preload("res://sim/studies.gd")
const People = preload("res://sim/people.gd")
const IDS := ["necromancer", "cult", "predator", "plague", "swarm", "witch"]
const TEXT := Color("fff3d4")
const DIM := Color("b0c9c4")
const LIGHT := Color("f5cd7a")
const GREEN := Color("b1e698")
const RED := Color("ff947a")
const BLUE := Color("89d7dd")
const SURFACE := Color("172f39")
const EDGE := Color("3c5658")
const INSET := Color("0d1d25")
const SOFT := Color("224243")

var g: Game
var rate := 1
var part := 0.0
var page := 0
var index := 0


func reset() -> void:
	page = 0
	index = 0


func choose(parts: PackedStringArray) -> void:
	if parts[1] == "page":
		page = int(parts[2])
	else:
		index = int(parts[2])


func refresh(model: Game, speed: int, fraction: float) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	g = model
	rate = speed
	part = fraction
	contents()


func contents() -> void:
	pass


func seconds(ticks: int) -> int:
	return maxi(0, ceili((ticks - part) * g.rules.tick_seconds / rate))


func _put(node: Control, x: int, y: int, w: int, h: int) -> void:
	add_child(node)
	node.position = Vector2(x, y)
	node.size = Vector2(w, h)


func box(x: int, y: int, w: int, h: int, color := SURFACE) -> void:
	var shape := ColorRect.new()
	shape.color = color
	shape.mouse_filter = MOUSE_FILTER_IGNORE
	_put(shape, x, y, w, h)


func heading(title: String, hint: String, shortcut := "") -> void:
	caption(30, 13, 577, 49, title, 34, LIGHT, 0, true)
	caption(32, 63, 1070, 27, hint, 16, DIM)
	if shortcut != "":
		caption(815, 23, 211, 31, shortcut, 15, DIM, 2)
	btn(1048, 23, 122, 40, "Закрыть", "cancel", false, false, "Esc или правая кнопка мыши")
	box(30, 98, 1140, 1, EDGE)


func caption(x: int, y: int, w: int, h: int, value: String, pt := 17, color := TEXT, align := 0, display := false, wrap := false) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = true
	label.mouse_filter = MOUSE_FILTER_IGNORE
	if display:
		label.theme_type_variation = &"DisplayLabel"
	label.add_theme_font_size_override("font_size", pt)
	label.add_theme_color_override("font_color", color)
	_put(label, x, y, w, h)
	return label


func body(x: int, y: int, w: int, h: int, value: String, color := TEXT, pt := 17) -> Label:
	var label := caption(x, y, w, h, value, pt, color, 0, false, true)
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return label


func btn(x: int, y: int, w: int, h: int, value: String, id: String, accent := false, disabled := false, tip := "", pt := 17) -> Button:
	var button := Button.new()
	button.name = id.replace(":", "_")
	button.text = value
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_ARROW if disabled else CURSOR_POINTING_HAND
	button.disabled = disabled
	button.tooltip_text = tip
	button.set_meta("action", id)
	button.add_theme_font_size_override("font_size", pt)
	if accent and not disabled:
		button.theme_type_variation = &"ActionButton"
	if disabled:
		var flat := StyleBoxFlat.new()
		flat.bg_color = INSET
		flat.border_color = EDGE
		flat.set_border_width_all(1)
		button.add_theme_stylebox_override("disabled", flat)
		button.add_theme_color_override("font_disabled_color", Color("8ba3a2"))
	button.pressed.connect(command.emit.bind(id))
	_put(button, x, y, w, h)
	return button


func card(x: int, y: int, w: int, h: int, id: String, active := false, tip := "") -> Button:
	var button := btn(x, y, w, h, "", id, false, false, tip)
	if active:
		button.toggle_mode = true
		button.set_pressed_no_signal(true)
		box(x, y+1, 4, h-2, LIGHT)
	return button


func picture(x: int, y: int, w: int, h: int, asset: String) -> void:
	var item := TextureRect.new()
	item.texture = load("res://art/%s.png" % asset)
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.texture_filter = TEXTURE_FILTER_NEAREST
	item.mouse_filter = MOUSE_FILTER_IGNORE
	_put(item, x, y, w, h)


func price(x: int, y: int, wood: int, food: int) -> void:
	picture(x, y, 22, 22, "icons/wood")
	caption(x+25, y, 38, 22, str(wood), 16, TEXT if g.wood >= wood else RED)
	picture(x+67, y, 22, 22, "icons/food")
	caption(x+93, y, 36, 22, str(food), 16, TEXT if g.food >= food else RED)


func pager(x: int, y: int, w: int, per_page: int, count: int) -> void:
	var pages := maxi(1, ceili(float(count) / per_page))
	page = clampi(page, 0, pages - 1)
	if pages < 2:
		return
	btn(x, y, 69, 34, "Назад", "pick:page:%d" % (page - 1), false, page <= 0, "", 15)
	caption(x+71, y, w-142, 34, "%d / %d" % [page+1, pages], 16, DIM, 1)
	btn(x+w-70, y, 70, 34, "Далее", "pick:page:%d" % (page+1), false, page+1 >= pages, "", 15)


func gauge(x: int, y: int, w: int, factor: float, color := GREEN) -> void:
	box(x, y, w, 5, INSET)
	box(x, y, floori(w * clampf(factor, 0, 1)), 5, color)


func building_post(kind: String) -> String:
	var spec: Resource = g.rules.buildings[kind]
	if spec.role.is_empty():
		return "Без работников"
	return "%s   •   постов %d" % [spec.profession, spec.slots]


func describe_study() -> String:
	if g.studies.eta:
		var title: String = "Экспертиза" if g.studies.job == "analysis" else Studies.TECH[g.studies.topic][0]
		return "%s   •   ещё %d с" % [title, seconds(g.studies.eta)]
	if not g.slots("library"):
		return "Нужна библиотека"
	if not g.on_duty("scholar"):
		return "Назначьте учёного"
	return "Учёный свободен"
