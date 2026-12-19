extends Control

signal action(id: String)

const Game = preload("res://sim/game.gd")
const DISPLAY = preload("res://art/fonts/Alegreya.ttf")
const INK := Color("10222b")
const BASE := Color("172e37")
const LIGHT := Color("23404a")
const EDGE := Color("52645c")
const GOLD := Color("f5cd7a")
const BRASS := Color("ab8550")
const TEXT := Color("fff3d4")
const DIM := Color("b4c8bd")
const MINT := Color("a5e29b")
const RED := Color("ff9978")
const ROLES := ["farmer", "lumberjack", "warrior"]

var game: Game
var paused := true
var speed := 1
var selected := ""
var overlay := ""
var inspected := Vector2i.ZERO
var notice := ""
var notice_bad := false
var notice_left := 0.0
var fraction := 0.0
var _hover := ""
var _actions := {}
var _panels: Array[Rect2] = []
var _images := {}
var _display := FontVariation.new()
var _body: Font


func _ready() -> void:
	_display.base_font = DISPLAY
	_display.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	_body = ThemeDB.fallback_font
	for key in ["food", "wood", "people", "castle", "crest", "sun", "book"] + ROLES:
		_images[key] = load("res://art/icons/%s.png" % key)
	for key in Game.KINDS + ["castle"]:
		_images["img_" + key] = load("res://art/buildings/%s.png" % key)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_exited.connect(func(): _hover = ""; queue_redraw())


func _has_point(point: Vector2) -> bool:
	if not overlay.is_empty():
		return true
	for area in _panels:
		if area.has_point(point):
			return true
	return false


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion or event is InputEventMouseButton):
		return
	var current := ""
	for id in _actions:
		if _actions[id].has_point(event.position):
			current = id
			break
	if _hover != current:
		_hover = current
		mouse_default_cursor_shape = CURSOR_ARROW if current == "" else CURSOR_POINTING_HAND
		queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and current != "":
			action.emit(current)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			action.emit("cancel")
		accept_event()


func message(value: String, bad := false) -> void:
	notice = value
	notice_bad = bad
	notice_left = 3.4
	queue_redraw()


func _process(delta: float) -> void:
	if notice_left > 0:
		notice_left -= delta
		if notice_left <= 0:
			notice = ""
			queue_redraw()


func _text(s: String, x: float, y: float, px := 17, color := TEXT, title := false, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font: Font = _display if title else _body
	draw_string(font, Vector2(x, y + font.get_ascent(px)).round(), s, align, width, px, color)


func _center(s: String, r: Rect2, px := 17, color := TEXT, title := false) -> void:
	var font: Font = _display if title else _body
	_text(s, r.position.x, r.get_center().y - font.get_height(px)/2, px, color, title, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _icon(key: String, x: float, y: float, side := 32.0) -> void:
	draw_texture_rect(_images[key], Rect2(x, y, side, side), false)


func _frame(r: Rect2, accent := false) -> void:
	_panels.append(r)
	draw_rect(Rect2(r.position + Vector2(-2, 1), r.size + Vector2(4, 4)), Color(0.02, 0.06, 0.08, 0.52))
	draw_rect(r, INK)
	draw_rect(r, BRASS if accent else EDGE, false, 2)
	draw_rect(r.grow(-5), Color("314348"), false)
	for c in [r.position, r.end, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y)]:
		var p: Vector2 = c + (r.get_center() - c).sign() * 5
		draw_colored_polygon(PackedVector2Array([p+Vector2.UP*4, p+Vector2.RIGHT*4, p+Vector2.DOWN*4, p+Vector2.LEFT*4]), GOLD if accent else BRASS)


func _button(id: String, r: Rect2, caption: String, primary := false, px := 17) -> void:
	_actions[id] = r
	_panels.append(r)
	var hot := _hover == id
	var fill := Color("eab964") if primary else BASE
	if hot:
		fill = Color("ffda8b") if primary else Color("35555c")
	draw_rect(r, fill)
	draw_rect(r, GOLD if hot or primary else EDGE, false, 1.5)
	draw_line(r.position + Vector2(1, 2), r.position + Vector2(r.size.x - 1, 2), Color(1, 1, 0.82, 0.14))
	_center(caption, r, px, INK if primary else TEXT)


func _draw() -> void:
	_actions.clear()
	_panels.clear()
	if game == null:
		return
	_header()
	_mission()
	_dock()
	var left := size.x - 68
	for i in 4:
		_button(["help", "zoom_in", "zoom_out", "home"][i], Rect2(left, 109 + i * 49, 44, 44), ["?", "+", "−", ""][i], false, 24)
	_icon("castle", left+9, 265, 26)
	if overlay != "":
		_actions.clear()
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.05, 0.08, 0.68))
		_dialog()
	if notice != "":
		var y := (size.y - 253) if overlay == "" else (size.y * 0.5 + 327)
		var w := maxf(260, _body.get_string_size(notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 48)
		var banner := Rect2((size.x-w)*0.5, y, w, 42)
		draw_rect(banner, Color("10222bef"))
		draw_rect(banner, RED if notice_bad else BRASS, false)
		_center(notice, banner, 17, RED if notice_bad else TEXT)


func _header() -> void:
	var band := Rect2(0, 0, size.x, 84)
	_panels.append(band)
	draw_rect(band, INK)
	draw_line(Vector2(0, 81), Vector2(size.x, 81), BRASS, 2)
	draw_line(Vector2(0, 85), Vector2(size.x, 85), Color(0, 0, 0, 0.35), 3)
	_icon("crest", 23, 13, 54)
	_text("Пограничный лес", 88, 14, 29, GOLD, true)
	_text("ОБОРОНА ГОРОДА", 90, 50, 13, DIM)
	var step := (size.x - 325 - 390) / 4
	var flow := game.income()
	_stat(324, "food", "Еда", str(floori(game.food)), flow.x)
	_stat(324 + step, "wood", "Дерево", str(floori(game.wood)), flow.y)
	_stat(324 + step*2, "people", "Население", str(game.population))
	_stat(324 + step*3, "castle", "Замок", "%d / %d" % [game.hp, game.rules.castle_hp])
	var rx := size.x - 388
	_icon("sun", rx + 7, 18, 40)
	_text("День %d / %d" % [game.day, game.rules.days], rx + 54, 15, 23, TEXT, true)
	var length: float = 108.0 / game.rules.ticks_per_day
	var phase: float = game.tick % game.rules.ticks_per_day + fraction
	for i in game.rules.ticks_per_day:
		var bar := Rect2(rx + 56 + i * length, 52, length - 3, 5)
		draw_rect(bar, EDGE)
		bar.size.x *= clampf(phase-i, 0, 1)
		draw_rect(bar, GOLD)
	var label := "Пауза"
	if paused:
		label = "Начать" if game.tick == 0 else "Продолжить"
	_button("pause", Rect2(size.x-204, 17, 127, 46), label, paused, 16)
	_button("speed", Rect2(size.x-69, 17, 48, 46), "%d×" % speed)


func _stat(x: float, icon: String, label: String, value: String, flow := 0.0) -> void:
	draw_line(Vector2(x, 19), Vector2(x, 62), Color("365058"))
	_icon(icon, x + 17, 20, 38)
	_text(label, x + 65, 12, 15, DIM)
	_text(value, x + 65, 31, 25, TEXT, true)
	if not is_zero_approx(flow):
		var dx := _display.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
		_text("%+.1f" % flow, x + 73 + dx, 40, 15, MINT if flow > 0 else RED)


func _mission() -> void:
	var label := "Продержитесь %d дней" % game.rules.days
	var hint := "Постройте ферму на поляне"
	if game.slots("farm") > 0:
		hint = "Назначьте двух фермеров"
	if game.workers.farmer >= 2:
		if game.slots("barracks") == 0 or game.slots("lodge") == 0:
			hint = "Постройте казарму и домик лесоруба"
		elif game.workers.warrior == 0:
			hint = "Назначьте воинов для обороны"
		elif game.workers.lumberjack == 0:
			hint = "Назначьте лесоруба для добычи дерева"
		elif game.clues.is_empty():
			hint = "Отправьте разведчика в лес"
		elif game.hypotheses().size() > 1:
			hint = "Продолжайте поиски улик в лесу"
		elif not game.ward:
			hint = "Установите оберег через досье"
		else:
			hint = "Защищайте замок от набегов"
	if not game.expedition.is_empty():
		hint = "Воин в разведке" if game.expedition.role == "warrior" else "Лесоруб в разведке"
	elif game.hp < game.rules.castle_hp and game.last_repair_day < game.day and game.wood >= game.rules.repair_cost:
		hint = "Нажмите на замок для ремонта"
	if game.hunger > 0:
		hint = "Голод! Увеличьте добычу еды"
	if selected != "":
		label = game.rules.buildings[selected].title
		hint = "ЛКМ по клетке  ·  ПКМ для отмены"
	elif paused and game.tick == 0 and game.workers.farmer >= 2 and game.workers.warrior > 0 and game.expedition.is_empty():
		hint = "Нажмите пробел, чтобы начать"
	var box := Rect2(22, 107, 384, 81)
	draw_rect(box, Color("0d2029e6"))
	draw_rect(Rect2(22, 107, 4, 81), GOLD)
	_text(label, 43, 114, 24, GOLD, true)
	_text(hint, 44, 150, 16, RED if game.hunger > 0 else TEXT)
	_panels.append(box)


func _dock() -> void:
	var x := floorf((size.x - 1396) / 2)
	var y := size.y - 199
	_frame(Rect2(x, y, 679, 179), true)
	_text("Строительство", x + 19, y + 9, 25, GOLD, true)
	_text("Выберите здание, затем клетку", x + 395, y + 18, 15, DIM)
	for i in Game.KINDS.size():
		var kind: String = Game.KINDS[i]
		var spec: Resource = game.rules.buildings[kind]
		var r := Rect2(x + 16 + 219*i, y + 53, 209, 109)
		var id := "build_" + kind
		_actions[id] = r
		var hot := selected == kind or _hover == id
		draw_rect(r, Color("304c4b") if hot else BASE)
		draw_rect(r, GOLD if hot else EDGE, false, 2 if hot else 1)
		draw_texture_rect(_images["img_" + kind], Rect2(r.position + Vector2(-4, -5), Vector2(96, 104)), false)
		var pos := r.position + Vector2(86, 13)
		_text(spec.title if kind != "lodge" else "Домик", pos.x, pos.y, 22, TEXT, true)
		if kind == "lodge":
			_text("лесоруба", pos.x, pos.y + 23, 20, TEXT, true)
		else:
			_text("%d места" % spec.slots, pos.x, pos.y + 27, 14, DIM)
		_icon("wood", pos.x, pos.y + 56, 23)
		_text(str(spec.wood), pos.x+25, pos.y+57, 16, TEXT if game.wood >= spec.wood else RED)
		if spec.food:
			_icon("food", pos.x+55, pos.y+56, 23)
			_text(str(spec.food), pos.x+81, pos.y+57, 16, TEXT if game.food >= spec.food else RED)
	x += 693
	_frame(Rect2(x, y, 365, 179))
	_text("Жители", x + 18, y + 8, 24, GOLD, true)
	_text("Свободно  %d" % game.available(), x+225, y+17, 16, MINT if game.available() > 0 else DIM)
	for i in ROLES.size():
		var kind: String = Game.KINDS[i]
		var role: String = ROLES[i]
		var top := y + 47 + i * 41
		_icon(role, x + 18, top + 3, 28)
		_text(game.rules.buildings[kind].profession, x + 55, top + 5, 17)
		_button("dec_" + role, Rect2(x + 194, top, 36, 34), "−", false, 21)
		_center("%d / %d" % [game.workers[role], game.slots(kind)], Rect2(x + 230, top, 79, 34), 17)
		_button("inc_" + role, Rect2(x + 309, top, 36, 34), "+", false, 21)
	x += 379
	_frame(Rect2(x, y, 324, 179))
	_text("Разведка", x + 18, y + 8, 24, GOLD, true)
	_text("Улики  %d / %d" % [game.clues.size(), game.rules.clues.size()], x+200, y+17, 16, DIM)
	_button("dossier", Rect2(x+17, y+51, 290, 52), "Досье угроз", false, 18)
	_icon("book", x+34, y+61, 32)
	var bar := Rect2(x+17, y+113, 290, 48)
	if not game.expedition.is_empty():
		var remaining: float = game.expedition.eta - fraction
		draw_rect(bar, BASE)
		draw_rect(Rect2(bar.position, bar.size * Vector2(1.0 - remaining/game.expedition.duration, 1)), Color("35554c"))
		_center("До возврата  %d с" % ceili(remaining*game.rules.tick_seconds / speed), bar)
	elif game.clues.size() == game.rules.clues.size():
		_center("Все улики собраны", bar, 17, MINT)
	else:
		_button("scout_warrior", Rect2(x+17, y+113, 138, 48), "В лес • воин", false, 15)
		_button("scout_lumberjack", Rect2(x+162, y+113, 145, 48), "В лес • лесоруб", false, 15)


func _dialog() -> void:
	var r := Rect2((size.x - 750) / 2, (size.y - 610) / 2, 750, 610)
	var titles := {"help": "Как играть", "dossier": "Досье угроз", "building": "Постройка", "end": "Итоги обороны"}
	if overlay in ["building", "end"]:
		r = r.grow_side(SIDE_TOP, -112).grow_side(SIDE_BOTTOM, -112)
	_frame(r, true)
	var x := r.position.x + 35
	var y := r.position.y
	_text(titles[overlay], x, y+19, 34, GOLD, true)
	if overlay != "end":
		_button("cancel", Rect2(r.end.x - 70, y+22, 42, 42), "×", false, 24)
	draw_line(Vector2(x, y+76), Vector2(r.end.x-35, y+76), EDGE)
	y += 94
	match overlay:
		"dossier":
			_dossier(x, y)
		"help":
			_help(x, y)
		"building":
			_building(x, y)
		"end":
			_text("Город выстоял!" if game.result == "win" else game.log.front(), x, y, 33, TEXT, true)
			_text("День %d    •    Прочность замка %d    •    Жителей %d" % [game.day, game.hp, game.population], x, y+68, 20)
			_text("Набегов  %d     •     Найдено улик  %d" % [game.raids, game.clues.size()], x, y+110, 18, DIM)
			_button("restart", Rect2(x, y+194, 680, 58), "Новая партия", true, 20)


func _dossier(x: float, y: float) -> void:
	var possible := game.hypotheses()
	for i in game.rules.hypotheses.size():
		var label: String = game.rules.hypotheses[i]
		var r := Rect2(x + i * 173, y, 161, 41)
		var active := label in possible
		draw_rect(r, LIGHT if active else BASE)
		_center(label, r, 17, GOLD if active else EDGE)
		if not active:
			draw_line(Vector2(r.position.x + 15, r.get_center().y), Vector2(r.end.x - 15, r.get_center().y), DIM)
	y += 52
	if game.clues.is_empty():
		_text("В лесу что-то происходит", x, y+26, 28, TEXT, true)
		_text("Отправьте воина или лесоруба за уликами. На время вылазки", x, y+85, 18, DIM)
		_text("он не будет защищать город или заготавливать дерево.", x, y+115, 18, DIM)
		_text("Воин идёт быстрее. Лесоруб оставит оборону в полном составе.", x, y+164, 17, DIM)
		_text("Улики помогут опознать угрозу и снять усиление от тумана.", x, y+199, 17, DIM)
	for i in game.clues.size():
		var clue: Dictionary = game.clues[i]
		var top := y + i * 66
		_text(clue.title, x, top, 21, GOLD, true)
		_text("%s   •   Участок %d, %d" % [clue.source, clue.cell.x+1, clue.cell.y+1], x+437, top+5, 15, DIM)
		_text(clue.description, x, top+28, 16)
	y += 275
	if not game.expedition.is_empty() or game.clues.size() == game.rules.clues.size():
		var status := "Разведчик в пути. Закройте досье, чтобы продолжить." if not game.expedition.is_empty() else "Все улики собраны"
		_center(status, Rect2(x, y, 680, 83), 17, DIM)
	else:
		_text("Запасы на вылазку • %d ед. еды" % game.rules.scout_food, x, y, 17, DIM)
		_button("scout_warrior", Rect2(x, y+35, 332, 48), "Послать воина")
		_button("scout_lumberjack", Rect2(x+348, y+35, 332, 48), "Послать лесоруба")
	var label := "Оберег • определите угрозу"
	if game.ward:
		label = "Оберег установлен"
	elif possible.size() == 1:
		label = "Установить оберег  •  %d дерева" % game.rules.ward_wood
	_button("counter", Rect2(x, y+97, 680, 54), label, possible.size() == 1 and not game.ward)


func _building(x: float, y: float) -> void:
	var kind: String = game.buildings[inspected]
	draw_texture_rect(_images["img_" + kind], Rect2(x - 5, y-18, 180, 195), false)
	x += 204
	if kind == "castle":
		_text("Замок", x, y+5, 30, TEXT, true)
		_text("Прочность  %d / %d" % [game.hp, game.rules.castle_hp], x, y+58, 19)
		_text("Ремонт раз в день. Очагов тумана • %d" % game.corruption.size(), x, y+99, 17, DIM)
		_button("repair", Rect2(x, y+182, 475, 56), "Ремонт +%d  •  %d дерева" % [game.rules.repair_hp, game.rules.repair_cost], true)
	else:
		var spec: Resource = game.rules.buildings[kind]
		_text(spec.title, x, y+5, 30, TEXT, true)
		_text("%s   •   Рабочих мест  %d" % [spec.profession, spec.slots], x, y+58, 19)
		_text("При разборе лишние работники освободятся.", x, y+99, 16, DIM)
		_button("demolish", Rect2(x, y+182, 475, 56), "Разобрать  •  вернуть %d дерева" % floori(spec.wood * 0.5))


func _help(x: float, y: float) -> void:
	var lines := [
		"Сохраните замок и население до конца %d-го дня." % game.rules.days,
		"Выберите постройку и нажмите на клетку поляны.",
		"Назначьте двух фермеров, иначе город начнёт голодать.",
		"Лесорубы приносят дерево, воины сдерживают набеги.",
		"Числа у запасов показывают изменение за один такт.",
		"Откройте досье и отправьте разведчика за уликами.",
		"Оберег ослабляет врага и снимает усиление от тумана.",
		"Нажмите на замок для ремонта или на здание для разбора.",
		"Пробел   •   пауза                       1 / 2 / 3   •   строительство",
		"WASD / стрелки   •   камера     Колесо   •   масштаб",
		"ПКМ / Esc   •   отмена               Tab   •   досье"
	]
	for i in lines.size():
		_text(lines[i], x, y+36*i, 18, GOLD if i == 0 else (DIM if i >= 8 else TEXT))
	_button("restart", Rect2(x, y+424, 320, 52), "Новая партия")
	_button("cancel", Rect2(x+340, y+424, 340, 52), "Вернуться", true)
