extends SceneTree

const Game = preload("res://sim/game.gd")
var checks := 0
var failures := 0


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		push_error(message)
		failures += 1


func advance(g: Game, count: int) -> void:
	for i in count:
		g.step()


func _initialize() -> void:
	# Базовый цикл без случайных вылазок нежити, происшествий и пополнений.
	# Варианты с этими событиями проверяются отдельно в forest_test.gd.
	var safe := Game.DEFAULT_RULES.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	safe.incident_chance = 0.0
	safe.discovery_chance = 0.0
	safe.buildings.barracks.death_chance = 0.0
	safe.population_limit = safe.population
	var g := Game.new(safe)
	check(g.food == 45 and g.wood == 65 and g.hp == 300 and g.available() == 6, "Старт")
	check(g.day == 1 and g.buildings[g.castle_cell] == "castle", "Замок")
	check(g.assign("farmer", 1) != "", "Нет здания")
	check(g.build("farm", g.castle_cell) != "" and g.build("farm", Vector2i.ZERO) != "", "Запрет строительства")
	var farm := Vector2i(9, 8)
	check(g.build("farm", farm) == "" and g.wood == 45 and g.food == 45, "Цена фермы")
	check(g.assign("farmer", 1) == "" and g.assign("farmer", 1) == "", "Фермеры")
	check(g.assign("farmer", 1) != "", "Лимит фермы")
	check(g.build("lodge", Vector2i(6, 8)) == "" and g.build("barracks", Vector2i(8, 10)) == "", "Застройка")
	check(g.wood == 0 and g.food == 30, "Цены")
	g.assign("lumberjack", 1)
	for i in 3:
		g.assign("warrior", 1)
	check(g.available() == 0 and g.assign("lumberjack", 1) != "", "Лимит жителей")
	advance(g, 5)
	check(g.day == 2 and is_equal_approx(g.food, 34) and is_equal_approx(g.wood, 13.75), "Добыча")
	check(g.scout("lumberjack") == "" and g.scout("warrior") != "", "Одна вылазка")
	var path: Array = g.expedition.path
	check(g.scout_time("warrior", path) < g.scout_time("lumberjack", path), "Скорость разведки")
	check(g.build("lodge", path[1]) != "" and not g.buildings.has(path[1]), "Маршрут защищён от застройки")
	check(g.on_duty("lumberjack") == 0 and g.assign("lumberjack", -1) != "", "Работник в лесу")
	check(g.demolish(Vector2i(6, 8)) != "" and g.income().y == 0.0, "Резерв должности")
	advance(g, g.expedition.eta)
	check(g.clues.size() == 1 and g.hypotheses().size() == 3 and g.counter() != "", "Неоднозначная улика")
	check(g.scout("warrior") == "" and farm not in g.expedition.path, "AStar обходит здания")
	advance(g, g.expedition.eta)
	check(g.hypotheses().size() == 2, "Отсев гипотез")
	g.scout("warrior")
	advance(g, g.expedition.eta)
	check(g.hypotheses() == ["Некромант"] and g.counter() == "", "Раскрытие угрозы")
	check(g.counter() != "" and g.undead.spawned > 0 and g.hp < 300, "Первая атака")
	check(g.repair() == "" and g.repair() != "", "Ремонт")
	check(g.demolish(farm) == "" and g.workers.farmer == 0 and g.available() == 2, "Освобождение рабочих")
	check(g.build("farm", farm) == "", "Перестройка")
	g.assign("farmer", 1)
	g.assign("farmer", 1)
	advance(g, 100)
	check(g.result == "win" and g.undead.stopped > 0 and g.tick == 60 and g.day == 12, "Дожить до конца")
	check(g.assign("farmer", -1) != "" and g.demolish(farm) != "", "Конец партии")
	var idle := Game.new(safe)
	advance(idle, 60)
	check(idle.result == "loss" and idle.population == 0, "Голод")
	var undefended := Game.new(safe)
	undefended.build("farm", farm)
	undefended.assign("farmer", 1)
	undefended.assign("farmer", 1)
	advance(undefended, 60)
	check(undefended.result == "loss" and undefended.hp == 0 and undefended.tick < 60, "Падение замка")
	var defense := Game.new(safe)
	defense.build("farm", farm)
	defense.build("barracks", Vector2i(6, 8))
	for i in 2:
		defense.assign("farmer", 1)
	for i in 3:
		defense.assign("warrior", 1)
	advance(defense, 7)
	check(defense.hp == 300 and defense.undead.spawned == 0, "Рост до порога")
	defense.step()
	check(defense.corruption.size() == 1 and defense.hp == 300 and defense.undead.spawned == 1, "Выход из леса")
	advance(defense, defense.undead.nearest() - 1)
	check(defense.hp == 300, "До подхода к замку урона нет")
	defense.step()
	check(defense.hp == 294, "Урон с учётом тумана и гарнизона")
	var siege := Game.new(safe)
	siege.tick = 59
	siege.hp = 1
	siege.undead.spawn(siege.castle_cell + Vector2i.UP, 25, 0)
	siege.step()
	check(siege.result == "loss" and siege.tick == 60, "Атака раньше победы на последнем такте")
	var trapped := Game.new(safe)
	trapped.wood = 150
	trapped.build("barracks", Vector2i(9, 8))
	trapped.assign("warrior", 1)
	for direction in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT]:
		trapped.build("farm", trapped.castle_cell + direction)
	var before := trapped.food
	check(trapped.scout("warrior") != "" and trapped.food == before, "Нет выхода, запас не списан")
	trapped.demolish(Vector2i(8, 7))
	check(trapped.scout("warrior") == "", "Проход снова открыт")
	var starved := Game.new(safe)
	starved.build("lodge", Vector2i(7, 8))
	starved.assign("lumberjack", 1)
	starved.population = 1
	starved.food = starved.rules.scout_food
	starved.scout("lumberjack")
	advance(starved, 5)
	check(starved.result == "loss" and starved.expedition.is_empty() and starved.available() == 0, "Голод во время вылазки")
	print("Simulation checks: %d, failures: %d" % [checks, failures])
	quit(int(failures > 0))
