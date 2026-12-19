extends RefCounted

const Director = preload("res://sim/director.gd")
const Layout = preload("res://sim/layout.gd")
const EnemyController = preload("res://sim/enemy_controller.gd")
const Undead = preload("res://sim/undead.gd")
const Investigation = preload("res://sim/investigation.gd")
const DEFAULT_RULES = preload("res://data/building_balance.tres")
const KINDS := ["farm", "lodge", "barracks", "hunting_lodge"]
const SCOUTS := {"warrior": "barracks", "lumberjack": "lodge", "hunter": "hunting_lodge"}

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
var workers := {"farmer": 0, "lumberjack": 0, "warrior": 0, "hunter": 0}
var log: Array[String] = []
var journal: Array[String] = []
var alerts: Array[String] = []
var arrivals := 0
var losses := 0
var clues: Array[Dictionary] = []
var investigation := Investigation.new()
var expedition := {}
var corruption: Array[Vector2i] = []
var ward := false
var undead: Undead
var _patrol_index := 0
var _risk := RandomNumberGenerator.new()
var _ambush := RandomNumberGenerator.new()
var _power := 0.0
var _routes := AStarGrid2D.new()
var _targets: Array[Vector2i] = []


func _init(balance: Resource = DEFAULT_RULES, enemy: EnemyController = Director.new(), board: Layout = null, match_seed: int = -1) -> void:
	rules = balance
	controller = enemy
	layout = board if board != null else Layout.default_map(rules)
	undead = Undead.new(layout, rules.grid_size)
	if match_seed < 0:
		match_seed = randi()
	investigation.rng.seed = match_seed
	_risk.seed = match_seed ^ 0x5D11
	_ambush.seed = match_seed ^ 0x76C3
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
	var free := population
	for count in workers.values():
		free -= count
	return free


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
	undead.building_changed(cell, true)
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
	undead.building_changed(cell, false)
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
	var trails := role == "hunter" or on_duty("hunter") > 0
	for cell in path.slice(1):
		if trails and not layout.terrain[cell]:
			length += minf(rules.trail_cost, rules.forest_cost)
		else:
			length += _routes.get_point_weight_scale(cell)
	var spec: Resource = rules.buildings[SCOUTS[role]]
	return maxi(2, ceili(2 * length / spec.scouting))


func scout_route() -> Array[Vector2i]:
	var target := _targets[clues.size() % _targets.size()]
	return _routes.get_id_path(castle_cell, target)


func scout(role: String) -> String:
	if result != "" or not expedition.is_empty():
		return "Дождитесь возвращения разведчика."
	if clues.size() >= rules.clues.size():
		return "Все следы изучены."
	if not SCOUTS.has(role) or on_duty(role) < 1:
		return "Сначала назначьте жителя на эту должность."
	if food < rules.scout_food:
		return "Не хватает еды для вылазки."
	var path := scout_route()
	if path.is_empty():
		return "Все выходы из замка застроены. Освободите проход."
	var duration := scout_time(role, path)
	food -= rules.scout_food
	expedition = {
		"role": role, "path": path, "eta": duration, "duration": duration,
		"trace": investigation.next_trace(), "reached": false,
	}
	_note("Разведчик ушёл в лес.")
	return ""


func _advance_scout() -> void:
	if expedition.is_empty():
		return
	expedition.eta -= 1
	var role: String = expedition.role
	var spec: Resource = rules.buildings[SCOUTS[role]]
	if not expedition.reached and expedition.eta * 2 <= expedition.duration:
		expedition.reached = true
		if _risk.randf() < spec.death_chance:
			workers[role] -= 1
			population -= 1
			losses += 1
			expedition.clear()
			_note("%s погиб в лесу. Участок можно проверить снова." % spec.scout_name, true)
			return
		if expedition.trace.is_empty() and controller.reacts_to_discovery() and _ambush.randf() < rules.discovery_chance:
			_spawn_enemy(expedition.path.back(), true)
	if expedition.eta > 0:
		return
	var report: Dictionary = expedition.trace
	var real := report.is_empty()
	if real:
		report = rules.clues[clues.size()].duplicate(true)
		clues.append(report)
	report.tick = tick
	report.cell = expedition.path.back()
	report.source = spec.scout_name
	investigation.record(report, real)
	expedition.clear()
	_note(("Новая улика • " if real else "Ложный след • ") + report.title, true)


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
			_spawn_enemy(_targets[_patrol_index % _targets.size()], false)
			_patrol_index += 1


func _spawn_enemy(origin: Vector2i, ambush: bool) -> void:
	if undead.spawn(origin, rules.group_damage, corruption.size() * rules.corruption_damage):
		_note("Разведчик потревожил нежить!" if ambush else "Из леса вышла нежить.", ambush)


func _advance_enemies() -> void:
	var defense: int = on_duty("warrior") * rules.buildings.barracks.defense
	var stopped := undead.stopped
	var damage := undead.advance(defense, ward, rules.ward_defense)
	if damage > 0:
		hp = maxi(0, hp - damage)
		_note("Нежить у ворот! Замок потерял %d прочности." % damage)
	elif undead.stopped > stopped:
		_note("Стража остановила нежить.")


func next_arrival_day() -> int:
	var period: int = rules.arrival_days * rules.ticks_per_day
	var next: int = tick - tick % period + period
	return 1 + floori(float(next) / rules.ticks_per_day) if next < rules.days * rules.ticks_per_day else 0


func arrival_blocker() -> String:
	if population >= rules.population_limit:
		return "Нет свободного жилья"
	if hunger:
		return "В городе голод"
	var required := maxi(rules.arrival_reserve, rules.arrival_food)
	if food < required:
		return "Не хватает еды"
	if population >= rules.population and income().x + 0.0001 < rules.ration:
		return "Нужно больше фермеров"
	return ""


func _dawn() -> void:
	if tick % rules.ticks_per_day != 0 or tick >= rules.days * rules.ticks_per_day:
		return
	if (day - 1) % rules.arrival_days == 0 and arrival_blocker().is_empty():
		food -= rules.arrival_food
		population += 1
		arrivals += 1
		_note("Прибыл свободный житель. На обустройство ушло %d еды." % rules.arrival_food, true)
	var event := investigation.incident(rules)
	if event.is_empty():
		return
	var lost_food := minf(food, event.food)
	var lost_wood := minf(wood, event.wood)
	food -= lost_food
	wood -= lost_wood
	_note("%s. Потери • %s еды, %s дерева." % [event.title, str(lost_food), str(lost_wood)], true)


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
		for role in ["warrior", "hunter", "lumberjack", "farmer"]:
			if on_duty(role) > 0:
				workers[role] -= 1
				break
		if available() == 0:
			workers[expedition.role] -= 1
			expedition.clear()
	population -= 1
	losses += 1
	_note("Голод унёс жизнь жителя.", true)


func step() -> void:
	if result != "":
		return
	alerts.clear()
	tick += 1
	_feed()
	_advance_enemies()
	_advance_scout()
	if hp > 0 and population > 0:
		_dawn()
		if tick < rules.days * rules.ticks_per_day:
			for command in controller.commands(tick, _power, rules):
				_enemy_command(command)
	if hp <= 0 or population <= 0:
		result = "loss"
		_note("Замок пал." if hp == 0 else "В городе не осталось жителей.")
	elif tick >= rules.days * rules.ticks_per_day:
		result = "win"
		_note("Город выстоял!")


func _note(message: String, important := false) -> void:
	# В один такт могут совпасть отчёт, приём поселенца, происшествие и туман.
	if important:
		alerts.append(message)
	log.push_front(message)
	journal.push_front("День %d   ·   %s" % [day, message])
	if log.size() > 30:
		log.pop_back()
		journal.pop_back()
