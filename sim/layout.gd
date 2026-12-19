extends RefCounted

# Снимок расстановки. Здесь нет ссылок на узлы сцены и графические ресурсы.
var castle: Vector2i
var terrain: Dictionary[Vector2i, bool] = {} # true — поляна, false — лес, пропуск — нет пути.
var sites: Array[Vector2i] = []
var buildings: Dictionary[Vector2i, String] = {}


func is_clearing(cell: Vector2i, rules: Resource) -> bool:
	return terrain.get(cell, false) and cell.distance_squared_to(castle) <= rules.radius ** 2


# Сценарий по умолчанию для тестов без рендера.
static func default_map(rules: Resource):
	var layout = new()
	layout.castle = Vector2i.ONE * floori(rules.grid_size * 0.5)
	for y in rules.grid_size:
		for x in rules.grid_size:
			var cell := Vector2i(x, y)
			layout.terrain[cell] = cell.distance_squared_to(layout.castle) <= rules.radius ** 2
	for direction in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		layout.sites.append(layout.castle + direction * int(rules.radius + 2))
	return layout
