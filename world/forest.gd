extends Node2D

signal clicked(cell: Vector2i)
signal cancelled

const Game = preload("res://sim/game.gd")
const ATLAS = preload("res://art/terrain/atlas.png")
const BACKDROP := 9
const DIAMOND := [Vector2(0, -16), Vector2(32, 0), Vector2(0, 16), Vector2(-32, 0), Vector2(0, -16)]
const EMPTY := Vector2i(-200, -200)
const SPRITE_OFFSET := Vector2(-48, -86)

var game: Game
var selected := ""
var hover := EMPTY
var ground := TileMapLayer.new()
var objects := Node2D.new()
var camera := Camera2D.new()
var markings := Node2D.new()
var effects := Node2D.new()
var cursor := Node2D.new()
var structures := {}
var trees := {}
var motes: Array[Vector2] = []
var road: Array[Vector3] = []
var time := 0.0
var fraction := 0.0
var dragging := false
var raid_flash := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(64, 32)
	tiles.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tiles.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	var atlas := TileSetAtlasSource.new()
	atlas.texture = ATLAS
	atlas.texture_region_size = tiles.tile_size
	for i in 8:
		atlas.create_tile(Vector2i(i, 0))
	tiles.add_source(atlas, 0)
	ground.tile_set = tiles
	objects.y_sort_enabled = true
	for layer in [ground, markings, objects, effects, cursor, camera]:
		add_child(layer)
	markings.draw.connect(_draw_markings)
	effects.draw.connect(_draw_effects)
	cursor.draw.connect(_draw_cursor)


func setup(model: Game) -> void:
	game = model
	selected = ""
	time = 0.0
	raid_flash = 0.0
	hover = EMPTY
	structures.clear()
	trees.clear()
	ground.clear()
	road.clear()
	motes.clear()
	for child in objects.get_children():
		child.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7894
	var grid: int = game.rules.grid_size
	for y in range(-BACKDROP, grid + BACKDROP):
		for x in range(-BACKDROP, grid + BACKDROP):
			var cell := Vector2i(x, y)
			var city := game.in_city(cell)
			var variant := rng.randi_range(0, 3) + (0 if city else 4)
			ground.set_cell(cell, 0, Vector2i(variant, 0))
			if city:
				continue
			var distance := cell.distance_to(game.castle_cell)
			var choices := [0, 0, 1, 1, 2, 2, 2, 3, 4, 4, 5, 6]
			if distance < game.rules.radius + 1.1 and x + y > game.castle_cell.x + game.castle_cell.y:
				choices = [5, 7, 7]
			var index: int = choices[rng.randi_range(0, choices.size()-1)]
			var tree := Sprite2D.new()
			tree.texture = load("res://art/terrain/tree_%d.png" % index)
			tree.position = _center(cell) + Vector2(rng.randi_range(-5, 5), rng.randi_range(-3, 3))
			tree.offset = Vector2(0, -30)
			tree.flip_h = rng.randf() < 0.5
			var fog := smoothstep(3.3, 10.0, distance)
			tree.modulate = Color.WHITE.lerp(Color(0.35, 0.55, 0.65), fog) * rng.randf_range(0.91, 1.06)
			tree.modulate.a = 1.0
			objects.add_child(tree)
			trees[cell] = tree
	for i in 110:
		motes.append(Vector2(rng.randf_range(-310, 310), rng.randf_range(-186, 152)))
	for i in range(-5, 72):
		for j in 3:
			road.append(Vector3(sin(i * 0.08) * 7 + rng.randf_range(-7, 7), i, rng.randf_range(1, 4)))
	recall()
	refresh()


func _center(cell: Vector2i) -> Vector2:
	return ground.map_to_local(cell)


func recall() -> void:
	camera.zoom = Vector2.ONE * 2.6
	camera.position = _center(game.castle_cell) + Vector2(0, 16)
	camera.force_update_scroll()


func refresh() -> void:
	for cell in structures.keys():
		if not game.buildings.has(cell):
			structures[cell].queue_free()
			structures.erase(cell)
	for cell in game.buildings:
		if structures.has(cell):
			continue
		var spr := Sprite2D.new()
		spr.texture = load("res://art/buildings/%s.png" % game.buildings[cell])
		spr.position = _center(cell)
		spr.centered = false
		spr.offset = SPRITE_OFFSET
		objects.add_child(spr)
		structures[cell] = spr
	for cell in game.corruption:
		if trees.has(cell):
			trees[cell].modulate = Color(1.0, 0.54, 1.0)
	markings.queue_redraw()
	cursor.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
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
			MOUSE_BUTTON_RIGHT:
				cancelled.emit()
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
	raid_flash = maxf(0, raid_flash - delta)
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
	if hover == EMPTY or game.result != "" or game == null:
		return
	if selected.is_empty():
		if game.in_city(hover):
			_outline(cursor, hover, Color(1, 0.96, 0.69, 0.09), Color(1, 0.98, 0.72, 0.66))
		return
	var ok := game.can_build(selected, hover).is_empty()
	var color := Color("fff4a8") if ok else Color("ff7767")
	_outline(cursor, hover, Color(color, 0.27), color, 1.5)
	cursor.draw_texture(load("res://art/buildings/%s.png" % selected), _center(hover) + SPRITE_OFFSET, Color(color, 0.76))


func _unit(at: Vector2, role: String, phase: float) -> void:
	var outline := Color("242332")
	var coat := Color("c8402a") if role == "warrior" else Color("328599")
	var hat := Color("eab652") if role == "farmer" else Color("965031")
	if role == "warrior":
		hat = Color("99acbc")
	var pos := at.round()
	var stride := 1 if sin(phase) > 0 else 0
	effects.draw_rect(Rect2(pos + Vector2(-5, -1), Vector2(10, 2)), Color(0, 0, 0, 0.25))
	effects.draw_rect(Rect2(pos + Vector2(-3, -4), Vector2(2, 4 - stride)), outline)
	effects.draw_rect(Rect2(pos + Vector2(1, -4), Vector2(2, 3 + stride)), outline)
	pos.y -= stride
	effects.draw_rect(Rect2(pos + Vector2(-4, -10), Vector2(8, 7)), outline)
	effects.draw_rect(Rect2(pos + Vector2(-3, -8), Vector2(6, 4)), coat)
	effects.draw_rect(Rect2(pos + Vector2(-3, -13), Vector2(6, 5)), outline)
	effects.draw_rect(Rect2(pos + Vector2(-2, -11), Vector2(4, 3)), Color("ffcd85"))
	effects.draw_rect(Rect2(pos + Vector2(-2, -14), Vector2(4, 3)), hat)
	effects.draw_rect(Rect2(pos + Vector2(-4, -12), Vector2(8, 1)), hat)
	if role == "warrior":
		effects.draw_rect(Rect2(pos + Vector2(4, -11), Vector2(1, 7)), Color("e8ece8"))
		effects.draw_rect(Rect2(pos + Vector2(3, -6), Vector2(3, 1)), Color("fada83"))


func _draw_townsfolk() -> void:
	var assigned := {}
	for cell in game.buildings:
		var kind: String = game.buildings[cell]
		if kind == "castle":
			continue
		var spec: Resource = game.rules.buildings[kind]
		var remaining: int = game.on_duty(spec.role) - assigned.get(spec.role, 0)
		var count := mini(spec.slots, remaining)
		assigned[spec.role] = assigned.get(spec.role, 0) + count
		for i in count:
			var phase: float = (game.tick + fraction) * 2.0 + i * 2.2 + cell.x
			var x := roundf(18 * sin(phase))
			var here := _center(cell) + Vector2(x, 23 - absf(x)*0.45)
			_unit(here, spec.role, phase * 7)


func _draw_effects() -> void:
	if game == null:
		return
	_draw_townsfolk()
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
		var ratio: float = 1 - absf(1 - 2 * (e.duration - e.eta + fraction) / e.duration)
		var step := clampf(ratio * (route.size() - 1), 0, route.size() - 1)
		for i in range(1, route.size()):
			var start := _center(route[i - 1])
			var end := _center(route[i])
			effects.draw_dashed_line(start, end, Color("ffe198"), 1.5, 4.0)
		var here := _center(route[floori(step)]).lerp(_center(route[ceili(step)]), fmod(step, 1.0))
		effects.draw_arc(here, 7.0, 0, TAU, 16, Color("ffe198"), 1.5)
		_unit(here, e.role, (game.tick + fraction) * 16)
	if raid_flash > 0:
		var from := _center(game.last_raid.origin)
		var pulse := clampf(raid_flash, 0, 1)
		for j in 12:
			var here := from.lerp(center, 1 - pulse * (1 - 0.04*j))
			here += Vector2(sin(j * 7.0) * 15, cos(j * 7.0) * 9)
			effects.draw_circle(here, 4, Color(0.24, 0.10, 0.29, pulse))
			effects.draw_circle(here, 2, Color(1, 0.45, 0.32, pulse))
