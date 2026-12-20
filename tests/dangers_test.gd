extends "res://tests/suite.gd"


func _initialize() -> void:
	_plans()
	_ambush()
	_sickness()
	_medics()
	_witch()
	_swarm()
	_city()
	done("Dangers")


func _plans() -> void:
	for name in Plan.IDS:
		var g := town(name,84)
		var other := town(name,84)
		check(g.controller.identity()==g.rules.hypotheses[Plan.IDS.find(name)], "Совпадение названий " + name)
		check(g.controller.forecast()==other.controller.forecast(), "Одинаковый старт " + name)
		advance(g, 14)
		check(other.tick == 0 and other.dangers.attacks == 0 and other.undead.spawned == 0, "Две партии независимы")
		advance(other,14)
		check(g.journal == other.journal and g.investigation.pending == other.investigation.pending, "Одинаковые события на старте")
		invariant(g,name)


func _ambush() -> void:
	var bites := [0,0,0,0]
	for seed_number in 60:
		for i in 4:
			var g := town("predator",seed_number)
			if i==1:
				g.set_pair(8,4)
			if i>=2:
				g.prepared="Хищник"
			if i==3:
				g.studies.completed.append("stakes")
			g.dispatch(8,2,i == 1)
			advance(g, g.expedition.duration)
			if g.dangers.victims:
				bites[i]+=1
				check(g.people.person(8).wound > 0 and g.expedition.is_empty() and not g.investigation.reports.size(), "После засады отряд возвращается без улики")
				check(g.people.person(4).duty == "", "Оба освободились от задания")
			else:
				check(g.investigation.reports.size()==1,"Успешное возвращение")
	check(bites[0] > bites[1] and bites[0] > bites[2] and bites[2] >= bites[3], "Пара, приманка и силки влияют на риск")
	var g := town("predator")
	g.studies.completed.append("stakes")
	g.prepared = "Хищник"
	advance(g, g.controller.forecast().tick)
	var beast := g.undead.units.front() as Dictionary
	check(beast.kind=="beast" and beast.counter==63 and beast.power==beast.initial-63, "Силки и приманка работают одновременно")
	g.dangers._bite(g,g.people.person(8))
	check(g.people.person(8).wound and g.on_duty("hunter")==0 and g.dispatch(8,0)!="", "Раненый не работает")
	g.dangers._bite(g,g.people.person(8))
	check(g.losses==1 and not g.people.person(8), "Тяжёлая повторная рана")


func _sickness() -> void:
	var g := town()
	g.set_pair(1,2)
	var carrier := g.people.person(1)
	var old := g.income().x
	g.dangers._infect(g,carrier)
	check(g.people.sick()==1 and g.income().x < old and g.dispatch(1,4)!="", "Болезнь снижает добычу и закрывает вылазку")
	for i in 10:
		if g.people.sick()>1: break
		g.dangers._spread(g)
	check(g.people.person(2).sickness > 0 and g.people.sick()==2, "Сначала заражается напарник")
	g.isolate(1)
	g.isolate(2)
	for i in 16: g.dangers._spread(g)
	check(g.people.sick()==2 and g.on_duty("farmer")==1, "Изолированные не передают болезнь и не работают")
	advance(g,8)
	check(carrier.quarantine==8 and carrier.isolated and carrier.sickness>0, "Карантин занимает время")
	g.step()
	check(carrier.sickness==0 and carrier.recovery==12 and not carrier.isolated and g.on_duty("farmer")==3, "Освобождение и иммунитет")
	g = town()
	var p := g.people.person(1)
	g.dangers._infect(g,p)
	advance(g,12)
	g.isolate(p.id)
	g.step()
	check(p.quarantine==1 and p.sickness>0, "Поздняя изоляция не даёт мгновенного лечения")
	g.isolate(p.id)
	check(p.quarantine==0, "Прерывание изоляции обнуляет срок")
	advance(g,7)
	check(g.losses==1 and g.people.person(p.id)==null, "Без помощи болезнь смертельна")
	g = town()
	g.dangers._infect(g,g.people.person(8))
	g.prepared = "Заражение"
	g.studies.completed.append("water")
	g.isolate(8)
	advance(g,3)
	check(g.people.sick()==0 and g.people.person(8).ready(), "Чистая вода и кордон ускоряют лечение")
	var unprotected := 0
	var protected := 0
	for number in 30:
		for safe in [false,true]:
			g = town("",number)
			if safe:
				g.prepared="Заражение"
				g.studies.completed.append("water")
			g.dangers._infect(g,g.people.person(4))
			g.dangers._spread(g)
			if safe: protected += g.people.sick()-1
			else: unprotected += g.people.sick()-1
	check(protected<unprotected,"Болезнь реже передаётся при защите")


func _medics() -> void:
	var g := town()
	check(g.build("infirmary",plot(g,"infirmary"))=="" and g.assign_person(6,"medic")=="", "В лазарете врач")
	g.dangers._bite(g,g.people.person(7))
	g.dangers._infect(g,g.people.person(1))
	g.isolate(1)
	advance(g,5)
	check(not g.people.sick() and not g.people.person(1).isolated and g.people.person(7).wound>0,"В приоритете болезнь")
	advance(g,5)
	check(g.people.person(7).wound==0 and g.people.person(7).ready(),"Следующая смена лечит рану")
	invariant(g,"медицина")


func _witch() -> void:
	var g := town("witch")
	var protected := town("witch")
	protected.wood = 100
	protected.prepared="Ведьма"
	protected.studies.completed.append("mirror")
	protected.build("chapel",plot(protected,"chapel"))
	protected.assign_person(5,"priest")
	var turn: int = g.controller.forecast().tick
	advance(g,turn)
	advance(protected,turn)
	check(g.people.average() < protected.people.average() and g.curse_until>protected.curse_until, "Зеркала и часовня защищают от порчи")
	check(g.investigation.pending.get("title")=="Голос у ворот", "Ведьма создаёт ложное свидетельство")
	search(g,Layout.CITY,"farmer")
	check(g.investigation.reports[0].label == "" and g.investigation.last_intel == -1, "Ложное видение без подсказки")
	advance(g, g.end_tick)
	check(g.result=="loss" and g.hp==300 and g.panic >= 5 and g.debrief(0)=="Сомнение", "Паника при целом замке")
	advance(protected,protected.end_tick)
	check(protected.result=="win" and protected.dangers.spells>=8, "Защищённый город выдерживает проклятия")
	g = town()
	g.people.morale(-55)
	advance(g,4)
	check(g.result=="" and g.panic==4, "Есть время поднять дух")
	g.people.morale(30)
	g.step()
	check(g.panic==0, "Паника прекратилась")


func _swarm() -> void:
	var g := town("swarm",14)
	g.hp = 8000
	var start: int = g.controller.forecast().tick
	advance(g,start)
	var amount := g.undead.units.size()
	check(amount>=3 and g.nests.size()==1 and g.undead.units[0].kind=="beetle", "Из гнезда выходят несколько отрядов")
	advance(g,70)
	var closer := false
	for cell in g.nests:
		if cell.distance_to(g.castle_cell) < g.layout.sites.front().distance_to(g.castle_cell):
			closer = true
		check(not g.in_city(cell), "Гнёзда за границами поляны")
	check(closer and g.nests.size()>1 and g.dangers.attacks>=5, "Рой расширяет сеть гнёзд")
	g = town("swarm",14)
	g.studies.completed.append("pitch")
	g.prepared="Рой"
	advance(g,start)
	check(g.undead.units.size()==amount-2 and g.undead.units[0].counter==10, "Огонь уменьшает волну и ослабляет отряд")
	g = town()
	g.demolish(plot(g,"hunting_lodge"))
	g.undead.spawn(g.castle_cell+Vector2i.UP*6,90,0,{"kind":"beetle"})
	var lone := g.undead.units.front() as Dictionary
	advance(g,2)
	for i in 6:
		g.undead.spawn(g.castle_cell+Vector2i.UP*6,90,0,{"kind":"beetle"})
	var pack: Dictionary = g.undead.units.front()
	advance(g,2)
	check(lone.guard==24 and pack.guard < lone.guard and pack.guard>0, "Массовый налёт распыляет огонь гарнизона")


func _city() -> void:
	var visitors := 0
	for seed_number in 20:
		var g := town("cult",seed_number)
		g.build("tavern",plot(g,"tavern"))
		g.assign_person(8,"host")
		check(g.invite()=="" and g.population==9,"Гость из трактира")
		visitors += g.watch.converts
		check(bool(g.watch.converts)==g.people.roster.back().oath, "Проникновение скрыто за конкретным человеком")
	check(visitors>0 and visitors<20,"В трактире есть риск, а не гарантия")
