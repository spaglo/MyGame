extends RefCounted

# Нежить предпочитает свободный проход, но при сплошной застройке
# пролезает между домами. Пустые клетки карты непроходимы для всех.
var units: Array[Dictionary] = []
var spawned := 0
var stopped := 0
var _routes := AStarGrid2D.new()
var _goal: Vector2i


func _init(layout, size: int) -> void:
	_goal = layout.castle
	_routes.region = Rect2i(0, 0, size, size)
	_routes.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_routes.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_routes.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_routes.update()
	for y in size:
		for x in size:
			var cell := Vector2i(x, y)
			if not layout.terrain.has(cell):
				_routes.set_point_solid(cell)
	for cell in layout.buildings:
		building_changed(cell, true)


func building_changed(cell: Vector2i, present: bool) -> void:
	_routes.set_point_weight_scale(cell, 6.0 if present else 1.0)


func spawn(origin: Vector2i, damage: int, curse: int) -> bool:
	var path := _routes.get_id_path(origin, _goal)
	if path.size() < 2:
		return false
	spawned += 1
	units.append({
		"id": spawned, "path": path, "step": 0, "power": damage + curse,
		"initial": damage + curse, "curse": curse, "warded": false,
	})
	return true


func advance(defense: int, ward: bool, ward_defense: int) -> int:
	var damage := 0
	for index in range(units.size() - 1, -1, -1):
		var unit := units[index]
		unit.step += 1
		var left: int = unit.path.size() - 1 - unit.step
		# Равномерно распределяем силу гарнизона по последним трём шагам.
		# На коротком маршруте число залпов сокращается.
		var volleys := mini(3, unit.path.size() - 1)
		if left >= volleys:
			continue
		if ward and not unit.warded:
			unit.power -= unit.curse + ward_defense
			unit.warded = true
		unit.power -= floori(float(defense * (left + 1)) / volleys) - floori(float(defense * left) / volleys)
		if unit.power <= 0:
			stopped += 1
			units.remove_at(index)
		elif left == 0:
			damage += unit.power
			units.remove_at(index)
	return damage


func nearest() -> int:
	var distance := -1
	for unit in units:
		var left: int = unit.path.size() - 1 - unit.step
		if distance < 0 or left < distance:
			distance = left
	return distance
