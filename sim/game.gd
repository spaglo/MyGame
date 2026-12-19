extends RefCounted

const Director = preload("res://sim/director.gd")
const Layout = preload("res://sim/layout.gd")
const EnemyController = preload("res://sim/enemy_controller.gd")
const DEFAULT_RULES = preload("res://data/building_balance.tres")
const KINDS := ["farm", "lodge", "barracks"]

var rules: Resource
var controller: EnemyController
var layout: Layout
var tick := 0
var day: int:
	get: return mini(1 + floori(float(tick) / rules.ticks_per_day), rules.days)
var food: float
var wood: float
var population: int
var hp: int
var hunger := 0
var result := ""
var last_repair_day := 0
var castle_cell: Vector2i
var buildings := {}
var workers := {"farmer": 0, "lumberjack": 0, "warrior": 0}
var log: Array[String] = []
var clues: Array[Dictionary] = []
var expedition := {}
var corruption: Array[Vector2i] = []
var ward := false
var raids := 0
var last_raid := {}
var _power := 0.0
var _routes := AStarGrid2D.new()
var _targets: Array[Vector2i] = []


func _init(balance: Resource = DEFAULT_RULES, enemy: EnemyController = Director.new(), board: Layout = null) -> void:
	rules = balance
	controller = enemy
	layout = board if board != null else Layout.default_map(rules)
	food = rules.starting_food
	wood = rules.starting_wood
	population = rules.population
	hp = rules.castle_hp
	castle_cell = layout.castle
	buildings[castle_cell] = "castle"
	_routes.region = Rect2i(Vector2i.ZERO, Vector2i.ONE * rules.grid_size)
	_routes.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_routes.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_routes.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_routes.update()
	for y in rules.grid_size:
		for x in rules.grid_size:
			var cell := Vector2i(x, y)
			if not layout.terrain.has(cell):
				_routes.set_point_solid(cell)
			elif not layout.terrain[cell]:
				_routes.set_point_weight_scale(cell, rules.forest_cost)
	for cell in layout.buildings:
		buildings[cell] = layout.buildings[cell]
		_routes.set_point_solid(cell)
	_targets.assign(layout.sites)
	_note("Продержитесь %d дней. Начните с фермы." % rules.days)


func in_city(cell: Vector2i) -> bool:
	return _routes.is_in_boundsv(cell) and layout.is_clearing(cell, rules)


func slots(kind: String) -> int:
	return buildings.values().count(kind) * rules.buildings[kind].slots


func available() -> int:
	return population - workers.farmer - workers.lumberjack - workers.warrior


func on_duty(role: String) -> int:
	return workers[role] - int(expedition.get("role") == role)


func income() -> Vector2:
	var provisions: float = on_duty("farmer") * rules.buildings.farm.yield_food
	var timber: float = on_duty("lumberjack") * rules.buildings.lodge.yield_wood * rules.timber_bonus
	# Сбор валежника оставляет возможность восстановить лесозаготовку.
	if slots("lodge") == 0 and wood < maxi(rules.buildings.farm.wood, rules.buildings.lodge.wood):
		timber += available() * rules.salvage_rate
	return Vector2(provisions - population * rules.ration, timber)


func can_build(kind: String, cell: Vector2i) -> String:
	if result != "" or kind not in KINDS:
		return "Строительство недоступно."
	if not in_city(cell):
		return "Выберите клетку на поляне."
	if buildings.has(cell):
		return "Эта клетка занята."
	if cell in expedition.get("path", []):
		return "Здесь проходит разведчик. Дождитесь его возвращения."
	var spec: Resource = rules.buildings[kind]
	if wood < spec.wood:
		return "Не хватает дерева."
	if food < spec.food:
		return "Не хватает еды."
	return ""


func build(kind: String, cell: Vector2i) -> String:
	var error := can_build(kind, cell)
	if not error.is_empty():
		return error
	var spec: Resource = rules.buildings[kind]
	wood -= spec.wood
	food -= spec.food
	buildings[cell] = kind
	_routes.set_point_solid(cell)
	_note("Готово • %s. Назначьте работников." % spec.title)
	return ""


func demolish(cell: Vector2i) -> String:
	if result != "" or not buildings.has(cell) or cell == castle_cell:
		return "Разбор недоступен."
	var kind: String = buildings[cell]
	var spec: Resource = rules.buildings[kind]
	if expedition.get("role") == spec.role and slots(kind) == spec.slots:
		return "Дождитесь возвращения разведчика."
	buildings.erase(cell)
	_routes.set_point_solid(cell, false)
	workers[spec.role] = mini(workers[spec.role], slots(kind))
	wood += floori(spec.wood * 0.5)
	_note("Здание разобрано. Возвращена половина дерева.")
	return ""


func assign(role: String, delta: int) -> String:
	if result != "" or not workers.has(role) or absi(delta) != 1:
		return "Назначение недоступно."
	if delta < 0 and on_duty(role) <= 0:
		return "Нет работников в городе."
	if delta > 0:
		if available() == 0:
			return "Свободных жителей нет."
		for kind in KINDS:
			var spec: Resource = rules.buildings[kind]
			if spec.role == role and workers[role] >= slots(kind):
				return "Нет мест. Нужна постройка «%s»." % spec.title
	workers[role] += delta
	return ""


func hypotheses() -> Array:
	var remaining := Array(rules.hypotheses)
	for clue in clues:
		remaining = remaining.filter(func(name): return name in clue.candidates)
	return remaining


func scout_time(role: String, path: Array) -> int:
	var length := 0.0
	for cell in path.slice(1):
		length += _routes.get_point_weight_scale(cell)
	var spec: Resource = rules.buildings.barracks if role == "warrior" else rules.buildings.lodge
	return ceili(2 * length / spec.scouting)


func scout(role: String) -> String:
	if result != "" or not expedition.is_empty():
		return "Дождитесь возвращения разведчика."
	if clues.size() >= rules.clues.size():
		return "Все следы изучены."
	if role not in ["warrior", "lumberjack"] or on_duty(role) < 1:
		return "Сначала назначьте жителя на эту должность."
	if food < rules.scout_food:
		return "Не хватает еды для вылазки."
	var target := _targets[clues.size() % _targets.size()]
	var path := _routes.get_id_path(castle_cell, target)
	if path.is_empty():
		return "Все выходы из замка застроены. Освободите проход."
	var duration := scout_time(role, path)
	food -= rules.scout_food
	expedition = {"role": role, "path": path, "eta": duration, "duration": duration}
	_note("Разведчик ушёл в лес.")
	return ""


func _return_scout() -> void:
	var clue: Dictionary = rules.clues[clues.size()].duplicate(true)
	clue.tick = tick
	clue.cell = expedition.path.back()
	clue.source = "Воин" if expedition.role == "warrior" else "Лесоруб"
	clues.append(clue)
	expedition.clear()
	_note("Новая улика • " + clue.title)


func repair() -> String:
	if result != "" or hp >= rules.castle_hp:
		return "Замок цел."
	if day == last_repair_day:
		return "Следующий ремонт возможен завтра."
	if wood < rules.repair_cost:
		return "Не хватает дерева для ремонта."
	wood -= rules.repair_cost
	hp = mini(rules.castle_hp, hp + rules.repair_hp)
	last_repair_day = day
	_note("Стены замка отремонтированы.")
	return ""


func counter() -> String:
	if result != "" or ward:
		return "Оберег уже установлен."
	if hypotheses().size() != 1:
		return "Соберите улики и определите угрозу."
	if on_duty("warrior") < 1:
		return "Нужен воин в городе."
	if wood < rules.ward_wood:
		return "Не хватает дерева для оберега."
	wood -= rules.ward_wood
	ward = true
	_note("Оберег защищает город от нежити.")
	return ""


func _enemy_command(action: String) -> void:
	match action:
		"raise":
			_power += rules.growth * rules.cover
		"defile":
			var cell := _targets[corruption.size() % _targets.size()]
			if corruption.size() >= _targets.size():
				cell += (castle_cell - cell).sign()
			if cell not in corruption:
				corruption.append(cell)
				_note("Туман у опушки усиливает набеги." if not ward else "Туман у опушки. Оберег держится.")
		"raid":
			if _power < rules.raid_threshold:
				return
			_power -= rules.raid_threshold
			var groups: int = rules.initial_groups + raids * rules.reinforcement
			var defense: int = on_duty("warrior") * rules.buildings.barracks.defense
			if ward:
				defense += rules.ward_defense
			var curse: int = 0 if ward else corruption.size() * rules.corruption_damage
			var damage := maxi(0, rules.group_damage + curse - defense) * groups
			hp = maxi(0, hp - damage)
			last_raid = {"tick": tick, "damage": damage, "origin": _targets[raids % _targets.size()]}
			raids += 1
			_note("Замок потерял %d прочности. Нажмите на него для ремонта." % damage if damage else "Набег отбит без потерь!")


func _feed() -> void:
	var change := income()
	food = snappedf(food + change.x, 0.01)
	wood = snappedf(wood + change.y, 0.01)
	if food >= 0:
		hunger = 0
		return
	food = 0
	hunger += 1
	if hunger < rules.hunger_grace:
		_note("Голод! Поставьте фермеров на работу.")
		return
	hunger = 0
	if available() == 0:
		for role in ["warrior", "lumberjack", "farmer"]:
			if on_duty(role) > 0:
				workers[role] -= 1
				break
		if available() == 0:
			workers[expedition.role] -= 1
			expedition.clear()
	population -= 1
	_note("Голод унёс жизнь жителя.")


func step() -> void:
	if result != "":
		return
	tick += 1
	_feed()
	if not expedition.is_empty():
		expedition.eta -= 1
		if expedition.eta == 0:
			_return_scout()
	for command in controller.commands(tick, _power, rules):
		_enemy_command(command)
	if hp <= 0 or population <= 0:
		result = "loss"
		_note("Замок пал." if hp == 0 else "В городе не осталось жителей.")
	elif tick >= rules.days * rules.ticks_per_day:
		result = "win"
		_note("Город выстоял!")


func _note(message: String) -> void:
	log.push_front(message)
	if log.size() > 30:
		log.pop_back()
