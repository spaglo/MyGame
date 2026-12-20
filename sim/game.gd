extends "res://sim/town.gd"

const Dangers = preload("res://sim/dangers.gd")
const ALARMS := {"brood":"Гул у опушки", "hunt":"След крупного зверя", "infect":"Опасный источник",
	"hex":"Тревожные сны", "sabotage":"Диверсия", "recruit":"Вербовка", "oath":"Массовая клятва",
	"ram":"Таран", "ritual":"Ритуал"}
var dangers := Dangers.new()
var _patrol_index := 0
var _power := 0.0
var _crackdown_used := false


func scout_route(site: int) -> Array[Vector2i]:
	return grid.route(site)


func scout_time(role: String, path: Array, id := 0) -> int:
	if path.is_empty():
		return 0
	var length := 0.0
	var trails := role == "hunter" or on_duty("hunter") > 0
	for cell in path.slice(1):
		if trails and not layout.terrain[cell]:
			length += minf(rules.trail_cost, rules.forest_cost)
		else:
			length += grid.paths.get_point_weight_scale(cell)
	var spec: Resource = rules.buildings[POSTS[role]]
	var p := people.person(id)
	var bonus := 1 if studies.learned("lore") else 0
	if p:
		bonus += int(p.trait_name == "Следопыт") + int(p.trips >= 2)
	if path.size() == 2:
		return maxi(2, 4 - bonus - int(role == "host"))
	return maxi(3, ceili(2 * length / (Layout.DIV * spec.scouting)) - bonus)


# Прогноз по текущим ставкам. Смена дня, вооружения или настроения
# во время выхода может изменить фактическую недополученную добычу.
func missed_work(party: Array, duration: int) -> Dictionary:
	var missed := {"food":0.0, "wood":0.0, "guard":0, "posts":[]}
	var rates := yields_per_worker()
	for id in party:
		var resident := people.person(id)
		match resident.role:
			"farmer": missed.food += rates.x * resident.output() * duration
			"lumberjack": missed.wood += rates.y * resident.output() * duration
			"warrior": missed.guard += guard_strength()
			_: missed.posts.append(resident.role)
	return missed


func scout_profile(id: int, site: int, paired: bool) -> Dictionary:
	var p := people.person(id)
	if not p or not p.can_travel() or site < 0 or site > Layout.CITY:
		return {}
	var path := scout_route(site)
	var group := [p.id]
	var partner := people.person(p.friend)
	if paired:
		if not partner or not partner.can_travel():
			return {}
		group.append(partner.id)
	if watch.subject in group:
		return {}
	var length := scout_time(p.role, path, id)
	var expert: bool = p.role in Evidence.SPECIALISTS[site] or p.trips >= 3
	var skills: Array[String] = []
	for member in group:
		var role := people.person(member).role
		if role in Evidence.SPECIALISTS[site] and role not in skills:
			skills.append(role)
	var cost: int = (0 if site == Layout.CITY else rules.scout_food) * group.size()
	var danger: float = [1.0, 1.0, 1.5, 0.4, 0.0][site]
	var risk: float = rules.buildings[POSTS[p.role]].death_chance * danger
	if p.mood < 35:
		risk *= 1.5
	if paired:
		expert = expert or partner.role in Evidence.SPECIALISTS[site] or partner.trips >= 3
		risk *= 0.5
	risk = clampf(risk, 0.0, 1.0)
	# Риск гибели и опасность засады — два разных события.
	var names := p.title + (" и " + partner.title if paired else "")
	return {"lead":id, "role":p.role, "party":group, "paired":paired, "site":site, "name":names,
		"path":path, "risk":risk, "expert":expert, "skills":skills, "missed":missed_work(group,length), "food":cost, "duration":length, "eta":length, "reached":false}


func dispatch(id: int, site: int, paired := false) -> String:
	if result != "" or not expedition.is_empty():
		return "Дождитесь возвращения разведчика."
	if site < 0 or site > Layout.CITY:
		return "Укажите место поисков."
	var profile := scout_profile(id, site, paired)
	if profile.is_empty():
		return "Выберите здорового работника на посту и доступного напарника." if paired else "Выберите здорового работника на посту."
	if profile.path.is_empty():
		return "Нет прохода к месту поисков. Оставьте ворота или разберите здание."
	if tick + profile.duration > end_tick:
		return "До конца обороны отряд не вернётся."
	if food < profile.food:
		return "Не хватает еды для вылазки."
	food -= profile.food
	for member in profile.party:
		people.person(member).duty = "scout"
	profile.trace = investigation.next_trace()
	expedition = profile
	_note("Поиск • %s. В пути — %s." % [Layout.SITES[site], profile.name])
	return ""


func _gather_rumours() -> String:
	# У слухов нет флага истинности. Если клятва уже дана, в паре упоминаний
	# есть один её носитель. На пустом месте слухи тоже возможны.
	suspects.clear()
	if people.roster.size() < 2:
		return ""
	var start := posmod(match_number + tick, population)
	for i in population:
		var resident := people.roster[(start + i) % population]
		if resident.oath:
			suspects.append(resident.id)
			break
	for i in population:
		var resident := people.roster[(start + i) % population]
		if resident.id not in suspects:
			suspects.append(resident.id)
		if suspects.size() == 2:
			break
	suspects.sort()
	return "В разговорах упоминались %s и %s. Проверить можно в списке жителей (R)." % [
		people.person(suspects[0]).title, people.person(suspects[1]).title]


func _advance_scout() -> void:
	if expedition.is_empty():
		return
	expedition.eta -= 1
	var lead := people.person(expedition.lead)
	if not expedition.reached and expedition.eta * 2 <= expedition.duration:
		expedition.reached = true
		if _risk.randf() < expedition.risk:
			_lose(lead, "Гибель в разведке. Участок можно проверить снова.")
			return
		if controller.identity() == "Хищник" and dangers.ambushed(self):
			return
		if (expedition.site != Layout.CITY and expedition.trace.is_empty()
				and _ambush.randf() < rules.discovery_chance and controller.try_ambush(tick, rules)):
			_spawn_enemy(expedition.path.back(), true)
	if expedition.eta > 0:
		return
	var before := investigation.reports.size()
	var report := investigation.record(expedition, controller.identity(), tick)
	var repeat := before == investigation.reports.size()
	var supplies := ""
	if expedition.site == Layout.CITY:
		report.rumour = _gather_rumours()
		if report.rumour != "":
			_note(report.rumour, true)
	if expedition.site == 2 and not repeat and expedition.trace.is_empty():
		wood += 9
		food += 4
		resin += 1
		supplies = " Найдены смола, 9 дерева и 4 еды."
	for id in expedition.party:
		var member := people.person(id)
		member.trips += 1
		member.adjust(6 if expedition.paired else 2)
	_return_party()
	var header := "Повторный осмотр" if repeat else "Новая улика"
	_note("%s • %s.%s" % [header, report.title, supplies], true, "Разобрать находки можно в досье (E).")


func tag_report(index: int, label: String) -> String:
	if result != "":
		return "Партия завершена."
	var previous: String = investigation.reports[index].label if index >= 0 and index < investigation.reports.size() else ""
	var error := investigation.mark(index, label, rules.hypotheses)
	if error.is_empty() and label != previous:
		var old := previous if previous != "" else "без отметки"
		var current := label if label != "" else "без отметки"
		_note("Улика «%s» • %s → %s." % [investigation.reports[index].title, old, current])
	return error


func set_hypothesis(label: String) -> String:
	if result != "":
		return "Партия завершена."
	var error := investigation.adopt(label, rules.hypotheses)
	if error.is_empty():
		_note("Рабочая версия • " + label if label != "" else "Рабочая версия снята.")
	return error


func protection_price() -> int:
	if prepared != "":
		return rules.switch_wood
	return rules.crackdown_wood if investigation.hypothesis == "Культ" else rules.ward_wood


func counter() -> String:
	var theory := investigation.hypothesis
	if result != "" or theory.is_empty() or not investigation.count(theory):
		return "Выберите улику, отметьте угрозу и примите версию."
	if prepared == theory:
		return "Эта защита уже действует."
	if on_duty("warrior") < 1:
		return "Нужен воин в городе."
	var price := protection_price()
	if wood < price:
		return "Не хватает дерева для подготовки."
	wood -= price
	prepared = theory
	watch.exposed = prepared == "Культ"
	if watch.exposed and not _crackdown_used:
		_crackdown_used = true
		_note("Облава завершена. Освобождено жителей — %d." % _release(2))
	else:
		_note("Подготовлено • %s. Потрачено дерева — %d." % [Evidence.GUIDES[prepared][0], price])
	return ""


func towers() -> Array[Vector2i]:
	var active: Array[Vector2i] = []
	var n := on_duty("archer")
	if n > 0:
		for pivot in buildings:
			if buildings[pivot] == "tower":
				active.append(pivot)
				if active.size() == n:
					break
	return active


# Сводка сообщает о наблюдаемом действии. Чужая метка не подсказывает ответ.
func warning() -> Dictionary:
	var intel := investigation.last_intel
	var info := controller.forecast(tick)
	if info.is_empty() or tick >= info.tick:
		return {}
	if watch.exposed and info.kind == "oath":
		info = controller.forecast(info.tick)
		if info.is_empty():
			return {}
	var sentinel: bool = on_duty("archer") and info.kind in ["brood","hunt","ram","ritual"] and info.tick - tick <= 12
	if not sentinel:
		if intel < 0:
			return {}
		# После двух разных изученных мест разведчик поддерживает связь
		# при выбранной версии. Проверка не сравнивает метку с тайным врагом.
		var label := investigation.hypothesis
		if label.is_empty() or investigation.count(label) == 0:
			return {}
		var continuous := investigation.files(label) >= 2
		if not continuous and controller.forecast(intel).get("tick", -1) != info.tick:
			return {}
	info.departure = info.tick - tick
	if info.has("site"):
		info.arrival = info.departure + undead.travel_time(_targets[info.site % _targets.size()])
	return info


func block_trail() -> String:
	var info := warning()
	if result != "" or info.get("kind") != "ram" or barrier:
		return "Нет подходящей цели для завала."
	if on_duty("warrior") < 1:
		return "Для завала нужен воин в городе."
	if wood < rules.barrier_wood:
		return "Не хватает дерева для завала."
	wood -= rules.barrier_wood
	barrier = true
	_note("Воины завалили тропу. Таран останется в лесу.")
	return ""


func _enemy_command(action: String) -> void:
	match action:
		"recruit", "oath", "sabotage":
			_intrigue(action)
		"brood", "hunt", "spread", "infect", "hex":
			dangers.act(self, action)
		"raise":
			_power += rules.growth * rules.cover
		"defile":
			var cell := _targets[corruption.size() % _targets.size()]
			if corruption.size() >= _targets.size():
				cell += (castle_cell - cell).sign() * Layout.DIV
			if cell not in corruption and layout.terrain.has(cell):
				corruption.append(cell)
				_note("Туман у опушки усиливает набеги." if prepared != "Некромант" else "Туман у опушки. Оберег держится.")
		"raid", "conceal":
			if _power + 0.0001 < rules.raid_threshold:
				return
			_power = maxf(0, _power - rules.raid_threshold)
			if action == "conceal":
				investigation.conceal()
				return
			_spawn_enemy(_targets[_patrol_index % _targets.size()], false)
			_patrol_index += 1
		"assault":
			var plan := controller.forecast()
			if plan.is_empty() or plan.tick != tick or _power + 0.0001 < 2 * rules.raid_threshold:
				return
			_power = maxf(0, _power - 2 * rules.raid_threshold)
			var extras := {}
			extras[plan.kind] = plan.power
			if plan.kind == "ram" and barrier:
				extras.barrier = plan.power
			var origin := _targets[plan.site % _targets.size()]
			_spawn_enemy(origin, false, extras)


func _spawn_enemy(origin: Vector2i, ambush: bool, extras: Dictionary = {}) -> void:
	if studies.learned("seal"):
		extras.counter = 14
	if not undead.spawn(origin, rules.group_damage, corruption.size() * rules.corruption_damage, extras):
		return
	if extras.has("ram"):
		_note("Завал задержал таран. Отряд идёт к воротам!" if barrier else "Из леса вышел отряд с тараном!", true)
	elif extras.has("ritual"):
		_note("Ритуал завершён. Туман несёт усиленный отряд!", true)
	else:
		_note("Засада! Отряд вышел из леса. Туман усилится позже." if ambush else "У опушки замечен отряд.", ambush)


func _advance_enemies() -> void:
	var defense := on_duty("warrior") * guard_strength()
	var shot: int = rules.tower_damage * (2 if studies.learned("pitch") else 1)
	undead.advance(defense, prepared == "Некромант", rules, grid, towers(), shot)
	for pivot in undead.broken:
		var name: String = rules.buildings[buildings[pivot]].title
		_erase(pivot)
		_note("Пролом! Разрушено укрепление • " + name, true)
	for unit in undead.resolved:
		var damage := mini(hp, unit.power)
		hp -= damage
		var message := "У ворот! Замок потерял %d прочности." % damage if damage else "Отряд остановлен."
		if damage == 0 and unit.power > 0:
			message = "Отряд добрался до руин замка."
		var detail := "Сила %d" % unit.base
		for bonus in [["туман",unit.curse], ["таран",unit.ram], ["ритуал",unit.ritual]]:
			if bonus[1]:
				detail += " + %s %d" % bonus
		for saving in [["завал",unit.barrier], ["подготовка",unit.counter], ["стены",unit.wall],
				["башни",unit.tower], ["оберег",unit.ward], ["стража",unit.guard]]:
			if saving[1]:
				detail += " − %s %d" % saving
		_note(message, false, detail + " = %d" % unit.power)
		if damage >= 30:
			people.morale(-2)


func step() -> void:
	if result != "":
		return
	alerts.clear()
	tick += 1
	_feed()
	_health()
	_advance_study()
	_advance_enemies()
	if hp > 0 and population > 0:
		_advance_scout()
	if hp > 0 and population > 0:
		_dawn()
		if tick < end_tick:
			var can_conceal := investigation.last_intel >= 0 and investigation.can_conceal()
			for command in controller.commands(tick, _power, rules, can_conceal):
				_enemy_command(command)
		_advance_watch()
	# Проверяем большинство после проверки жителей, а победу — после урона.
	panic = panic + 1 if people.average() < 20 else 0
	if hp <= 0 or population <= 0:
		result = "loss"
		_note("Замок пал." if hp == 0 else "В городе не осталось жителей.")
	elif watch.converts >= watch.majority(population):
		result = "loss"
		_note("Культ подчинил большинство жителей.")
	elif panic >= rules.panic_ticks:
		result = "loss"
		_note("Из-за паники жители покинули город.")
	elif tick >= end_tick:
		result = "win"
		_note("Город выстоял!")


func debrief(index: int, detail := false) -> String:
	if result.is_empty() or index < 0 or index >= investigation.reports.size():
		return ""
	return investigation.review(index, detail)
