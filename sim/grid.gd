extends RefCounted

const Layout = preload("res://sim/layout.gd")
const NONE := Vector2i(-200, -200)
const FORTS := ["wall", "gate"]
var rules: Resource
var layout: Layout
var buildings := {}
var occupied: Dictionary[Vector2i, Vector2i] = {}
var durability := {}
var paths := AStarGrid2D.new()
var city_cells: Array[Vector2i] = []


func _init(balance: Resource, map: Layout) -> void:
	rules = balance
	layout = map
	paths.region = Rect2i(0, 0, rules.grid_size, rules.grid_size)
	paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	paths.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	paths.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	paths.update()
	for y in rules.grid_size:
		for x in rules.grid_size:
			var cell := Vector2i(x, y)
			if not layout.terrain.has(cell):
				paths.set_point_solid(cell)
			elif not layout.terrain[cell]:
				paths.set_point_weight_scale(cell, rules.forest_cost)
			elif layout.is_clearing(cell, rules):
				city_cells.append(cell)
	put(layout.castle, "castle")
	for pivot in layout.buildings:
		put(pivot, layout.buildings[pivot])


func side(kind: String) -> int:
	return 3 if kind == "castle" else int(rules.buildings[kind].size)


func anchor(cell: Vector2i) -> Vector2i:
	return occupied.get(cell, NONE)


func kind_at(cell: Vector2i) -> String:
	return buildings.get(anchor(cell), "")


func footprint(pivot: Vector2i, kind: String) -> Array[Vector2i]:
	return Layout.cells(pivot, side(kind))


func check_space(pivot: Vector2i, kind: String, reserved: Array, moving: Array) -> String:
	for cell in footprint(pivot, kind):
		if not layout.is_clearing(cell, rules):
			return "Основание должно целиком помещаться на поляне."
		if cell in occupied and not (kind == "gate" and kind_at(cell) == "wall"):
			return "Часть участка занята."
		if cell in reserved:
			return "Здесь проходит разведчик. Дождитесь его возвращения."
		if cell in moving:
			return "На участке противник."
	return ""


func put(pivot: Vector2i, kind: String) -> void:
	buildings[pivot] = kind
	if kind in FORTS:
		durability[pivot] = rules.buildings[kind].durability
	for cell in footprint(pivot, kind):
		occupied[cell] = pivot
		paths.set_point_solid(cell, kind not in ["castle", "gate"])


func erase(pivot: Vector2i) -> void:
	for cell in footprint(pivot, buildings[pivot]):
		occupied.erase(cell)
		paths.set_point_solid(cell, false)
	buildings.erase(pivot)
	durability.erase(pivot)


func route(site: int) -> Array[Vector2i]:
	if site == Layout.CITY:
		# Внутренний опрос остаётся доступен и в полностью окружённом замке.
		return [layout.castle, layout.castle + Vector2i.RIGHT]
	if site < 0 or site >= layout.sites.size():
		return []
	return paths.get_id_path(layout.castle, layout.sites[site])


static func segment(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var d := b - a
	var step := Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
	var span := maxi(absi(d.x), absi(d.y))
	var block: Array[Vector2i] = []
	for n in range(span + 1):
		block.append(a + step * n)
	return block
