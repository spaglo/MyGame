extends RefCounted

# На одном тайле ландшафта размещается 3 × 3 строительных клетки.
const DIV := 3
const STEP_X := Vector2(32, 16) / DIV
const STEP_Y := Vector2(-32, 16) / DIV
const CITY := 4
const SITES := ["Кладбище", "Старая деревня", "Глубокий лес", "Окрестности", "Город"]
const RISKS := ["Средний", "Средний", "Высокий", "Низкий", "Без боя"]
const FOCUS := ["Ритуалы и могилы", "Свидетели и пропажи", "Логово и запасы", "Следы у ворот", "Слухи и диверсии"]

var castle: Vector2i
var terrain: Dictionary[Vector2i, bool] = {}
var sites: Array[Vector2i] = []
var buildings: Dictionary[Vector2i, String] = {}


static func center(tile: Vector2i) -> Vector2i:
	return tile * DIV + Vector2i.ONE


static func tile_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / DIV), floori(float(cell.y) / DIV))


static func point(ground: TileMapLayer, cell: Vector2i) -> Vector2:
	var tile := tile_of(cell)
	var delta := cell - center(tile)
	return ground.map_to_local(tile) + STEP_X * delta.x + STEP_Y * delta.y


static func pick(ground: TileMapLayer, pos: Vector2) -> Vector2i:
	var tile := ground.local_to_map(pos)
	var v := pos - ground.map_to_local(tile)
	var x := v.x / STEP_X.x
	var y := v.y / STEP_X.y
	return center(tile) + Vector2i(floori((x + y + 1) * 0.5), floori((y - x + 1) * 0.5))


static func offset(size: int) -> Vector2:
	return (STEP_X + STEP_Y) * 0.5 if size % 2 == 0 else Vector2.ZERO


static func area(pivot: Vector2i, size: int) -> Rect2i:
	var start := pivot - Vector2i.ONE * floori((size - 1) / 2.0)
	return Rect2i(start, Vector2i.ONE * size)


static func cells(pivot: Vector2i, size: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var rect := area(pivot, size)
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			result.append(Vector2i(x, y))
	return result


func set_tile(tile: Vector2i, clearing: bool) -> void:
	for cell in cells(center(tile), DIV):
		terrain[cell] = clearing


func is_clearing(cell: Vector2i, rules: Resource) -> bool:
	return terrain.get(cell, false) and tile_of(cell).distance_squared_to(tile_of(castle)) <= rules.radius ** 2


static func default_map(rules: Resource):
	var layout = new()
	var coarse := floori(float(rules.grid_size) / DIV)
	var capital := Vector2i.ONE * floori(coarse * 0.5)
	layout.castle = center(capital)
	for y in coarse:
		for x in coarse:
			var tile := Vector2i(x, y)
			layout.set_tile(tile, tile.distance_squared_to(capital) <= rules.radius ** 2)
	for direction in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		layout.sites.append(center(capital + direction * int(rules.radius + 2)))
	return layout
