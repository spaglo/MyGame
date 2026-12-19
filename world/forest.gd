extends Node2D

signal clicked(cell: Vector2i)

const Game = preload("res://sim/game.gd")
const Layout = preload("res://sim/layout.gd")
const BUILDINGS := {
	"castle": preload("res://actors/buildings/castle.tscn"),
	"farm": preload("res://actors/buildings/farm.tscn"),
	"lodge": preload("res://actors/buildings/lodge.tscn"),
	"barracks": preload("res://actors/buildings/barracks.tscn"),
	"hunting_lodge": preload("res://actors/buildings/hunting_lodge.tscn")
}
const DIAMOND := [Vector2(0, -16), Vector2(32, 0), Vector2(0, 16), Vector2(-32, 0), Vector2(0, -16)]
const EMPTY := Vector2i(-200, -200)

@onready var ground: TileMapLayer = $Ground
@onready var objects: Node2D = $Objects/Buildings
@onready var camera: Camera2D = $Camera
@onready var markings: Node2D = $Markings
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


func _ready() -> void:
	markings.draw.connect(_draw_markings)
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
	for cell in ground.get_used_cells():
		if not Rect2i(0, 0, rules.grid_size, rules.grid_size).has_point(cell):
			continue
		var data := ground.get_cell_tile_data(cell)
		if data:
			map.terrain[cell] = data.get_custom_data("clearing")
	var castle: Sprite2D = $Objects/Buildings/Castle
	map.castle = ground.local_to_map(ground.to_local(castle.global_position))
	if not map.is_clearing(map.castle, rules):
		push_error("Forest: поставьте Castle на светлую клетку Ground внутри игровой карты.")
		return null
	_placed[map.castle] = castle
	for marker in $ScoutTargets.get_children():
		if marker is Marker2D:
			var site := ground.local_to_map(ground.to_local(marker.global_position))
			if not map.terrain.has(site) or map.is_clearing(site, rules) or site in map.sites:
				push_error("Forest: %s должен указывать на отдельный участок леса." % marker.name)
				return null
			map.sites.append(site)
	if map.sites.is_empty():
		push_error("Forest: добавьте Marker2D в ScoutTargets.")
		return null
	for node in objects.get_children():
		if node == castle or not node is Sprite2D:
			continue
		var cell := ground.local_to_map(ground.to_local(node.global_position))
		var kind := ""
		for key in Game.KINDS:
			if node.scene_file_path == BUILDINGS[key].resource_path:
				kind = key
		if kind == "" or not map.is_clearing(cell, rules) or cell in _placed:
			push_error("Forest: проверьте тип и клетку начального здания %s." % node.name)
			return null
		map.buildings[cell] = kind
		_placed[cell] = node
	return map


func setup(model: Game) -> void:
	game = model
	selected = ""
	time = 0.0
	hover = EMPTY
	for sprite in structures.values():
		if sprite not in _placed.values():
			sprite.queue_free()
	structures = _placed.duplicate()
	for cell in structures:
		structures[cell].position = _center(cell)
		structures[cell].show()
	units.reset()
	recall()
	refresh()


func _center(cell: Vector2i) -> Vector2:
	return ground.map_to_local(cell)


func recall() -> void:
	camera.zoom = _default_zoom
	camera.position = _default_view
	camera.force_update_scroll()


func refresh() -> void:
	for cell in structures.keys():
		if not game.buildings.has(cell):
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
		spr.position = _center(cell)
		objects.add_child(spr)
		structures[cell] = spr
	if selected != _ghost_kind:
		if _ghost:
			_ghost.queue_free()
			_ghost = null
		_ghost_kind = selected
		if selected != "":
			_ghost = BUILDINGS[selected].instantiate()
			_ghost.hide()
			cursor.add_child(_ghost)
	$Objects/Trees.set_corruption(game.corruption)
	markings.queue_redraw()
	cursor.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if game == null:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = event.pressed
		if not event.pressed:
			return
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var pos := get_global_mouse_position()
				var factor := 1.125 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.125
				camera.zoom = Vector2.ONE * clampf(camera.zoom.x * factor, 1.25, 4.0)
				camera.force_update_scroll()
				camera.position += pos - get_global_mouse_position()
			MOUSE_BUTTON_LEFT:
				var cell := ground.local_to_map(get_local_mouse_position())
				if selected.is_empty() and not game.buildings.has(cell):
					cell = _pick_building(cell)
				clicked.emit(cell)
	elif event is InputEventMouseMotion and dragging:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
			dragging = false
		else:
			camera.position -= event.relative / camera.zoom


func _pick_building(fallback: Vector2i) -> Vector2i:
	var cell := fallback
	var front := -INF
	for tile in structures:
		var spr: Sprite2D = structures[tile]
		if spr.position.y >= front and spr.is_pixel_opaque(spr.get_local_mouse_position()):
			front = spr.position.y
			cell = tile
	return cell


func _process(delta: float) -> void:
	if game == null:
		return
	var dx := int(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	var dy := int(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	camera.position += Vector2(dx, dy).normalized() * 550.0 * delta / camera.zoom
	var origin := _center(game.castle_cell)
	var offset := camera.position - origin
	camera.position = origin + offset.clamp(Vector2(-375, -197), Vector2(375, 195))
	var cell := ground.local_to_map(get_local_mouse_position())
	if get_viewport().gui_get_hovered_control() != null:
		cell = EMPTY
	if hover != cell:
		hover = cell
		cursor.queue_redraw()
	time += delta
	units.update_positions(game, structures, ground, fraction)
	effects.queue_redraw()


func _outline(layer: Node2D, cell: Vector2i, fill: Color, stroke: Color, width: float = 1) -> void:
	var p := PackedVector2Array()
	for point in DIAMOND:
		p.append(_center(cell) + point)
	layer.draw_colored_polygon(p, fill)
	layer.draw_polyline(p, stroke, width)


func _draw_markings() -> void:
	if game == null:
		return
	var center := _center(game.castle_cell)
	for stone in road:
		markings.draw_rect(Rect2(center + Vector2(stone.x, stone.y), Vector2(stone.z, 1.5)), Color("cfb370"))
	for y in game.rules.grid_size:
		for x in game.rules.grid_size:
			var cell := Vector2i(x, y)
			if not game.in_city(cell):
				continue
			if not selected.is_empty() and not game.buildings.has(cell):
				_outline(markings, cell, Color(1, 0.91, 0.42, 0.13), Color(1, 0.97, 0.7, 0.82))
			else:
				_outline(markings, cell, Color.TRANSPARENT, Color(0.2, 0.34, 0.13, 0.23))


func _draw_cursor() -> void:
	if _ghost:
		_ghost.hide()
	if hover == EMPTY or game == null or game.result != "":
		return
	if selected.is_empty():
		if game.in_city(hover):
			_outline(cursor, hover, Color(1, 0.96, 0.69, 0.09), Color(1, 0.98, 0.72, 0.66))
		return
	var ok := game.can_build(selected, hover).is_empty()
	var color := Color("fff4a8") if ok else Color("ff7767")
	_outline(cursor, hover, Color(color, 0.27), color, 1.5)
	_ghost.position = _center(hover)
	_ghost.modulate = Color(color, 0.76)
	_ghost.show()


func _draw_effects() -> void:
	if game == null:
		return
	var center := _center(game.castle_cell)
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
		effects.draw_circle(point, 7, Color(0.16, 0.06, 0.27, 0.72))
		effects.draw_arc(point, 7, 0, TAU, 16, Color("f78cff"), 1)
		var bar := point + Vector2(-7, -21)
		effects.draw_rect(Rect2(bar - Vector2.ONE, Vector2(16, 4)), Color("291838"))
		effects.draw_rect(Rect2(bar, Vector2(14.0 * unit.power / unit.initial, 2)), Color("ed7ee7"))
