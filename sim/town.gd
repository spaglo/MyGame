extends RefCounted

const Director = preload("res://sim/director.gd")
const Layout = preload("res://sim/layout.gd")
const Grid = preload("res://sim/grid.gd")
const EnemyController = preload("res://sim/enemy_controller.gd")
const Undead = preload("res://sim/undead.gd")
const Investigation = preload("res://sim/investigation.gd")
const Watch = preload("res://sim/watch.gd")
const People = preload("res://sim/people.gd")
const Studies = preload("res://sim/studies.gd")
const Evidence = preload("res://data/evidence.gd")
const DEFAULT_RULES = preload("res://data/building_balance.tres")
const QUICK := ["farm", "lodge", "barracks", "hunting_lodge"]
const KINDS := ["farm", "lodge", "barracks", "hunting_lodge", "house", "storage", "forge",
	"chapel", "infirmary", "tower", "library", "tavern", "wall", "gate"]
const POSTS := {"farmer":"farm", "lumberjack":"lodge", "warrior":"barracks", "hunter":"hunting_lodge",
	"smith":"forge", "priest":"chapel", "medic":"infirmary", "archer":"tower", "scholar":"library", "host":"tavern"}

var rules: Resource
var controller: EnemyController
var layout: Layout
var grid: Grid
var people: People
var studies := Studies.new()
var tick := 0
var day: int:
	get: return mini(1 + floori(float(tick) / rules.ticks_per_day), rules.days)
var end_tick: int:
	get: return rules.ticks_per_day * rules.days
var food: float
var wood: float
var population: int:
	get: return people.roster.size()
var hp: int
var hunger := 0
var result := ""
var last_repair_day := 0
var castle_cell: Vector2i
var buildings := {}
var workers := {}
var log: Array[String] = []
var journal: Array[String] = []
var alerts: Array[String] = []
var arrivals := 0
var losses := 0
var investigation := Investigation.new()
var watch := Watch.new()
var suspects: Array[int] = []
var expedition := {}
var corruption: Array[Vector2i] = []
var nests: Array[Vector2i] = []
var prepared := ""
var barrier := false
var match_number: int
var undead: Undead
var armed := false
var resin := 0
var reinforced := {}
var next_invite := 0
var panic := 0
var curse_until := 0
var _risk := RandomNumberGenerator.new()
var _ambush := RandomNumberGenerator.new()
var _hazards := RandomNumberGenerator.new()
var _targets: Array[Vector2i] = []


func _init(balance: Resource = DEFAULT_RULES, enemy: EnemyController = Director.new(), board: Layout = null, match_seed: int = -1) -> void:
	rules = balance
	controller = enemy.duplicate()
	layout = board if board != null else Layout.default_map(rules)
	grid = Grid.new(rules, layout)
	buildings = grid.buildings
	castle_cell = layout.castle
	undead = Undead.new(layout, rules.grid_size)
	for pivot in buildings:
		undead.building_changed(grid.footprint(pivot, buildings[pivot]), buildings[pivot])
	match_number = match_seed if match_seed >= 0 else randi()
	controller.prepare(match_number, rules)
	investigation.rng.seed = match_number
	_risk.seed = match_number ^ 0x5D11
	_ambush.seed = match_number ^ 0x76C3
	_hazards.seed = match_number ^ 0x45C1
	people = People.new(rules, match_number)
	workers = people.workers
	food = rules.starting_food
	wood = rules.starting_wood
	hp = rules.castle_hp
	_targets.assign(layout.sites)
	_note("Продержитесь %d дней. Начните с фермы." % rules.days)


func _note(message: String, important := false, detail := "") -> void:
	if important:
		alerts.append(message)
	log.push_front(message)
	journal.push_front("День %d   ·   %s" % [day, message] + ("\n" + detail if detail else ""))
	if log.size() > 30:
		log.pop_back()


func in_city(cell: Vector2i) -> bool:
	return layout.is_clearing(cell, rules)


func slots(kind: String) -> int:
	return buildings.values().count(kind) * rules.buildings[kind].slots


func available() -> int:
	return people.available()


func on_duty(role: String) -> int:
	return people.count(role)


func housing() -> int:
	return mini(rules.population_limit, rules.housing + 3 * buildings.values().count("house"))


func job_title(role: String) -> String:
	return "Без занятия" if role == "" else rules.buildings[POSTS[role]].scout_name


func yields_per_worker() -> Vector2:
	var food_rate: float = rules.buildings.farm.yield_food * (1.2 if studies.learned("supply") else 1.0)
	var timber_rate: float = rules.buildings.lodge.yield_wood * rules.timber_bonus
	if tick < curse_until:
		timber_rate *= 0.6
		food_rate *= 0.75
	return Vector2(food_rate, timber_rate)


func guard_strength() -> int:
	return rules.buildings.barracks.defense + (rules.weapon_power if armed else 0)


func income() -> Vector2:
	var rates := yields_per_worker()
	var provisions := people.production("farmer") * rates.x
	var timber := people.production("lumberjack") * rates.y
	if slots("lodge") == 0 and wood < maxi(rules.buildings.farm.wood, rules.buildings.lodge.wood):
		timber += available() * rules.salvage_rate
	return Vector2(provisions - population * rules.ration, timber)


func _area_blocker(kind: String, cell: Vector2i) -> String:
	var moving := []
	for unit in undead.units:
		moving.append(unit.path[unit.step])
	return grid.check_space(cell, kind, expedition.get("path", []), moving)


func can_build(kind: String, cell: Vector2i) -> String:
	if result != "" or kind not in KINDS:
		return "Строительство недоступно."
	var blocker := _area_blocker(kind, cell)
	if not blocker.is_empty():
		return blocker
	var spec: Resource = rules.buildings[kind]
	if wood < spec.wood:
		return "Не хватает дерева."
	if food < spec.food:
		return "Не хватает еды для строительства."
	return ""


func _place(kind: String, pivot: Vector2i) -> void:
	var spec: Resource = rules.buildings[kind]
	wood -= spec.wood
	food -= spec.food
	grid.put(pivot, kind)
	if pivot in reinforced:
		grid.durability[pivot] += 30
	if kind in Grid.FORTS and studies.learned("craft"):
		grid.durability[pivot] += 20
	undead.building_changed(grid.footprint(pivot, kind), kind)


func build(kind: String, cell: Vector2i) -> String:
	var error := can_build(kind, cell)
	if error.is_empty():
		_place(kind, cell)
		var spec: Resource = rules.buildings[kind]
		var hint := " Назначьте работников." if spec.slots else ""
		if spec.role != "" and kind not in QUICK:
			hint = " Назначьте работника в списке жителей (R)."
		_note("Готово • %s.%s" % [spec.title, hint])
	return error


func wall_error(start: Vector2i, end: Vector2i) -> String:
	if result != "" or not in_city(start) or not in_city(end):
		return "Выберите крайние точки на поляне."
	var cells := Grid.segment(start, end)
	if cells.size() * rules.buildings.wall.wood > wood:
		return "Не хватает дерева на весь ряд."
	for cell in cells:
		var error := _area_blocker("wall", cell)
		if error != "":
			return error
	return ""


func build_wall(start: Vector2i, end: Vector2i) -> String:
	var error := wall_error(start, end)
	if not error.is_empty():
		return error
	var cells := Grid.segment(start, end)
	for cell in cells:
		_place("wall", cell)
	_note("Установлено секций стены • %d. Ворота можно поставить на стену." % cells.size())
	return ""


func reinforce(cell: Vector2i) -> String:
	var anchor := grid.anchor(cell)
	if result != "" or not grid.durability.has(anchor) or anchor in reinforced:
		return "Выберите неукреплённую стену или ворота."
	if not resin:
		return "Смолу можно найти в глубоком лесу."
	resin -= 1
	grid.durability[anchor] += 30
	reinforced[anchor] = true
	_note("Смолёная древесина укрепила секцию на 30.")
	return ""


func _erase(pivot: Vector2i) -> void:
	reinforced.erase(pivot)
	var cells := grid.footprint(pivot, buildings[pivot])
	grid.erase(pivot)
	undead.building_changed(cells, "")


func demolish(cell: Vector2i) -> String:
	var pivot := grid.anchor(cell)
	if result != "" or pivot == Grid.NONE or pivot == castle_cell:
		return "Разбор недоступен."
	var kind: String = buildings[pivot]
	if kind == "house" and population > rules.housing + 3 * (buildings.values().count("house") - 1):
		return "Здесь живут горожане. Сначала постройте другой дом."
	if kind == "gate" and pivot in expedition.get("path", []):
		return "Ворота нужны разведчику."
	var spec: Resource = rules.buildings[kind]
	if spec.role != "":
		var left := slots(kind) - int(spec.slots)
		var to_remove := maxi(0, workers[spec.role] - left)
		var candidates := []
		for p in people.roster:
			if p.role == spec.role and p.duty == "":
				candidates.append(p)
		if candidates.size() < to_remove:
			return "Дождитесь возвращения работника."
		for i in to_remove:
			people.change(candidates[i], "")
	_erase(pivot)
	var refund := floori(spec.wood * 0.5)
	wood += refund
	_note("Здание разобрано. Возвращено дерева • %d." % refund)
	return ""


func assign_person(id: int, role: String) -> String:
	var p := people.person(id)
	if result != "" or not p or (role != "" and role not in POSTS):
		return "Назначение недоступно."
	if p.duty != "":
		return "Сначала дождитесь окончания задания."
	if p.role == role:
		return "Житель уже на этом посту."
	if role != "":
		if not p.ready():
			return "Сначала дождитесь выздоровления или снимите изоляцию."
		var kind: String = POSTS[role]
		if workers[role] >= slots(kind):
			return "Нет мест. Нужна постройка «%s»." % rules.buildings[kind].title
	people.change(p, role)
	return ""


func assign(role: String, delta: int) -> String:
	if role not in POSTS or absi(delta) != 1:
		return "Назначение недоступно."
	var p := people.pick("" if delta > 0 else role)
	if not p:
		return "Свободных жителей нет." if delta > 0 else "Нет работников на посту."
	return assign_person(p.id, role if delta > 0 else "")


func set_pair(id: int, other: int) -> String:
	var p := people.person(id)
	var q := people.person(other)
	if result != "" or not p or (other != 0 and not q) or p == q:
		return "Выберите двух разных жителей."
	for person in [p, q, people.person(p.friend), people.person(q.friend) if q else null]:
		if person and person.duty != "":
			return "Дождитесь окончания задания напарников."
	if q:
		people.link(p, q)
		_note("%s и %s стали напарниками." % [p.title, q.title])
	else:
		people.unlink(p)
		_note("%s теперь действует самостоятельно." % p.title)
	return ""


func isolate(id: int) -> String:
	var p := people.person(id)
	if result != "" or not p or p.duty != "":
		return "Житель занят."
	p.isolated = not p.isolated
	p.quarantine = 0
	if p.isolated:
		p.adjust(-6)
	_note(("%s на карантине." if p.isolated else "%s возвращается из изоляции.") % p.title)
	return ""


func _add_person() -> People.Resident:
	var p := people.add()
	arrivals += 1
	_note("В городе новый житель • %s." % p.title, true)
	return p


func invite() -> String:
	if result != "" or not on_duty("host"):
		return "Нужен трактирщик на посту."
	if day < next_invite:
		return "Следующий приём в трактире с %d-го дня." % next_invite
	if population >= housing():
		return "Нужен ещё один жилой дом."
	if food < rules.recruit_food:
		return "Не хватает еды для приёма."
	food -= rules.recruit_food
	next_invite = day + 2
	var p := _add_person()
	if controller.identity() == "Культ" and _hazards.randf() < 0.35:
		p.oath = true
		watch.converts += 1
		_note("Среди постояльцев оказался сторонник тайного круга!", true)
	return ""


func _lose(p: People.Resident, cause: String) -> void:
	if not p or p not in people.roster:
		return
	if p.duty == "scout":
		_return_party()
	elif p.id == watch.worker:
		watch.finish()
	elif p.id == studies.analyst:
		studies.reset()
		_note("Работу в библиотеке пришлось прервать.", true)
	if p.oath:
		watch.converts -= 1
	losses += 1
	people.remove(p)
	suspects.erase(p.id)
	_note("Потерян житель • %s. %s" % [p.title, cause], true)


func _return_party() -> void:
	for id in expedition.get("party", []):
		var member := people.person(id)
		if member:
			member.duty = ""
	expedition.clear()


func repair_day() -> int:
	return last_repair_day + rules.repair_days if last_repair_day else 1


func repair() -> String:
	if result != "" or hp >= rules.castle_hp:
		return "Замок цел."
	if day < repair_day():
		return "Следующий ремонт на %d-й день." % repair_day() if repair_day() <= rules.days else "До конца обороны ремонт недоступен."
	if wood < rules.repair_cost:
		return "Не хватает дерева для ремонта."
	wood -= rules.repair_cost
	var restored := mini(rules.castle_hp - hp, rules.repair_hp)
	hp += restored
	last_repair_day = day
	_note("Ремонт • +%d прочности за %d дерева." % [restored, rules.repair_cost])
	return ""


func next_arrival_day() -> int:
	var period: int = rules.arrival_days * rules.ticks_per_day
	var next: int = tick - tick % period + period
	return 1 + floori(float(next) / rules.ticks_per_day) if next < end_tick else 0


func arrival_blocker() -> String:
	if population >= housing():
		return "Нет свободного жилья"
	if hunger:
		return "В городе голод"
	if food < maxi(rules.arrival_reserve, rules.arrival_food):
		return "Не хватает еды"
	if population >= rules.population and income().x + 0.0001 < rules.ration:
		return "Нужно больше фермеров"
	return ""


func _amount(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else String.num(value, 2).replace(".", ",")


func lose_stock(provisions: float, timber: float) -> String:
	var factor := 0.4 if buildings.values().has("storage") else 1.0
	var a := minf(food, snappedf(provisions * factor, 0.01))
	var b := minf(wood, snappedf(timber * factor, 0.01))
	food -= a
	wood -= b
	return "Потери • %s еды, %s дерева.%s" % [_amount(a), _amount(b), " Склад спас часть запасов." if factor < 1 else ""]


func _dawn() -> void:
	if tick % rules.ticks_per_day != 0 or tick >= end_tick:
		return
	if (day - 1) % rules.arrival_days == 0 and arrival_blocker().is_empty():
		food -= rules.arrival_food
		_add_person()
	var bonus := mini(2, on_duty("priest")) * 3 + mini(1, on_duty("host")) * 2
	bonus += 2 if studies.learned("mirror") else 0
	people.dawn(bonus)
	for i in on_duty("medic"):
		var healed := people.treatment()
		if not healed:
			break
		_note("Лазарет • %s снова в строю." % healed.title, true)
	armed = on_duty("smith") > 0 and wood >= rules.weapon_wood
	if armed:
		wood -= rules.weapon_wood
		_note("Кузнец укрепил оружие до рассвета за %d дерева." % rules.weapon_wood)
	var event := investigation.incident(rules)
	if not event.is_empty():
		_note("%s. %s" % [event.title, lose_stock(event.food, event.wood)], true)


func _feed() -> void:
	var change := income()
	food = snappedf(food + change.x, 0.01)
	wood = snappedf(wood + change.y, 0.01)
	if food >= 0:
		hunger = 0
		return
	food = 0
	hunger += 1
	people.morale(-4)
	if hunger < rules.hunger_grace:
		_note("Голод! Поставьте фермеров на работу.", true)
		return
	hunger = 0
	var victim := people.pick("")
	if not victim:
		for p in people.roster:
			if p.role != "farmer" and p.duty == "":
				victim = p
				break
	_lose(victim if victim else people.roster.back(), "В городе голод.")


func quarantine_time() -> int:
	var duration := 9
	if prepared == "Заражение":
		duration -= 3
	if studies.learned("water"):
		duration -= 3
	return mini(rules.illness_ticks, duration)


func _health() -> void:
	for p in people.roster.duplicate():
		if p.wound > 0:
			p.wound -= 1
			if not p.wound:
				p.adjust(4)
				_note("Рана зажила • %s." % p.title)
		if p.recovery > 0:
			p.recovery -= 1
		if p.sickness <= 0:
			continue
		p.sickness -= 1
		if p.isolated:
			p.quarantine += 1
		if p.isolated and p.quarantine >= quarantine_time():
			p.quarantine = 0
			p.sickness = 0
			p.recovery = 12
			p.isolated = false
			_note("Карантин помог • %s возвращается к работе." % p.title, true)
		elif p.sickness <= 0:
			_lose(p, "Болезнь оказалась смертельной.")


func study_time(topic: String) -> int:
	if topic == "pitch" and resin > 0:
		return 2
	return Studies.TECH[topic][3]


func study(topic: String, clue := -1) -> String:
	if result != "" or studies.eta:
		return "Исследование сейчас недоступно."
	var cost: int = rules.analyze_wood
	var length: int = 1 if studies.learned("lore") else rules.analyze_ticks
	if clue >= 0:
		if clue >= investigation.reports.size() or investigation.reports[clue].detail != "":
			return "Выберите улику без экспертного заключения."
	else:
		var blocker := studies.blocked(topic)
		if blocker != "":
			return blocker
		cost = Studies.TECH[topic][2]
		length = study_time(topic)
	var worker := people.pick("scholar")
	if not worker:
		return "Постройте библиотеку и назначьте учёного."
	if wood < cost:
		return "Не хватает дерева для работы."
	if tick + length > end_tick:
		return "До конца обороны работа не завершится."
	wood -= cost
	if clue < 0 and topic == "pitch" and resin:
		resin -= 1
	studies.start(topic, worker.id, length, clue)
	worker.duty = studies.job
	_note("Учёный проверяет улику." if clue >= 0 else "Начато исследование • " + Studies.TECH[topic][0])
	return ""


func _advance_study() -> void:
	if not studies.eta:
		return
	studies.eta -= 1
	if studies.eta:
		return
	var researcher := people.person(studies.analyst)
	if researcher:
		researcher.duty = ""
		researcher.adjust(4)
	if studies.job == "analysis":
		investigation.analyze(studies.report)
		_note("Экспертиза готова • " + investigation.reports[studies.report].title, true)
	else:
		studies.completed.append(studies.topic)
		if studies.topic == "craft":
			for cell in grid.durability:
				grid.durability[cell] += 20
		_note("Изучено • " + Studies.TECH[studies.topic][0], true)
	studies.reset()


func _release(amount: int) -> int:
	return watch.release(people.unbind(amount))


func inquiry_delay() -> int:
	return maxi(rules.inquiry_ticks, ceili(watch_delay() * 2.0 / 3.0))


func send_watch(task: String, subject := 0) -> String:
	if result != "" or task not in ["patrol", "inspect"]:
		return "Приказ недоступен."
	if watch.wait_ticks(tick):
		return "Дозор ещё занят."
	var member := people.pick("warrior")
	var interval := watch_delay()
	if task == "patrol":
		if subject != 0:
			return "Для патруля не выбирают жителя."
		if not member:
			return "Нужен воин у ворот."
		if food < rules.patrol_food:
			return "Не хватает еды для патруля."
		food -= rules.patrol_food
		watch.start(task, member, rules.patrol_ticks, tick + interval)
		_note("Патруль вышел на улицы. У ворот на одного воина меньше.")
	else:
		var target := people.person(subject)
		var length: int = rules.inquiry_ticks if subject else rules.inspection_ticks
		var cost: int = rules.inquiry_wood if subject else rules.inspection_wood
		if subject and (not target or target.duty != ""):
			return "Житель сейчас недоступен."
		if tick + length > end_tick:
			return "Проверка не завершится до конца обороны."
		member = null
		for role in ["hunter","warrior"]:
			for worker in people.roster:
				if worker.role == role and worker.ready() and worker.id != subject:
					member = worker
					break
			if member:
				break
		if not member:
			return "Проверку должен вести другой охотник или воин."
		if wood < cost:
			return "Не хватает дерева для проверки."
		wood -= cost
		watch.subject = subject
		watch.start(task, member, length, tick + (inquiry_delay() if target else interval))
		if target:
			_note("Личная проверка • %s. Ведёт %s." % [target.title,member.title])
		else:
			_note("Проверку жителей ведёт %s." % member.title)
	return ""


func watch_delay() -> int:
	return maxi(1, rules.watch_interval - (3 if studies.learned("signal") else 0))


func _advance_watch() -> void:
	if watch.eta <= 0:
		return
	watch.eta -= 1
	if watch.eta > 0:
		return
	if watch.order == "inspect":
		if watch.subject:
			var target := people.person(watch.subject)
			suspects.erase(watch.subject)
			if not target:
				_note("Проверку прервали. Жителя больше нет в городе.", true)
			elif target.oath:
				target.oath = false
				target.adjust(8)
				target.loyalty = mini(100, target.loyalty + 25)
				watch.release(1)
				_note("Личная проверка • с жителя %s снята клятва." % target.title, true)
			else:
				target.adjust(-6)
				target.loyalty = maxi(0, target.loyalty - 8)
				_note("Подозрения не подтвердились • %s. Дух −6, лояльность −8." % target.title, true)
		elif _release(1):
			_note("Проверка сняла клятву. Осталось под влиянием — %d." % watch.converts, true)
		else:
			_note("Проверка завершена. Среди жителей нет завербованных.", true)
	else:
		_note("Патруль вернулся без происшествий.")
	people.person(watch.worker).duty = ""
	watch.finish()


func _intrigue(action: String) -> void:
	if action == "oath" and watch.exposed:
		_note("После облавы на массовую клятву никто не пришёл.", true)
		return
	var guard := people.person(watch.worker)
	if watch.intercept():
		guard.duty = ""
		guard.adjust(6)
		_note("Патруль пресёк диверсию." if action == "sabotage" else "Патруль сорвал вербовку.", true)
		return
	watch.alarm_tick = tick
	if action == "sabotage":
		var timber := wood >= food
		watch.alarm = "lodge" if timber else "farm"
		var losses_text := lose_stock(0 if timber else rules.sabotage_food, rules.sabotage_wood if timber else 0)
		_note("Диверсия! " + losses_text + " Дозор — G.", true)
		return
	watch.alarm = "castle"
	var before := watch.converts
	for n in (2 if action == "oath" else 1):
		var victim: People.Resident
		for p in people.roster:
			if not p.oath and not p.isolated and p.duty != "scout" and (not victim or people.resolve(p) < people.resolve(victim)):
				victim = p
		if victim:
			victim.oath = true
			watch.converts += 1
	if watch.converts == before:
		_note("На встречу никто не пришёл.", true)
		return
	var event := "Массовая клятва!" if action == "oath" else "Житель дал тайную клятву."
	_note("%s Под влиянием %d. Город падёт при %d." % [event, watch.converts, watch.majority(population)], true)
