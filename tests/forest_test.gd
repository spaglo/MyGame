extends SceneTree

const Game = preload("res://sim/game.gd")
const Director = preload("res://sim/director.gd")
const Peace = preload("res://sim/enemy_controller.gd")

var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func advance(g: Game, n: int) -> void:
	for i in n:
		g.step()


func town(enemy: Peace = Director.new()) -> Game:
	var rules := Game.DEFAULT_RULES.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	rules.incident_chance = 0.0
	rules.discovery_chance = 1.0
	rules.grace_ticks = 60
	rules.buildings.hunting_lodge.death_chance = 0.0
	rules.buildings.barracks.death_chance = 0.0
	return Game.new(rules, enemy, null, 77)


func _initialize() -> void:
	_trails()
	for role in ["warrior", "hunter"]:
		_death_and_retry(role)
	_incidents()
	_undead()
	_settlers()
	check(Game.DEFAULT_RULES.buildings.barracks.death_chance == 0.10, "Тесты не меняют исходный баланс")
	print("Forest checks: %d, failures: %d" % [checks, failures])
	quit(int(failures > 0))


func _trails() -> void:
	var g := town()
	var hut := Vector2i(9, 8)
	check(g.assign("hunter", 1) != "" and g.scout("hunter") != "", "Без домика охотник недоступен")
	check(g.build("hunting_lodge", hut) == "" and g.wood == 47 and g.food == 41 and g.slots("hunting_lodge") == 2, "Цена и вместимость")
	var path := g.scout_route()
	var base := g.scout_time("warrior", path)
	g.assign("hunter", 1)
	check(g.scout_time("hunter", path) < g.scout_time("warrior", path) and g.scout_time("warrior", path) < base, "Лесные тропы для всех")
	check(g.scout("hunter") == "" and g.food == 38, "Вылазка охотника")
	check(g.on_duty("hunter") == 0 and g.demolish(hut) != "" and g.assign("hunter", -1) != "", "Охотник в пути")
	advance(g, g.expedition.eta)
	check(g.on_duty("hunter") == 1 and g.clues.size() == 1 and g.demolish(hut) == "", "Охотник вернулся с уликой")
	check(g.scout_time("warrior", path) == base and g.available() == 6, "Тропы без охотника недоступны")


func _death_and_retry(role: String) -> void:
	var g := town()
	g.food = 120
	g.rules.population_limit = 5
	var kind: String = Game.SCOUTS[role]
	g.build(kind, Vector2i(9, 8))
	g.rules.buildings[kind].death_chance = 1.0
	g.assign(role, 1)
	g.scout(role)
	var target: Vector2i = g.expedition.path.back()
	advance(g, ceili(g.expedition.duration / 2.0) - 1)
	check(g.population == 6 and not g.expedition.is_empty(), "До точки нет риска • " + role)
	g.step()
	check(g.population == 5 and g.losses == 1 and g.workers[role] == 0 and g.available() == 5, "Гибель • " + role)
	check(g.expedition.is_empty() and g.investigation.reports.is_empty() and g.undead.spawned == 0, "Нет отчёта после гибели")
	g.rules.buildings[kind].death_chance = 0.0
	check(g.assign(role, 1) == "" and g.scout(role) == "" and g.expedition.path.back() == target, "Повтор того же участка")
	advance(g, g.expedition.eta)
	check(g.workers[role] == 1 and g.population == 5 and g.clues.size() == 1 and g.losses == 1, "Нулевой риск • " + role)
	g.population = 1
	g.rules.population_limit = 1
	g.rules.buildings[kind].death_chance = 1.0
	g.scout(role)
	advance(g, g.expedition.eta)
	check(g.result == "loss" and g.population == 0 and g.available() == 0, "Гибель последнего жителя • " + role)


func _incidents() -> void:
	var g := town()
	var peaceful := town(Peace.new())
	for model in [g, peaceful]:
		model.rules.incident_chance = 1.0
		model.rules.incidents.resize(1)
		model.food = 120
		model.build("hunting_lodge", Vector2i(9, 8))
		model.assign("hunter", 1)
		advance(model, 5)
	check(g.food == 86 and g.investigation.pending.title == g.rules.incidents[0].title, "Потеря шести единиц еды на рассвете")
	check(g.food == peaceful.food and peaceful.investigation.pending == g.investigation.pending, "Происшествие без Некроманта")
	var before := g.hypotheses()
	g.scout("hunter")
	advance(g, g.expedition.eta)
	check(g.clues.is_empty() and g.hypotheses() == before and not g.investigation.reports[0].verified, "Ложный след сохраняет версии")
	check(g.undead.spawned == 0, "Ложный след не тревожит нежить")
	advance(g, 10 - g.tick)
	check(not g.investigation.pending.is_empty(), "На следующем рассвете снова случилась беда")
	g.scout("hunter")
	advance(g, g.expedition.eta)
	check(g.clues.size() == 1 and g.investigation.reports.back().verified, "После ложного следа гарантирована настоящая зацепка")
	check(g.undead.spawned == 1, "Дополнительная нежить только от настоящей находки")
	g.rules.incidents[0].wood = 500
	g.rules.incidents[0].food = 500
	advance(g, 15 - g.tick)
	check(g.food == 0 and g.wood == 0, "Происшествие не уводит запасы в минус")


func _undead() -> void:
	var g := town()
	g.build("hunting_lodge", Vector2i(9, 8))
	g.assign("hunter", 1)
	g.scout("hunter")
	var origin: Vector2i = g.expedition.path.back()
	advance(g, ceili(g.expedition.duration / 2.0))
	var unit := g.undead.units.front() as Dictionary
	check(unit.path.front() == origin and unit.path.back() == g.castle_cell and unit.step == 0 and g.hp == 300, "Выход на участке находки")
	g.step()
	check(unit.step == 1 and g.hp == 300 and g.clues.size() == 1, "Разведчик вернулся раньше нежити")
	advance(g, g.undead.nearest())
	check(g.hp == 275 and g.undead.units.is_empty(), "Урон у ворот без защиты")
	g.rules.discovery_chance = 0.0
	g.scout("hunter")
	advance(g, g.expedition.eta)
	check(g.clues.size() == 2 and g.undead.spawned == 1, "Нулевая вероятность выхода")
	g.undead.spawn(origin, 25, 30)
	for i in 5:
		check(g.undead.advance(16, true, 10) == 0, "Оберег и два воина отражают атаку")
	check(g.undead.stopped == 1 and g.undead.nearest() == -1, "Защита остановила врага")


func _settlers() -> void:
	var g := town()
	g.build("farm", Vector2i(9, 8))
	g.assign("farmer", 1)
	g.assign("farmer", 1)
	advance(g, 9)
	check(g.next_arrival_day() == 3 and g.arrivals == 0, "День приёма ещё не наступил")
	g.step()
	check(g.population == 7 and g.available() == 5 and g.arrivals == 1 and g.food == 48, "Прибыл свободный житель за пять еды")
	check(g.alerts.size() == 1 and "Прибыл" in g.alerts[0], "Туман в день прибытия не скрывает весть о пополнении")
	advance(g, 10)
	check(g.arrivals == 1 and g.next_arrival_day() == 7, "Для роста нужно прокормить ещё одного")
	g.build("farm", Vector2i(7, 8))
	g.assign("farmer", 1)
	advance(g, 30)
	check(g.population == 9 and g.arrivals == 3 and g.next_arrival_day() == 0, "Вместимость города и конец приёма")
	var lost := town()
	lost.population = 5
	lost.food = 54
	advance(lost, 10)
	check(lost.arrivals == 0 and lost.food == 14, "Недостаточно запасов даже при потерях")
	lost.food = 55
	advance(lost, 10)
	check(lost.arrivals == 1 and lost.available() == 6 and lost.food == 10, "Восстановление населения при запасе и дефиците производства")
