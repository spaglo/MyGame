extends "res://tests/suite.gd"


func _initialize() -> void:
	_evidence()
	_sabotage()
	_posts()
	_check_and_crackdown()
	_personal()
	_victory_and_loss()
	_last_worker()
	done("Cult")


func _evidence() -> void:
	var g := town("cult")
	var other := town("necromancer")
	check(g.investigation.reports == other.investigation.reports and g.rules.hypotheses == other.rules.hypotheses, "Общее пустое досье")
	check(g.warning().is_empty() and g.counter() != "", "Не раскрывается на старте")
	search(g,Layout.CITY,"farmer")
	check(g.warning().is_empty() and g.investigation.reports[0].label == "", "Осмотр сам не привязывает улику")
	guess(g,"Хищник")
	check(g.warning().get("tick",-1) == 12, "Донесение опирается на реальный план даже при ошибке игрока")
	advance(g,12-g.tick)
	check(g.warning().is_empty() and g.watch.alarm_tick == g.tick, "Одиночное донесение истекло")
	search(g,0)
	guess(g,"Культ",1)
	g.tag_report(0,"Культ")
	check(g.investigation.files("Культ") == 2, "Два независимых места по одной версии")
	var current: int = g.warning().tick
	advance(g,current-g.tick)
	check(not g.warning().is_empty() and g.warning().tick > current and g.undead.spawned == 0, "После двух мест связь сохраняется")
	g.tag_report(0,"Сомнение")
	check(g.warning().is_empty(),"Снятие связи влияет на донесения")


func _sabotage() -> void:
	for storage in [false,true]:
		for timber in [false,true]:
			var g := town("cult")
			advance(g,11)
			if storage:
				check(g.build("storage",plot(g,"storage")) == "", "Склад до диверсии")
			g.food = 60 if timber else 180
			g.wood = 150 if timber else 40
			var before := Vector2(g.food,g.wood)
			var flow := g.income()
			g.step()
			var expected := before + flow - (Vector2(0,12) if timber else Vector2(7,0)) * (0.4 if storage else 1.0)
			check(Vector2(g.food,g.wood).is_equal_approx(expected.snapped(Vector2(.01,.01))), "Саботаж выбирает больший запас, склад смягчает")
			check(g.watch.alarm == ("lodge" if timber else "farm") and g.hp == 300, "Сигнал у постройки")


func _posts() -> void:
	var g := town("cult")
	advance(g,8)
	var before := g.food
	check(g.send_watch("patrol") == "" and g.food == before-g.rules.patrol_food and g.on_duty("warrior") == 2, "Цена патруля и пост")
	check(g.send_watch("inspect") != "" and g.dispatch(g.watch.worker,0) != "" and g.demolish(plot(g,"barracks")) != "", "Нельзя повторно использовать патрульного")
	check(g.dispatch(g.people.pick("warrior").id,1) == "" and g.on_duty("warrior")==1, "Разные воины могут разделиться")
	invariant(g,"две группы")
	advance(g,4)
	check(g.watch.stopped == 1 and g.watch.eta == 0 and g.watch.alarm == "", "Перехват на последнем такте")
	advance(g,4)
	check(g.watch.wait_ticks(g.tick) == 1 and g.send_watch("patrol") != "", "Перезарядка приказов")
	g.step()
	check(g.send_watch("inspect") == "" and g.watch.role == "hunter" and g.on_duty("warrior")==3, "Охотник в приоритете")
	g = town("cult")
	advance(g,7)
	g.send_watch("patrol")
	advance(g,5)
	check(g.watch.stopped == 0 and g.watch.alarm != "", "Слишком ранний наряд")
	g.food = 0
	g.wood = 0
	advance(g,4)
	g.wood = 0
	g.food = 0
	check(g.send_watch("inspect") != "" and g.send_watch("patrol") != "" and g.watch.eta == 0, "Без средств наряд не начался")


func _check_and_crackdown() -> void:
	var g := town("cult")
	search(g,4,"farmer")
	guess(g,"Культ")
	advance(g,18-g.tick)
	check(g.watch.converts == 1 and g.watch.majority(g.population)==5 and g.watch.majority(8)==5, "Клятва и строгое большинство")
	var stock := g.wood
	check(g.send_watch("inspect") == "" and g.wood == stock - g.rules.inspection_wood, "Цена проверки")
	advance(g,3)
	check(g.watch.converts == 1, "Проверка не мгновенная")
	g.step()
	check(g.watch.converts == 0 and g.watch.freed == 1, "Общая проверка")
	check(g.send_watch("patrol") != "", "Общее ожидание")
	advance(g,12)
	check(g.watch.converts >= 2, "Культ восстановил влияние")
	var before := g.watch.converts
	check(g.counter() == "" and g.watch.exposed and g.watch.converts == before-2 and g.counter() != "", "Облава освобождает двоих")
	while g.tick < 54 and g.result == "":
		var next := g.controller.forecast(g.tick)
		var prev := g.watch.converts
		g.step()
		if next.get("tick",-1) == g.tick and next.kind == "oath":
			check(prev==g.watch.converts, "Массовая клятва сорвана")
	check(g.watch.converts > 0, "Обычные вербовки продолжаются")
	invariant(g, "после облавы")


func _personal() -> void:
	var g := town("cult")
	g.people.person(1).loyalty = 10
	g.people.person(2).loyalty = 40
	check(g.set_pair(1,2) == "", "Связь горожан")
	g._intrigue("recruit")
	check(g.people.person(1).oath and g.watch.converts == 1, "Низкая лояльность повышает риск")
	search(g,4,"farmer")
	check(g.suspects.size() == 2 and 1 in g.suspects and g.investigation.reports[0].rumour != "", "Два имени без указания виновного")
	var timber := g.wood
	check(g.send_watch("inspect",1)=="" and g.watch.subject == 1 and g.watch.worker != 1 and g.wood==timber-6, "Личный допрос")
	check(g.dispatch(1,4) != "" and g.watch.eta == 2, "Проверяемый остаётся в городе")
	advance(g,2)
	check(g.watch.converts == 0 and g.watch.freed == 1 and 1 not in g.suspects, "Снята конкретная клятва")
	advance(g, g.watch.wait_ticks(g.tick))
	var innocent := g.people.person(2)
	check(g.send_watch("inspect",innocent.id) == "", "Проверка другого жителя")
	advance(g,1)
	var mood := innocent.mood
	var loyalty := innocent.loyalty
	g.step()
	check(innocent.mood <= mood-4 and innocent.loyalty <= loyalty-5, "Ошибка снижает дух и лояльность")
	check(g.send_watch("inspect",1000) != "", "Неверная цель")
	g = town("cult")
	g.set_pair(1,2)
	g.people.person(1).oath = true
	g.watch.converts = 1
	var before := g.people.resolve(g.people.person(2))
	g.isolate(1)
	check(g.people.resolve(g.people.person(2)) > before, "Карантин прерывает давление напарника")
	g.isolate(1)
	g.people.person(2).loyalty = 44
	g._intrigue("recruit")
	check(g.people.person(2).oath, "Вербовка через напарника")
	g._lose(g.people.person(2),"проверка")
	invariant(g, "выбытие под влиянием")


func _victory_and_loss() -> void:
	var g := town("cult")
	advance(g,100)
	check(g.result == "loss" and g.hp == 300 and g.watch.converts >= g.watch.majority(g.population), "Падение при целом замке")
	var turn := g.tick
	check(g.send_watch("patrol") != "" and g.study("craft") != "", "Нет приказов после падения")
	g.step()
	check(g.tick == turn, "Конец симуляции")
	g = town("cult",0,false)
	var plan := Plan.new(g,"adapt","cult")
	check(plan.play().win == 1 and g.watch.stopped > 0, "Активный дозор и расследование")
	g = town("cult")
	advance(g, 14)
	var meeting: int = g.controller.forecast(g.tick).tick
	advance(g,meeting-g.tick-2)
	for i in 4:
		g._intrigue("recruit")
	check(g.send_watch("inspect",_converted(g)) == "", "Успеть к решающей клятве")
	advance(g,2)
	check(g.result == "" and g.watch.converts == 4, "Личная проверка в тот же такт успела спасти город")


func _converted(g: Game) -> int:
	for p in g.people.roster:
		if p.oath:
			return p.id
	return 0


func _last_worker() -> void:
	var g := town("cult",0,false)
	g.build("barracks",plot(g,"barracks"))
	g.assign("warrior",1)
	while g.population > 1:
		g._lose(g.people.roster.back(),"проверка")
	g.food = g.rules.patrol_food
	g.rules.hunger_grace = 1
	g.send_watch("patrol")
	g.step()
	check(g.result == "loss" and not g.watch.eta and g.watch.worker == 0, "Последний патрульный погиб")
