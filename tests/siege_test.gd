extends "res://tests/suite.gd"


func _initialize() -> void:
	var first := town("necromancer",0)
	var second := town("necromancer",3)
	check(first.controller.forecast().kind == "ram" and second.controller.forecast().kind == "ritual", "Два плана")
	check(load("res://data/necromancer.tres").forecast().is_empty(), "Партии с общим ресурсом не меняют планы друг друга")
	_repair()
	_first_raid()
	_assault(0)
	_assault(3)
	_forest_actions()
	_wall()
	_tower()
	_last_tick()
	done("Siege")


func _repair() -> void:
	var g := town()
	g.hp -= 4
	g.wood = 0
	check(g.repair() != "" and g.hp == 296, "Без дерева ремонта нет")
	g.wood = 100
	advance(g, 4)
	var before := g.wood
	check(g.repair() == "" and g.hp == 300 and g.wood == before-g.rules.repair_cost, "Лимит здоровья")
	g.hp -= 80
	check(g.repair() != "" and g.wood == before-g.rules.repair_cost, "Повтор не оплачен")
	g.step()
	check(g.repair() != "" and g.day == 2, "Нельзя обойти ожидание")
	advance(g,5)
	check(g.repair() == "" and g.hp == 255 and g.day == 3, "Снова доступен")


func _first_raid() -> void:
	var g := town("necromancer")
	advance(g,7)
	check(g.undead.spawned == 0 and g.hp == 300, "Сначала накапливается сила")
	g.step()
	check(g.undead.spawned == 1 and g.corruption.size() == 1, "Выход под туманом")
	var left := g.undead.nearest()
	var raid := g.undead.units[0]
	check(raid.initial == 31 and left >= 5, "Сила и путь по малой сетке")
	advance(g,left-1)
	check(g.hp == 300, "До ворот нет урона")
	g.step()
	check(raid.power == 7 and g.hp == 293 and raid.guard == 24, "Урон с туманом и гарнизоном")
	_sum(raid)


func _sum(raid: Dictionary) -> void:
	var accounted: int = raid.guard+raid.counter+raid.tower+raid.wall+raid.ward+raid.barrier+raid.power
	check(accounted == raid.initial and raid.power >= 0, "Полный учёт силы пришедшей группы")


func _assault(number: int) -> void:
	var g := town("necromancer",number)
	var plan := g.controller.forecast()
	var ram: bool = plan.kind == "ram"
	g.hp = 5000
	check(g.warning().is_empty() and g.block_trail() != "", "До разведки план скрыт")
	search(g,Layout.CITY,"farmer")
	check(g.warning().is_empty() and g.investigation.reports[0].label == "", "Нет автоматической идентификации")
	guess(g,"Некромант")
	var info := g.warning()
	check(info.kind == plan.kind and info.departure + g.tick == plan.tick and info.arrival > info.departure, "Сроки приказа из разведки")
	var arrival: int = g.tick + info.arrival
	if ram:
		g.wood = 1
		check(g.block_trail() != "" and g.wood == 1, "Цена завала")
		g.wood = 100
		for i in 3:
			g.assign("warrior",-1)
		check(g.block_trail() != "", "Нужен воин")
		for i in 3:
			g.assign("warrior",1)
		check(g.block_trail() == "" and g.block_trail() != "" and g.wood == 84, "Только один завал")
	else:
		check(g.block_trail() != "", "У ритуала другой ответ")
		advance(g,8-g.tick)
		check(not g.investigation.pending.is_empty() and g.undead.spawned == 0, "Скрытие вместо набега")
		search(g,0)
		check(g.investigation.reports.back().label == "" and g.investigation.reports.back().title=="Круги на земле", "Подложная улика")
	advance(g,plan.tick - g.tick)
	var raid: Dictionary = g.undead.units.back()
	check(raid[plan.kind] == plan.power and g.warning().is_empty() and g.block_trail() != "", "После выхода поздно ставить завал")
	check(g.undead.spawned == (5 if ram else 10), "Большой набег оплачивается двумя группами")
	if not ram:
		check(g.counter()=="" and g.prepared=="Некромант", "Оберег до удара")
	check(raid.initial > 150, "Сила главной атаки")
	advance(g,arrival-g.tick)
	check(raid in g.undead.resolved, "Фактическое прибытие совпало со сводкой")
	if ram:
		check(raid.barrier == plan.power and raid.power > 0, "Завал останавливает таран, но охрана проходит")
	else:
		check(raid.ward == raid.ritual + g.rules.ward_defense + raid.curse/3, "Оберег один раз гасит ритуал и часть тумана")
	check("Сила" in "\n".join(g.journal), "Причины урона в журнале")
	_sum(raid)


func _forest_actions() -> void:
	var g := town("necromancer")
	check(g.controller.try_ambush(4,g.rules) and not g.controller.try_ambush(5,g.rules), "Занятая группа недоступна")
	advance(g,5)
	check(g.corruption.is_empty(), "Засада отложила туман")
	advance(g,2)
	check(g.corruption.size() == 1 and not g.controller.try_ambush(g.tick,g.rules), "Группа занята осквернением")
	advance(g,2)
	check(g.controller.try_ambush(g.tick,g.rules), "Группа вернулась")
	check(town().warning().is_empty(), "Мирный контроллер не выдаёт ложного прогноза")


func _ring(g: Game) -> Vector2i:
	var c := g.castle_cell
	var a := c + Vector2i(-2,-2)
	g.build_wall(a,c+Vector2i(2,-2))
	g.build_wall(a+Vector2i.DOWN,c+Vector2i(-2,2))
	g.build_wall(c+Vector2i(2,-1),c+Vector2i(2,2))
	g.build_wall(c+Vector2i(-1,2),c+Vector2i(1,2))
	return c+Vector2i(0,-2)


func _wall() -> void:
	var g := town("", 0, false)
	var gate := _ring(g)
	check(g.grid.durability.size() == 16 and g.grid.route(0).is_empty(), "Кольцо из 16 секций")
	g.undead.spawn(g.layout.sites[0],20,0)
	var enemy := g.undead.units[0]
	advance(g,5)
	check(g.hp == 300 and enemy.wall == 20 and enemy.power == 0 and g.grid.durability[gate] == 18, "Стена остановила отряд и получила урон")
	_sum(enemy)
	check(g.build("gate",gate)=="" and gate in g.grid.route(0), "Ворота дают выход")
	g.undead.spawn(g.layout.sites[0],40,0)
	enemy = g.undead.units[0]
	advance(g,5)
	check(g.grid.kind_at(gate) == "" and gate not in g.grid.durability and enemy.wall == 28 and g.hp == 288, "Пролом и остаток урона")
	check(g.grid.durability.size() == 15 and gate in g.grid.route(0), "Разрушена одна клетка")
	_sum(enemy)
	g = town()
	g.undead.spawn(g.layout.sites[0],100,0)
	enemy = g.undead.units[0]
	while enemy.volleys < 1 and g.tick < 20:
		g.step()
	var tile: Vector2i = enemy.path[enemy.step]
	check(g.can_build("wall", tile) != "", "Участок под противником занят")
	check(g.build("wall",g.castle_cell+Vector2i(2,3)) == "", "Пересчёт пути в радиусе охраны")
	g.step()
	g.demolish(g.castle_cell+Vector2i(2,3))
	advance(g,5)
	check(enemy.volleys == 3 and enemy.guard == 24, "Нет дополнительного урона при перестройке")
	_sum(enemy)


func _tower() -> void:
	for studied in [false,true]:
		var g := town("swarm",0,false)
		g.wood = 180
		var cell := g.castle_cell + Vector2i(2,0)
		check(g.build("tower",cell)=="" and g.towers().is_empty() and g.warning().is_empty(), "Пустая башня не стреляет")
		check(g.assign("archer",1)=="" and g.towers().size()==1, "Стрелок на башне")
		if studied:
			g.studies.completed.append("pitch")
		g.undead.spawn(g.layout.sites[1],40,0)
		var unit := g.undead.units[0]
		advance(g,6)
		check(unit.tower == (24 if studied else 12) and unit.fired.size()==1, "Каждая башня стреляет один раз, усиление действует")
		check(g.warning().get("kind") == "brood" and g.investigation.reports.is_empty(), "Раннее предупреждение без уликовой метки")
		_sum(unit)


func _last_tick() -> void:
	var g := town()
	advance(g,g.end_tick-1)
	g.undead.spawn(g.castle_cell + Vector2i.UP * 3,400,0)
	g.step()
	check(g.result == "loss" and g.tick == 100 and g.hp == 0, "Урон до победы в последний такт")
	check(g.repair() != "" and g.send_watch("patrol") != "" and g.build_wall(g.castle_cell,g.castle_cell) != "", "Нет команд после исхода")
