extends RefCounted

# Общий маршрут для наземных отрядов. За такт враг проходит до трёх
# строительных клеток. Каждый пересечённый участок проверяется на преграды.
const Layout = preload("res://sim/layout.gd")
const Grid = preload("res://sim/grid.gd")
var units: Array[Dictionary] = []
var spawned := 0
var stopped := 0
var resolved: Array[Dictionary] = []
var broken: Array[Vector2i] = []
var impacts: Array[Dictionary] = []
var _routes := AStarGrid2D.new()
var _goal: Vector2i


func _init(layout: Layout, size: int) -> void:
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


func building_changed(cells: Array[Vector2i], kind: String) -> void:
	var weight := 1.0
	if not kind.is_empty() and kind != "castle":
		weight = 7.0 if kind == "gate" else 14.0
	for cell in cells:
		_routes.set_point_weight_scale(cell, weight)
	for unit in units:
		var here: Vector2i = unit.path[unit.step]
		var updated := _routes.get_id_path(here, _goal)
		if updated.size() > 1:
			unit.path = updated
			unit.step = 0


func travel_time(origin: Vector2i) -> int:
	return maxi(0, ceili((_routes.get_id_path(origin, _goal).size() - 1) / float(Layout.DIV)))


func spawn(origin: Vector2i, damage: int, curse: int, extras: Dictionary = {}) -> bool:
	var path := _routes.get_id_path(origin, _goal)
	if path.size() < 2:
		return false
	var initial: int = damage + curse + extras.get("ram", 0) + extras.get("ritual", 0)
	var barrier: int = extras.get("barrier", 0)
	var loss := mini(initial - barrier, extras.get("counter", 0))
	spawned += 1
	units.append({
		"id":spawned, "kind":extras.get("kind", "undead"), "path":path, "step":0,
		"power":initial - barrier - loss, "initial":initial, "base":damage, "curse":curse,
		"warded":false, "ram":extras.get("ram", 0), "ritual":extras.get("ritual", 0),
		"barrier":barrier, "ward":0, "counter":loss, "guard":0, "wall":0, "tower":0,
		"fired":{}, "offset":extras.get("offset", Vector2.ZERO), "volleys":0, "rounds":0,
	})
	return true


func _hit(unit: Dictionary, category: String, force: int) -> int:
	var absorbed := mini(force, unit.power)
	unit[category] += absorbed
	unit.power -= absorbed
	return absorbed


func _move(unit: Dictionary, rules: Resource, grid: Grid, towers: Array, shot: int) -> void:
	for i in Layout.DIV:
		if unit.power <= 0 or unit.step + 1 >= unit.path.size():
			break
		unit.step += 1
		var cell: Vector2i = unit.path[unit.step]
		for tower: Vector2i in towers:
			var center := Vector2(tower) + Vector2(0.5, 0.5)
			if unit.power > 0 and not unit.fired.has(tower) and Vector2(cell).distance_squared_to(center) <= rules.tower_range ** 2:
				unit.fired[tower] = true
				var hit := _hit(unit, "tower", shot)
				impacts.append({"source":tower,"cell":cell,"amount":hit,"offset":unit.offset})
		if unit.power > 0 and grid.durability.get(cell, 0) > 0:
			var hit := _hit(unit, "wall", grid.durability[cell])
			grid.durability[cell] -= hit
			impacts.append({"source":cell,"cell":cell,"amount":hit,"offset":Vector2.ZERO})
			if grid.durability[cell] == 0:
				broken.append(cell)


func advance(defense: int, ward: bool, rules: Resource, grid: Grid, towers: Array, shot: int) -> void:
	resolved.clear()
	broken.clear()
	impacts.clear()
	# Одновременный натиск распыляет огонь гарнизона. Считаем давление
	# один раз на такт, чтобы результат не зависел от порядка отрядов.
	var swarm := 0
	for attacker in units:
		if attacker.kind == "beetle" and attacker.path.size() - 1 - attacker.step <= 3 * Layout.DIV:
			swarm += 1
	var crowded := roundi(defense * (1.0 / (1.0 + 0.045 * maxi(0, swarm - 1))))
	for index in range(units.size() - 1, -1, -1):
		var unit := units[index]
		_move(unit, rules, grid, towers, shot)
		var left := ceili((unit.path.size() - 1 - unit.step) / float(Layout.DIV))
		if left < 3 and unit.power > 0:
			if ward and unit.kind == "undead" and not unit.warded:
				var fog := mini(unit.curse, floori(float(unit.curse) * rules.ward_per_fog / maxi(1, rules.corruption_damage)))
				_hit(unit, "ward", fog + unit.ritual + rules.ward_defense)
				unit.warded = true
			# Перестройка пути после новой стены не даёт гарнизону лишних залпов.
			if not unit.rounds:
				unit.rounds = left + 1
			if unit.volleys < unit.rounds:
				var shots: int = unit.rounds
				var remain: int = shots - unit.volleys - 1
				var strength := crowded if unit.kind == "beetle" else defense
				var volley := floori(float(strength * (remain + 1)) / shots) - floori(float(strength * remain) / shots)
				_hit(unit, "guard", volley)
				unit.volleys += 1
		if unit.power <= 0:
			stopped += 1
		elif left > 0:
			continue
		resolved.append(unit)
		units.remove_at(index)


func nearest() -> int:
	var distance := -1
	for unit in units:
		var left := ceili((unit.path.size() - 1 - unit.step) / float(Layout.DIV))
		if distance < 0 or left < distance:
			distance = left
	return distance
