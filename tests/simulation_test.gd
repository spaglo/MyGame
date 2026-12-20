extends "res://tests/suite.gd"


func _initialize() -> void:
	_start()
	_footprints()
	_wall()
	_economy()
	_residents()
	_library()
	_food()
	check(Game.DEFAULT_RULES.buildings.barracks.death_chance == 0.08, "Исходный баланс не изменён")
	done("City")


func _start() -> void:
	var g := Game.new()
	check(g.tick == 0 and g.day == 1 and g.end_tick == 100 and g.rules.tick_seconds * g.end_tick == 300, "Пять минут")
	check(g.food == 72 and g.wood == 112 and g.population == 8 and g.hp == 300, "Стартовые ресурсы")
	check(g.layout.terrain.size() == 48 * 48 and g.grid.city_cells.size() == 261, "Девять строительных клеток на тайл")
	check(g.grid.occupied.size() == 9 and g.grid.kind_at(g.castle_cell + Vector2i.ONE) == "castle", "Замок 3×3")
	check(g.demolish(g.castle_cell - Vector2i.ONE) != "" and g.build("farm", g.castle_cell) != "", "Замок занимает весь участок")
	check(g.assign("farmer", 1) != "" and g.assign("unknown", 1) != "", "Нет профессии без постройки")
	check(g.build("wall", Vector2i.ZERO) != "" and g.build("unknown", g.castle_cell) != "", "Граница и неизвестная постройка")
	g = town()
	check(g.wood == 29 and g.food == 53 and g.available() == 0, "Цена четырёх стартовых зданий")
	check(g.assign("farmer", 1) != "" and g.assign("warrior", -1) == "" and g.assign("farmer", 1) != "", "Лимиты должности и населения")
	var flow := g.income()
	advance(g, 1)
	check(is_equal_approx(g.food, snappedf(53 + flow.x, 0.01)) and is_equal_approx(g.wood, snappedf(29 + flow.y, 0.01)), "Выпуск и потребление")
	invariant(g, "начало")


func _footprints() -> void:
	for kind in Game.KINDS:
		var g := town("", 0, false)
		var data: Resource = g.rules.buildings[kind]
		var side := 1 if kind in Grid.FORTS else 3 if kind in ["farm","barracks","storage","forge","infirmary","library"] else 2
		var cell := g.castle_cell + Vector2i(4, 0)
		var footprint := g.grid.footprint(cell, kind)
		check(footprint.size() == side * side, "Габариты " + kind)
		var too_far := g.castle_cell + Vector2i(10, 0)
		if side > 1:
			check(g.can_build(kind, too_far) != "", "Нужно поместить всё основание " + kind)
		check(g.build(kind, cell) == "" and g.build(kind, cell) != "", "Строительство " + kind)
		check(g.wood == 112 - data.wood and g.food == 72 - data.food, "Единственное списание " + kind)
		for point in footprint:
			check(g.grid.anchor(point) == cell and g.grid.kind_at(point) == kind, "Единый выбор " + kind)
			check(g.grid.paths.is_point_solid(point) == (kind != "gate"), "Проходимость " + kind)
		if data.slots:
			check(g.assign(data.role, 1) == "" and g.on_duty(data.role) == 1, "Пост " + kind)
		check(g.demolish(footprint.back()) == "", "Разбор по углу " + kind)
		check(g.grid.occupied.size() == 9 and g.available() == 8, "Освобождено целиком " + kind)
		check(g.wood == 112 - data.wood + floori(data.wood * 0.5), "Возврат " + kind)
		for point in footprint:
			check(not g.grid.paths.is_point_solid(point), "Снова доступно " + kind)


func _wall() -> void:
	var g := town("", 0, false)
	var c := g.castle_cell
	var a := c + Vector2i(-3, -3)
	var b := c + Vector2i(3, -3)
	check(Grid.segment(a, b + Vector2i.DOWN).back() == b, "Ровный ряд при отклонении курсора")
	check(g.build_wall(a, b) == "" and g.grid.durability.size() == 7 and g.wood == 91, "Семь секций за 21")
	check(g.build_wall(b + Vector2i.DOWN, b + Vector2i(0, 6)) == "", "Восток")
	check(g.build_wall(c + Vector2i(-3, 3), c + Vector2i(2, 3)) == "", "Юг")
	check(g.build_wall(c + Vector2i(-3, -2), c + Vector2i(-3, 2)) == "", "Запад")
	var stock := g.wood
	check(g.build_wall(a - Vector2i.RIGHT, b) != "" and g.wood == stock and g.grid.durability.size() == 24, "Уже занятая секция отменяет весь ряд")
	check(g.grid.route(0).is_empty() and not g.grid.route(Layout.CITY).is_empty(), "Замкнутая стена не блокирует опрос")
	check(g.assign("farmer", 1) != "", "Нет фермы")
	g.wood = 5
	check(g.build_wall(c + Vector2i(5, 0), c + Vector2i(6, 0)) != "" and g.wood == 5, "Ряд не оплачивается частично")
	g.wood = 100
	var gate := c + Vector2i(0, -3)
	check(g.build("gate", gate) == "" and g.grid.durability.size() == 24 and g.wood == 94, "Ворота заменили одну секцию")
	check(gate in g.grid.route(0) and g.grid.kind_at(gate) == "gate", "Путь через ворота")
	check(g.build("lodge", c + Vector2i(-2,-2)) != "", "Пересечение двух оснований")
	check(g.build("lodge", c + Vector2i(4,0)) == "" and g.assign("lumberjack", 1) == "", "Работник в городе")
	check(g.dispatch(1, 0) == "" and g.demolish(gate) != "", "Защита занятого прохода")
	check(g.can_build("wall", c + Vector2i(0,-2)) != "", "Защита всего маршрута")


func _economy() -> void:
	var g := town()
	g.wood = 500
	g.food = 500
	advance(g, 9)
	check(g.population == 8 and g.next_arrival_day() == 3, "Срок поселенца")
	advance(g, 1)
	check(g.population == 9 and g.available() == 1 and g.housing() == 9 and g.arrival_blocker() != "", "Вместимость замка")
	check(g.build("house", plot(g,"house")) == "" and g.housing() == 12, "Дополнительное жильё")
	check(g.build("tavern", plot(g,"tavern")) == "" and g.assign("host", 1) == "", "Работает трактир")
	var before := g.food
	check(g.invite() == "" and g.population == 10 and g.food == before-g.rules.recruit_food and g.invite() != "", "Приём и перерыв")
	check(g.demolish(plot(g,"house")) != "", "Занятый дом сохраняется")
	check(g.build("storage", plot(g,"storage")) == "", "Склад")
	var stocks := Vector2(g.food,g.wood)
	g.lose_stock(10, 20)
	check(Vector2(g.food,g.wood).is_equal_approx(stocks - Vector2(4,8)), "Склад защищает 60%")
	g.lose_stock(3000, 4000)
	check(g.food == 0 and g.wood == 0, "Потери не больше запасов")
	g = town()
	g.wood = 150
	check(g.build("forge", plot(g, "forge")) == "" and g.assign_person(7,"smith") == "", "Работа в кузнице")
	advance(g, 4)
	var timber := g.wood
	var flow := g.income()
	g.step()
	check(g.armed and is_equal_approx(g.wood, snappedf(timber + flow.y,0.01)-g.rules.weapon_wood), "Плата за вооружение на рассвете")
	g.assign("smith",-1)
	advance(g,5)
	check(not g.armed, "Бонус кончается без кузнеца")


func _residents() -> void:
	var g := town()
	var a := g.people.person(1)
	var b := g.people.person(4)
	var c := g.people.person(3)
	check(g.set_pair(a.id,a.id) != "" and g.set_pair(a.id,b.id) == "", "Напарники")
	var mood := a.mood
	a.wound = 12
	advance(g,5)
	check(a.wound == 5 and a.mood == mood - 1, "Забота и лечение")
	advance(g,5)
	check(a.wound == 0 and a.ready(), "Возвращение на пост")
	check(g.set_pair(a.id,c.id) == "" and b.friend == 0 and c.friend == a.id, "Пары симметричны")
	advance(g, 25)
	check(a.experience.get("farmer",0) >= 5 and a.output() > 1.08, "Опыт фермера")
	var hard := a.output()
	a.mood = 10
	check(a.output() < hard, "Уныние снижает выпуск")
	check(g.assign_person(a.id,"") == "" and g.assign_person(a.id,"farmer") == "" and a.experience.farmer >= 5, "Опыт сохраняется")
	var old := c.mood
	g._lose(a, "проверка")
	check(c.friend == 0 and c.mood < old - 5, "Потеря напарника")
	invariant(g, "личности")


func _library() -> void:
	var g := town()
	g.wood = 500
	check(g.study("supply") != "" and g.wood == 500, "Нельзя изучать без учёного")
	check(g.build("library", plot(g,"library")) == "" and g.assign_person(7,"scholar") == "", "Читальный зал")
	check(g.study("water") != "" and g.study("unlisted") != "", "Предшественник обязателен")
	var base := g.income().x
	check(g.study("supply") == "" and g.studies.eta == 5 and not g.on_duty("scholar"), "Учёный занят")
	check(g.study("craft") != "" and g.assign_person(7,"") != "" and g.demolish(plot(g,"library")) != "", "Одна задача за раз")
	advance(g, 5)
	check(g.studies.learned("supply") and g.income().x > base and g.study("supply") != "", "Постоянный эффект")
	var wall := g.castle_cell + Vector2i(2, 2)
	g.build("wall",wall)
	for id in ["craft","water","signal","pitch","stakes","lore","seal","mirror"]:
		check(g.study(id) == "", "Изучение " + id)
		advance(g,g.studies.eta)
	check(g.studies.completed.size() == 9 and g.grid.durability[wall] == 58 and g.watch_delay() == 6, "Девять технологий, ранняя кладка и сигналы")
	var gate := wall + Vector2i.RIGHT
	check(g.build("gate", gate) == "" and g.grid.durability[gate] == 48, "Новые ворота тоже укреплены")
	g = town()
	g.wood = 150
	g.build("library",plot(g,"library"))
	g.assign_person(7,"scholar")
	advance(g, g.end_tick-2)
	check(g.study("craft") != "", "Поздно начинать долгую работу")


func _food() -> void:
	var g := town("", 0, false)
	advance(g,100)
	check(g.result == "loss" and g.food == 0 and g.losses > 0 and g.panic >= g.rules.panic_ticks, "Голод вызывает потери и панику")
	g = town("", 0, false)
	g.rules.panic_ticks = 100
	advance(g,100)
	check(g.result == "loss" and g.population == 0, "Гибель последнего жителя при затяжном голоде")
	g = town()
	advance(g,100)
	check(g.result == "win" and g.day == 20 and g.tick == g.end_tick, "Мирный город выжил")
	check(g.build("wall",g.castle_cell+Vector2i(3,3)) != "" and g.assign("hunter",-1) != "", "Остановка после итога")
	g.step()
	check(g.tick == 100, "Такт после победы")
