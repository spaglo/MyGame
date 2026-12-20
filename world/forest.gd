extends Node2D

signal clicked(cell: Vector2i)
signal wall_requested(start: Vector2i, end: Vector2i)
signal survey_requested(site: int)

const Grid = preload("res://sim/grid.gd")

const Game = preload("res://sim/game.gd")
const Layout = preload("res://sim/layout.gd")
const BUILDINGS := {
	"castle": preload("res://actors/buildings/castle.tscn"),
	"farm": preload("res://actors/buildings/farm.tscn"),
	"lodge": preload("res://actors/buildings/lodge.tscn"),
	"barracks": preload("res://actors/buildings/barracks.tscn"),
	"hunting_lodge": preload("res://actors/buildings/hunting_lodge.tscn"),
	"house": preload("res://actors/buildings/house.tscn"),
	"storage": preload("res://actors/buildings/storage.tscn"),
	"forge": preload("res://actors/buildings/forge.tscn"),
	"chapel": preload("res://actors/buildings/chapel.tscn"),
	"infirmary": preload("res://actors/buildings/infirmary.tscn"),
	"tower": preload("res://actors/buildings/tower.tscn"),
	"library": preload("res://actors/buildings/library.tscn"),
	"tavern": preload("res://actors/buildings/tavern.tscn"),
	"wall": preload("res://actors/buildings/wall.tscn"),
	"gate": preload("res://actors/buildings/gate.tscn"),
}
const DIAMOND := [Vector2(0, -16), Vector2(32, 0), Vector2(0, 16), Vector2(-32, 0), Vector2(0, -16)]
const EMPTY := Vector2i(-200, -200)

@onready var ground: TileMapLayer = $Ground
@onready var objects: Node2D = $Objects/Buildings
@onready var camera: Camera2D = $Camera
@onready var markings: Node2D = $Markings
@onready var plots: Node2D = $Objects/Plots
@onready var effects: Node2D = $Effects
@onready var cursor: Node2D = $Cursor
@onready var units = $Units
@onready var _default_zoom := camera.zoom
@onready var _default_view := camera.position
var game: Game
var selected := ""
var hover := EMPTY
var structures := {}
var _placed := {}
var _ghost: Sprite2D
var _ghost_kind := ""
var motes: Array[Vector2] = []
var road: Array[Vector3] = []
var time := 0.0
var fraction := 0.0
var dragging := false
var wall_start := EMPTY
var hover_site := -1
var enabled := true
var planning := false
var _impact_turn := -1
var _impact_start := 0.0
var _aim := EMPTY


func _ready() -> void:
	markings.draw.connect(_draw_markings)
	plots.draw.connect(_draw_plots)
	effects.draw.connect(_draw_effects)
	cursor.draw.connect(_draw_cursor)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7894
	for i in 110:
		motes.append(Vector2(rng.randf_range(-310, 310), rng.randf_range(-186, 152)))
	for i in range(-5, 72):
		for j in 3:
			road.append(Vector3(sin(i * 0.08) * 7 + rng.randf_range(-7, 7), i, rng.randf_range(1, 4)))


func read_layout(rules: Resource) -> Layout:
	var map := Layout.new()
	_placed.clear()
	var coarse := floori(float(rules.grid_size) / Layout.DIV)
	for tile in ground.get_used_cells():
		if not Rect2i(0, 0, coarse, coarse).has_point(tile):
			continue
		var data := ground.get_cell_tile_data(tile)
		if data:
			map.set_tile(tile, data.get_custom_data("clearing"))
	var castle: Sprite2D = $Objects/Buildings/Castle
	map.castle = Layout.center(ground.local_to_map(ground.to_local(castle.global_position)))
	if not map.is_clearing(map.castle, rules):
		push_error("Forest: поставьте Castle на светлую клетку Ground внутри игровой карты.")
		return null
	_placed[map.castle] = castle
	for marker in $ScoutTargets.get_children():
		if marker is Marker2D:
			var site := Layout.center(ground.local_to_map(ground.to_local(marker.global_position)))
			if not map.terrain.has(site) or map.is_clearing(site, rules) or site in map.sites:
				push_error("Forest: %s должен указывать на отдельный участок леса." % marker.name)
				return null
			map.sites.append(site)
	if map.sites.size() != Layout.CITY:
		push_error("Forest: нужны четыре Marker2D в ScoutTargets по порядку маршрутов.")
		return null
	var occupied := Layout.cells(map.castle, 3)
	for node in objects.get_children():
		if node == castle or not node is Sprite2D:
			continue
		var kind := ""
		for key in Game.KINDS:
			if node.scene_file_path == BUILDINGS[key].resource_path:
				kind = key
		if kind == "":
			push_error("Forest: неизвестный тип здания %s." % node.name)
			return null
		var size: int = rules.buildings[kind].size
		var pivot := Layout.pick(ground, ground.to_local(node.global_position) - Layout.offset(size))
		for cell in Layout.cells(pivot, size):
			if not map.is_clearing(cell, rules) or cell in occupied:
				push_error("Forest: проверьте границы и пересечения здания %s." % node.name)
				return null
			occupied.append(cell)
		map.buildings[pivot] = kind
		_placed[pivot] = node
	return map


func _fit(spr: Sprite2D, kind: String, pivot: Vector2i) -> void:
	var size := game.grid.side(kind)
	spr.scale = Vector2.ONE * [0.0, 0.275, 0.58, 0.82][size]
	spr.position = _center(pivot) + Layout.offset(size)


func setup(model: Game) -> void:
	game = model
	selected = ""
	time = 0.0
	planning = false
	_impact_turn = -1
	hover = EMPTY
	hover_site = -1
	wall_start = EMPTY
	dragging = false
	fraction = 0.0
	for sprite in structures.values():
		if sprite not in _placed.values():
			sprite.queue_free()
	structures = _placed.duplicate()
	for cell in structures:
		_fit(structures[cell], game.buildings[cell], cell)
		structures[cell].show()
	units.reset()
	recall()
	refresh()


func _center(cell: Vector2i) -> Vector2:
	return Layout.point(ground, cell)


func recall() -> void:
	camera.zoom = _default_zoom
	camera.position = _default_view
	camera.force_update_scroll()


func refresh() -> void:
	for cell in structures.keys():
		if not game.buildings.has(cell) or structures[cell].scene_file_path != BUILDINGS[game.buildings[cell]].resource_path:
			var sprite: Sprite2D = structures[cell]
			if sprite == _placed.get(cell):
				sprite.hide()
			else:
				sprite.queue_free()
			structures.erase(cell)
	for cell in game.buildings:
		if structures.has(cell):
			continue
		var spr: Sprite2D = BUILDINGS[game.buildings[cell]].instantiate()
		_fit(spr, game.buildings[cell], cell)
		objects.add_child(spr)
		structures[cell] = spr
	for cell in structures:
		var spr: Sprite2D = structures[cell]
		var fort := game.grid.durability.has(cell)
		spr.self_modulate.a = (0.32 if planning else 0.51) if (planning or selected != "") and not fort else 1.0
	if _impact_turn != game.tick:
		_impact_turn = game.tick
		_impact_start = time
	if selected != _ghost_kind:
		wall_start = EMPTY
		if _ghost:
			_ghost.queue_free()
			_ghost = null
		_ghost_kind = selected
		if selected != "":
			_ghost = BUILDINGS[selected].instantiate()
			_ghost.hide()
			cursor.add_child(_ghost)
	var affected: Array[Vector2i] = []
	for cell in game.corruption:
		var tile := Layout.tile_of(cell)
		if tile not in affected:
			affected.append(tile)
	$Objects/Trees.set_corruption(affected)
	markings.queue_redraw()
	plots.queue_redraw()
	cursor.queue_redraw()


func _pin(index: int) -> Vector2:
	return _center(game.layout.sites[index]) + Vector2(0, -6)


func _site_at(pos: Vector2) -> int:
	if selected == "":
		for i in game.layout.sites.size():
			if pos.distance_squared_to(_pin(i)) <= 100:
				return i
	return -1


func cancel_drag() -> void:
	dragging = false
	wall_start = EMPTY
	cursor.queue_redraw()


func _input(event: InputEvent) -> void:
	# Если кнопку отпустили поверх панели, до _unhandled_input событие не дойдёт.
	if event is InputEventMouseButton and not event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and wall_start != EMPTY:
			call_deferred("_release_drag")
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = false


func _release_drag() -> void:
	if wall_start != EMPTY:
		cancel_drag()


func _unhandled_input(event: InputEvent) -> void:
	if game == null or not enabled or game.result != "":
		return
	if event is InputEventMouseButton:
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = event.pressed
		if not event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT and wall_start != EMPTY:
				var origin := wall_start
				wall_start = EMPTY
				wall_requested.emit(origin, Layout.pick(ground, point))
				cursor.queue_redraw()
			return
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var pos := to_global(point)
				var factor := 1.125 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.125
				camera.zoom = Vector2.ONE * clampf(camera.zoom.x * factor, 1.25, 4.5)
				camera.force_update_scroll()
				camera.position += pos - (get_canvas_transform().affine_inverse() * event.position)
			MOUSE_BUTTON_LEFT:
				var site := _site_at(point)
				if site >= 0:
					survey_requested.emit(site)
					return
				var cell := Layout.pick(ground, point)
				if selected == "wall":
					wall_start = cell
					cursor.queue_redraw()
					return
				if selected.is_empty():
					cell = _pick_building(cell, point)
				clicked.emit(cell)
	elif event is InputEventMouseMotion and dragging:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
			dragging = false
		else:
			camera.position -= event.relative / camera.zoom


func _pick_building(fallback: Vector2i, point: Vector2) -> Vector2i:
	if game.grid.kind_at(fallback) != "":
		return game.grid.anchor(fallback)
	if planning:
		return fallback
	var cell := fallback
	var front := -INF
	for tile in structures:
		var spr: Sprite2D = structures[tile]
		if spr.position.y >= front and spr.is_pixel_opaque(spr.to_local(to_global(point))):
			front = spr.position.y
			cell = tile
	return cell


func _process(delta: float) -> void:
	if game == null:
		return
	if enabled:
		_input_camera(delta)
	elif hover != EMPTY:
		hover = EMPTY
		hover_site = -1
		cursor.queue_redraw()
	time += delta
	units.update_positions(game, structures, ground, fraction, planning or selected != "")
	effects.queue_redraw()


func _input_camera(delta: float) -> void:
	var dx := int(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	var dy := int(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	camera.position += Vector2(dx, dy).normalized() * 550.0 * delta / camera.zoom
	var origin := _center(game.castle_cell)
	var offset := camera.position - origin
	camera.position = origin + offset.clamp(Vector2(-375, -197), Vector2(375, 195))
	var point := get_local_mouse_position()
	var cell := Layout.pick(ground, point)
	var site := _site_at(point)
	if get_viewport().gui_get_hovered_control() != null:
		cell = EMPTY
		site = -1
		if wall_start != EMPTY and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			cancel_drag()
	var aim := _pick_building(cell, point) if cell != EMPTY and selected == "" and site < 0 else cell
	if hover != cell or hover_site != site or aim != _aim:
		hover = cell
		hover_site = site
		_aim = aim
		cursor.queue_redraw()


func _outline(layer: Node2D, cell: Vector2i, fill: Color, stroke: Color, width: float = 1, size := 1) -> void:
	var p := PackedVector2Array()
	var center := _center(cell) + Layout.offset(size)
	for point in DIAMOND:
		p.append(center + point * size / Layout.DIV)
	layer.draw_colored_polygon(p, fill)
	layer.draw_polyline(p, stroke, width)


func _draw_markings() -> void:
	if game == null:
		return
	var center := _center(game.castle_cell)
	for stone in road:
		markings.draw_rect(Rect2(center + Vector2(stone.x, stone.y), Vector2(stone.z, 1.5)), Color("cfb370"))
	if selected.is_empty() and not planning:
		for cell in game.grid.city_cells:
			if cell == Layout.center(Layout.tile_of(cell)):
				_outline(markings, cell, Color.TRANSPARENT, Color(0.2, 0.34, 0.13, 0.14), 0.7, 3)


# Кроны на кромке поляны не должны скрывать сетку и крайние секции стен.
# Деревья и здания сортируются по высоте внутри своих слоёв.
func _draw_plots() -> void:
	if game == null or (selected.is_empty() and not planning):
		return
	for cell in game.grid.city_cells:
		if not game.grid.occupied.has(cell):
			_outline(plots, cell, Color(1, 0.93, 0.63, 0.11), Color(1, 0.98, 0.76, 0.52), 0.48)
		else:
			_outline(plots, cell, Color(0.18, 0.11, 0.15, 0.36), Color(0.28, 0.1, 0.12, 0.38), 0.5)
	for pivot in game.buildings:
		var size := game.grid.side(game.buildings[pivot])
		_outline(plots, pivot, Color("18283865"), Color("dba15ee0"), 0.85, size)


func _caption(layer: Node2D, position_: Vector2, text: String, color := Color("ffdfa1")) -> void:
	# Фиксированный размер подписи в экранных пикселях при любом масштабе.
	var font := ThemeDB.fallback_font
	var w := ceili(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
	layer.draw_set_transform(position_, 0, Vector2.ONE / camera.zoom)
	layer.draw_rect(Rect2(-w * 0.5 - 8, -18, w + 16, 25), Color("192331ee"))
	layer.draw_string(font, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, color)
	layer.draw_set_transform(Vector2.ZERO)


func _range(pivot: Vector2i) -> void:
	var center := _center(pivot) + Layout.offset(2)
	var circle := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		circle.append(center + (Layout.STEP_X * cos(a) + Layout.STEP_Y * sin(a)) * game.rules.tower_range)
	cursor.draw_colored_polygon(circle, Color(1, 0.92, 0.68, 0.08))
	cursor.draw_polyline(circle, Color(1, 0.87, 0.57, 0.8), 0.8)


func _draw_cursor() -> void:
	if _ghost:
		_ghost.hide()
	if hover == EMPTY or game == null or game.result != "" or hover_site >= 0:
		return
	if selected.is_empty():
		var kind := game.grid.kind_at(_aim)
		if kind != "":
			var anchor := game.grid.anchor(_aim)
			if kind == "tower":
				_range(anchor)
			_outline(cursor, anchor, Color(1, 0.92, 0.57, 0.15), Color("fff4a8"), 1, game.grid.side(kind))
			var label: String = "Замок" if kind == "castle" else game.rules.buildings[kind].title
			if kind in Grid.FORTS:
				label += "  •  %d прочн." % game.grid.durability[anchor]
			_caption(cursor, structures[anchor].position + Vector2(0, 23), label)
		return
	var row := selected == "wall" and wall_start != EMPTY
	var cells := Grid.segment(wall_start, hover) if row else game.grid.footprint(hover, selected)
	var problem := game.wall_error(wall_start, hover) if row else game.can_build(selected, hover)
	var color := Color("b4ff9d") if problem == "" else Color("ff8879")
	if selected == "tower":
		_range(hover)
	for cell in cells:
		_outline(cursor, cell, Color(color, 0.35), color, 0.9)
	if row:
		var cost: int = cells.size() * game.rules.buildings.wall.wood
		_caption(cursor, _center(cells.back()) + Vector2(0, 20), "%d секц. • %d дерева" % [cells.size(), cost], color)
	else:
		_fit(_ghost, selected, hover)
		_ghost.modulate = Color(color, 0.68)
		_ghost.show()


func _draw_sites() -> void:
	for i in game.layout.sites.size():
		var pos := _pin(i)
		var active := hover_site == i
		var used := false
		for clue in game.investigation.reports:
			if clue.site == i:
				used = true
				break
		var tone := Color("ffc96c") if not used else Color("8bddbd")
		if active:
			tone = Color("fff1ba")
		effects.draw_line(pos + Vector2(0, 7), pos + Vector2(0, 11), tone, 1.5)
		effects.draw_circle(pos, 9.5 if active else 8.5, Color("172434"))
		effects.draw_arc(pos, 8, 0, TAU, 20, tone, 1.3 if active else 0.8)
		effects.draw_set_transform(pos, 0, Vector2.ONE * 0.46)
		effects.draw_string(ThemeDB.fallback_font, Vector2(-7, 8), str(i+1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, tone)
		effects.draw_set_transform(Vector2.ZERO)
		if active:
			_caption(effects, pos + Vector2(0, -14), Layout.SITES[i] + "  •  " + Layout.RISKS[i] + " риск")


func _draw_effects() -> void:
	if game == null:
		return
	_combat_feedback()
	var center := _center(game.castle_cell)
	for nest in game.nests:
		var at := _center(nest)
		for j in 6:
			var segment := at + Vector2(cos(1.05 * j) * 11, sin(1.05 * j) * 6)
			effects.draw_circle(segment, 5, Color("482034"))
			effects.draw_circle(segment, 2.8 + sin(time * 3 + j), Color("e56828"))
	if game.curse_until > game.tick or game.people.sick() > 0:
		var haze := Color("bd95ff") if game.curse_until > game.tick else Color("bbe654")
		for i in 12:
			var phase := i * TAU / 12 + time * 0.6
			var light := center + Vector2(cos(phase) * 33, sin(phase) * 17 - 7 - 5 * sin(i + time))
			effects.draw_circle(light, 4, Color(haze, 0.3))
			effects.draw_circle(light, 1, haze)
	for i in motes.size():
		var a := sin(time * 1.3 + i * 0.73)
		if a > 0.25:
			var p := center + motes[i] + Vector2(cos(i + time * 0.36)*9, sin(i + time * 0.46)*6)
			effects.draw_rect(Rect2(p, Vector2(1.5, 1.5)), Color(1, 1, 0.5, 0.8 * a))
	for cell in game.corruption:
		var pos := _center(cell)
		for j in 6:
			var rise := fposmod(time * 6 + j * 7, 42)
			var light := pos + Vector2(sin(j + time)*11, -rise)
			effects.draw_circle(light, 6, Color(0.65, 0.21, 0.95, 0.13))
			effects.draw_circle(light, 1, Color(0.98, 0.69, 1, 0.88))
	if not game.expedition.is_empty():
		var e := game.expedition
		var route: Array = e.path
		for i in range(1, route.size()):
			var start := _center(route[i - 1])
			var end := _center(route[i])
			effects.draw_dashed_line(start, end, Color("ffe198"), 1.5, 4.0)
		var here: Vector2 = units.scout_position
		effects.draw_arc(here, 7.0, 0, TAU, 16, Color("ffe198"), 1.5)
	for unit in game.undead.units:
		var point: Vector2 = units.enemy_position(unit, ground, fraction)
		var tint: Color = {"undead":Color("f78cff"), "beetle":Color("ffab36"), "beast":Color("ff7456")}[unit.kind]
		effects.draw_circle(point, 7, Color(0.16, 0.06, 0.27, 0.72))
		effects.draw_arc(point, 7, 0, TAU, 16, tint, 1)
		var bar := point + Vector2(-7, -21)
		effects.draw_rect(Rect2(bar - Vector2.ONE, Vector2(16, 4)), Color("291838"))
		effects.draw_rect(Rect2(bar, Vector2(14.0 * unit.power / unit.initial, 2)), tint)
	if game.watch.eta:
		effects.draw_arc(units.watch_position, 7.0, 0, TAU, 16, Color("92efe0"), 1)
	var alarm := game.watch.alarm
	if alarm != "" and game.tick - game.watch.alarm_tick < 3:
		var marked := game.castle_cell
		for cell in game.buildings:
			if game.buildings[cell] == alarm:
				marked = cell
				break
		var spr: Sprite2D = structures[marked]
		var roof := spr.position + Vector2(0, -84 * spr.scale.y)
		var sign := roof + Vector2(0, sin(time * 5.0) * 1.5)
		effects.draw_circle(sign, 8, Color("421f2d"))
		effects.draw_arc(sign, 8.0, 0, TAU, 20, Color("ff975f"), 1)
		effects.draw_rect(Rect2(sign + Vector2(-1, -5), Vector2(2, 6)), Color("ffdb91"))
		effects.draw_rect(Rect2(sign + Vector2(-1, 3), Vector2(2, 2)), Color("ffdb91"))
	if enabled and selected.is_empty():
		_draw_sites()


func _combat_feedback() -> void:
	for cell in game.grid.durability:
		var kind: String = game.buildings[cell]
		var max_hp: int = game.rules.buildings[kind].durability
		max_hp += 20 if game.studies.learned("craft") else 0
		max_hp += 30 if game.reinforced.has(cell) else 0
		var stock: int = game.grid.durability[cell]
		if stock >= max_hp and not planning:
			continue
		var base := _center(cell) + Vector2(-5.5, -12 if kind == "wall" else -18)
		effects.draw_rect(Rect2(base-Vector2(0.5,0.5),Vector2(12,2.4)),Color("19192c"))
		effects.draw_rect(Rect2(base,Vector2(11.0 * stock / max_hp,1.4)),Color("ff9762") if stock * 2 < max_hp else Color("94e896"))
	var age := time - _impact_start
	if age >= 0.88:
		return
	for hit in game.undead.impacts:
		var goal: Vector2 = _center(hit.cell) + hit.offset - Vector2(0,7)
		var arrow: bool = hit.source != hit.cell
		var tint := Color("ffe082") if arrow else Color("f6a66f")
		if arrow and age < 0.28:
			var origin := _center(hit.source) + Vector2(0,-24)
			var progress := age / 0.28
			var p := origin.lerp(goal,progress) + Vector2.UP * sin(progress * PI) * 13.0
			effects.draw_line(p - 9 * (goal-origin).normalized(),p,tint,1.6)
			effects.draw_circle(p,1.6,Color("fff9db"))
			continue
		var t := age - (0.28 if arrow else 0.0)
		if t < 0.25:
			for i in 6:
				var dir := Vector2.from_angle(PI*i/3)
				effects.draw_line(goal+dir*16*t,goal+dir*(5+16*t),Color(tint,1.0-t*4.0),1.2)
		if t < 0.56:
			_caption(effects, goal + Vector2.UP*(13+t*15), "−%d" % hit.amount, tint)
