extends RefCounted

const Town = preload("res://sim/town.gd")
const People = preload("res://sim/people.gd")
const Layout = preload("res://sim/layout.gd")

var mark_tick := -1
var mark := ""
var infestations := 0
var victims := 0
var attacks := 0
var spells := 0


func _pick(g: Town, healthy := false) -> People.Resident:
	var options := []
	for p in g.people.roster:
		if p.isolated or p.duty != "":
			continue
		if healthy and (p.sickness or p.recovery):
			continue
		options.append(p)
	return null if options.is_empty() else options[g._hazards.randi_range(0, options.size() - 1)]


func _bite(g: Town, p: People.Resident) -> void:
	if not p:
		return
	if p.wound:
		g._lose(p, "Повторная атака зверя.")
		return
	p.wound = 12
	p.adjust(-12)
	victims += 1
	g._note("Ранение • %s. Нужен отдых или лекарь." % p.title, true)


func ambushed(g: Town) -> bool:
	var trip := g.expedition
	if trip.site == Layout.CITY:
		return false
	var chance := 0.62 if trip.site == 2 else 0.38
	if trip.paired:
		chance *= 0.38
	if g.prepared == "Хищник":
		chance *= 0.25
	if g.studies.learned("stakes"):
		chance *= 0.55
	if g._hazards.randf() >= chance:
		return false
	var target := g.people.person(trip.lead)
	g._return_party()
	g._note("На тропе засада. Отряд вернулся без улики.", true)
	_bite(g, target)
	return true


func _infect(g: Town, p: People.Resident) -> void:
	if not p:
		return
	p.sickness = g.rules.illness_ticks
	p.quarantine = 0
	p.adjust(-6)
	infestations += 1
	g._note("Лихорадка • %s. Осмотрите жителей (R)." % p.title, true)


func _spread(g: Town) -> void:
	var carriers := []
	for p in g.people.roster:
		if p.sickness and not p.isolated and p.duty == "":
			carriers.append(p)
	if carriers.is_empty():
		return
	var chance := 0.85
	if g.studies.learned("water"):
		chance *= 0.6
	if g.prepared == "Заражение":
		chance *= 0.32
	for carrier in carriers:
		if g._hazards.randf() > chance:
			continue
		var candidate: People.Resident
		for p in g.people.roster:
			if p.isolated or p.sickness or p.recovery or p.duty != "":
				continue
			if p.id == carrier.friend:
				candidate = p
				break
			if p.role == carrier.role:
				candidate = p
		_infect(g, candidate if candidate else _pick(g, true))


func _curse(g: Town) -> void:
	spells += 1
	var fear := 17 - mini(2, g.on_duty("priest")) * 4
	if g.studies.learned("mirror"):
		fear -= 5
	var protected := g.prepared == "Ведьма"
	if protected:
		fear = ceili(fear * 0.35)
	g.people.morale(-maxi(1, fear))
	g.curse_until = g.tick + (2 if protected else 5)
	var loss := 3 if protected else 9
	var outcome := g.lose_stock(loss, 0) if spells % 2 else g.lose_stock(0, loss)
	if spells % 2:
		g.investigation.conceal(true)
	g._note("Порча! Настроение −%d. Добыча временно упала." % fear, true, outcome)


func _brood(g: Town, entry: Dictionary) -> void:
	attacks += 1
	var sites := g.layout.sites
	var base: int = entry.source % sites.size()
	var nest := sites[base]
	var direction := (g.castle_cell - nest).sign()
	var advance := mini(2, floori((attacks - 1) / 3.0))
	for step in advance:
		var next := nest + direction * Layout.DIV
		if g.layout.terrain.has(next) and not g.in_city(next):
			nest = next
	if nest not in g.nests:
		g.nests.append(nest)
	var count := mini(7, 2 + ceili(attacks * 0.6))
	var burn := 0
	if g.prepared == "Рой":
		count -= 1
		burn = 10
	if g.studies.learned("pitch"):
		count -= 1
	var sent := 0
	for i in maxi(count, 1):
		var origin: Vector2i = nest if i % 2 == 0 else sites[(base + i) % sites.size()]
		var offset := Vector2(6 * (i % 3 - 1), 4 * (i % 2))
		if g.undead.spawn(origin, 31 + 5 * attacks, 0, {"kind":"beetle", "counter":burn, "offset":offset}):
			sent += 1
	g._note("Гул у опушки. Из гнёзд вышло отрядов • %d." % sent, true)


func act(g: Town, action: String) -> void:
	if action == "spread":
		_spread(g)
		return
	var entry := g.controller.forecast(g.tick - 1)
	if entry.get("kind") != action:
		return
	mark_tick = g.tick
	mark = action
	match action:
		"brood":
			_brood(g, entry)
		"hunt":
			attacks += 1
			var target: Vector2i = g.layout.sites[entry.source % g.layout.sites.size()]
			var trap := (35 if g.prepared == "Хищник" else 0) + (28 if g.studies.learned("stakes") else 0)
			g.undead.spawn(target, 64 + 11 * attacks, 0, {"kind":"beast", "counter":trap})
			g._note("Зверь у опушки! Приближается к воротам.", true)
			if not trap and g._hazards.randf() < 0.7:
				_bite(g, _pick(g))
		"infect":
			if g.prepared != "Заражение" or entry.number % 2:
				_infect(g, _pick(g, true))
			else:
				g._note("Кордону удалось остановить заражение.", true)
		"hex":
			_curse(g)
