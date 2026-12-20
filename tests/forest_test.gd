extends "res://tests/suite.gd"


func _initialize() -> void:
	_routes()
	_mortality()
	_people()
	_reports()
	_expert()
	_decoys()
	_admissions()
	_forest()
	check(Game.DEFAULT_RULES.buildings.hunting_lodge.death_chance == 0.04, "Оригинальные настройки в порядке")
	done("Scout")


func _routes() -> void:
	var g := town("swarm")
	check(g.grid.route(5).is_empty() and g.dispatch(7,-1) != "" and g.dispatch(9,0) != "", "Проверка координат и участника")
	var times := []
	for site in 5:
		var path := g.scout_route(site)
		check(path.size() > 0 and path.front() == g.castle_cell, "Старт " + str(site))
		if site != Layout.CITY:
			check(path.back() == g.layout.sites[site], "Выбранное место " + str(site))
			for cell in path:
				check(g.grid.kind_at(cell) in ["","castle","gate"], "Маршрут обходит весь дом")
			times.append(g.scout_time("warrior",path))
	var p := g.people.pick("hunter")
	var profile := g.scout_profile(p.id, 3, false)
	var stock := g.food
	check(g.dispatch(p.id, 3) == "" and g.dispatch(1, 0) != "" and g.food == stock - profile.food, "Единственная вылазка")
	check(g.on_duty("hunter") == 0 and not p.ready() and g.assign_person(p.id,"") != "", "Резерв должности")
	check(g.demolish(plot(g,"hunting_lodge")) != "", "Нельзя лишить разведчика поста")
	check(g.scout_time("warrior", g.grid.route(0)) > times[0], "Охотник в городе ускоряет проводку")
	advance(g, profile.duration - 1)
	check(g.expedition.reached and g.investigation.reports.is_empty(), "До возврата улик нет")
	g.step()
	check(p.ready() and p.trips == 1 and g.investigation.reports[0].site == 3, "Работник вернулся на свой пост")
	stock = g.food
	var total := g.income().x
	var expected := g.scout_profile(1,Layout.CITY,false)
	check(g.dispatch(1, Layout.CITY) == "" and g.expedition.risk == 0 and g.food == stock and g.on_duty("farmer") == 2, "Опрос стоит только рабочего времени")
	check(is_equal_approx(expected.missed.food, (total - g.income().x) * expected.duration), "Простой по текущей ставке")
	advance(g, g.expedition.eta)
	check(g.investigation.reports[1].site == Layout.CITY and g.on_duty("farmer") == 3, "Внутренний отчёт")
	invariant(g,"география")


func _mortality() -> void:
	for role in ["warrior", "hunter"]:
		var g := town("swarm")
		var worker := g.people.pick(role)
		g.rules.buildings[Game.POSTS[role]].death_chance = 1.0
		check(g.dispatch(worker.id,0) == "", "Выход под угрозой")
		advance(g, ceili(g.expedition.duration*0.5)-1)
		check(g.losses == 0, "Риск при достижении цели")
		g.step()
		check(g.expedition.is_empty() and g.losses == 1 and not g.people.person(worker.id), "Гибель " + role)
		check(g.investigation.reports.is_empty(), "Гибель без улики")
		search(g,0,"lumberjack")
		check(g.investigation.reports.size() == 1, "Повтор того же участка")
		invariant(g, "гибель")
	var last := town("swarm", 0, false)
	last.build("hunting_lodge",plot(last,"hunting_lodge"))
	last.assign("hunter",1)
	while last.population > 1:
		last._lose(last.people.roster.back(), "подготовка")
	last.food = 3
	last.rules.hunger_grace = 1
	check(last.dispatch(1,2) == "", "Последний разведчик")
	last.step()
	check(last.result == "loss" and last.population == 0 and last.expedition.is_empty(), "Последний разведчик умер от голода")


func _people() -> void:
	var g := town("swarm")
	g.rules.buildings.hunting_lodge.death_chance = 0.04
	check(g.set_pair(8,4) == "", "Охотник и лесоруб")
	var solo := g.scout_profile(8,2,false)
	var pair := g.scout_profile(8,2,true)
	check(pair.missed.posts.has("hunter") and pair.missed.wood > 0 and g.scout_profile(5,2,false).missed.guard==8, "Расход труда обоих и сила воина")
	check(is_equal_approx(pair.risk*2,solo.risk) and pair.food == 2 * solo.food and pair.skills.size() == 2, "Пара делит риск, ест вдвое больше и видит две детали")
	g.rules.buildings.hunting_lodge.death_chance = 0
	check(g.dispatch(8,2,true) == "" and g.set_pair(4,3) != "", "Оба в пути, пару не распустить")
	check(g.on_duty("hunter") == 0 and g.on_duty("lumberjack") == 0 and g.income().y == 0, "Потеря рабочего времени")
	invariant(g, "экспедиция")
	advance(g,g.expedition.duration)
	var head := g.investigation.reports[0]
	check(head.observations.size() == 2 and head.label == "", "Два специалиста, одна улика без ответа")
	check(g.people.person(8).trips == 1 and g.people.person(4).trips == 1, "Опыт у обоих")
	g.dispatch(8,3,true)
	g._lose(g.people.person(4),"проверка")
	check(g.people.person(8).friend == 0 and g.expedition.is_empty() and g.on_duty("hunter") == 1, "Напарник вернулся после потери")
	invariant(g,"пара")


func _reports() -> void:
	for id in Plan.IDS:
		var g := town(id)
		var book := g.investigation
		var true_name := g.controller.identity()
		var false_name := "Культ" if true_name != "Культ" else "Рой"
		check(g.counter() != "" and g.set_hypothesis(true_name) != "" and g.warning().is_empty(), "На старте скрыто " + id)
		search(g, Layout.CITY, "farmer")
		check(book.reports.size() == 1 and book.reports[0].label == "" and book.hypothesis == "" and g.prepared == "", "Пустая метка " + id)
		check(g.debrief(0) == "" and g.warning().is_empty() and g.debrief(0,true) == "", "Скрытый ответ " + id)
		check(g.tag_report(99,true_name) != "" and g.tag_report(0,"нет") != "", "Проверка отметок")
		check(g.tag_report(0,"Сомнение") == "" and g.set_hypothesis("Сомнение") != "", "Сомнение не даёт защиты")
		check(g.tag_report(0,"") == "" and book.reports[0].label == "", "Снять отметку")
		check(g.tag_report(0,false_name) == "" and book.hypothesis == "" and g.counter() != "", "Метка отдельно от принятия")
		check(g.set_hypothesis(false_name) == "" and g.prepared.is_empty(), "План отдельно от оплаты")
		g.wood = 99
		check(g.counter() == "" and g.prepared == false_name and g.wood == 75 and g.counter() != "", "Оплачивается даже ошибка, ровно один раз")
		guess(g,true_name)
		check(g.protection_price() == 12 and g.counter() == "" and g.wood == 63, "Цена смены защиты")
		check(g.prepared == true_name and book.count(false_name) == 0 and not g.warning().is_empty(), "Рабочую версию можно пересмотреть")
		check(g.set_hypothesis("") == "" and g.prepared == true_name, "Готовая защита отделена от версии")
		advance(g, g.end_tick)
		check(g.debrief(0) == true_name and book.results().right == 1 and g.tag_report(0,false_name) != "", "Итоговый разбор " + id)


func _expert() -> void:
	var g := town("swarm")
	search(g,2,"warrior")
	var clue := g.investigation.reports[0]
	check(clue.detail == "" and g.resin == 1, "Не специалист и редкая находка")
	guess(g, "Ведьма")
	search(g,2,"hunter")
	var hunter: String = clue.detail
	check(hunter != "" and clue.label == "Ведьма" and clue.visits == 2 and g.resin == 1, "Уточнение сохраняет заметку и не дублирует добычу")
	search(g,2,"lumberjack")
	check(clue.detail != hunter and clue.observations.size() == 2 and clue.visits == 3 and g.investigation.reports.size() == 1, "Новый специалист даёт другую деталь")
	var cell := g.castle_cell + Vector2i(3,3)
	g.build("wall",cell)
	check(g.reinforce(cell) == "" and g.grid.durability[cell] == 68 and g.resin == 0, "Смола усиливает стену")
	check(g.build("gate",cell) == "" and g.grid.durability[cell] == 58 and g.reinforce(cell) != "", "Ворота сохраняют единичное усиление")
	check(g.demolish(cell) == "" and cell not in g.reinforced, "После разбора усиления нет")
	g = town("swarm")
	g.wood = 240
	search(g,0)
	guess(g,"Культ")
	check(g.study("",0) != "", "Экспертиза требует библиотеки")
	g.build("library",plot(g,"library"))
	g.assign_person(7,"scholar")
	var stock := g.wood
	check(g.study("",0) == "" and g.studies.job == "analysis" and g.wood == stock-g.rules.analyze_wood, "Учёный начал экспертизу")
	check(g.study("craft") != "" and g.dispatch(7,1) != "", "Учёный занят экспертизой")
	advance(g, g.studies.eta)
	clue = g.investigation.reports[0]
	check(clue.detail != "" and clue.analyzed and clue.label == "Культ" and g.study("",0) != "", "Экспертиза раскрывает деталь, метка прежняя")
	search(g,2)
	check(g.study("craft") == "", "Исследование основы")
	advance(g,g.studies.eta)
	check(g.study("pitch") == "" and g.studies.eta == 2 and g.resin == 0, "Образец сэкономил четыре такта")
	invariant(g, "экспертиза")


func _decoys() -> void:
	var g := town("necromancer")
	g.rules.grace_ticks = 60
	g.rules.discovery_chance = 1.0
	g.rules.incident_chance = 1.0
	g.rules.incidents.resize(1)
	advance(g,4)
	var stock := g.food
	var delta := g.income().x
	g.step()
	check(is_equal_approx(g.food,snappedf(stock+delta,0.01)-6), "Потеря припасов на рассвете")
	g.rules.incident_chance = 0.0
	search(g, 3)
	check(g.investigation.reports[0].label == "" and g.investigation.last_intel == -1, "Посторонний след без подсказки")
	guess(g,"Некромант")
	check(g.warning().is_empty() and g.undead.spawned == 0, "Ложный след не вызывает нежить и сводку")
	search(g,0)
	check(g.investigation.last_intel > 0 and g.investigation.reports.size() == 2, "После помехи гарантирован настоящий след")
	g.food = 1000
	g.hp = 10000
	advance(g,100)
	check(g.debrief(0) == "Сомнение" and g.debrief(1) == "Некромант" and g.investigation.results().right == 0, "Показать природу отвлекающего следа только в финале")


func _admissions() -> void:
	var g := town()
	g.assign("farmer",-1)
	g.food = 200
	advance(g,10)
	check(g.population == 8 and g.arrival_blocker() != "", "Дефицит тормозит приём")
	g.assign("farmer",1)
	g.food = 0
	check(g.arrival_blocker() != "", "Требуется резерв")
	g.food = 200
	advance(g,10)
	check(g.population == 9, "Приём при избытке")
	advance(g,g.end_tick)
	check(g.next_arrival_day() == 0, "Приём окончен")


func _forest() -> void:
	var g := town("necromancer")
	g.rules.discovery_chance = 1
	g.rules.grace_ticks = 60
	var profile := g.scout_profile(8,0,false)
	g.dispatch(8,0)
	advance(g,ceili(profile.duration * 0.5))
	check(g.undead.spawned == 1 and g.undead.units[0].path[0] == g.layout.sites[0], "Засада на выбранном участке")
	advance(g, g.expedition.eta)
	check(g.expedition.is_empty() and g.investigation.reports.size() == 1, "Разведчик вернулся раньше нежити")
	g = town("necromancer")
	g.rules.discovery_chance = 0
	search(g,0)
	check(g.undead.spawned == 0, "Нет дополнительного выхода")
