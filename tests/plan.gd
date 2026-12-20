extends RefCounted

# Сценарий испытаний. Угрозу и метки задаёт автор сценария до старта.
# Скрипт не входит в поставку игры. Он не распознаёт текст улик.
const Game = preload("res://sim/game.gd")
const Layout = preload("res://sim/layout.gd")
const IDS := ["necromancer", "cult", "predator", "plague", "swarm", "witch"]
const PLANS := ["base", "garrison", "mistake", "investigate", "adapt", "revise", "delay"]
const PLOTS := {
	"farm":Vector2i(-4, 0), "lodge":Vector2i(3, 0), "barracks":Vector2i(0, 4),
	"hunting_lodge":Vector2i(0, -4), "tower":Vector2i(-4, -4), "forge":Vector2i(4, -4),
	"chapel":Vector2i(3, 4), "infirmary":Vector2i(-4, 4), "library":Vector2i(-7, 0),
	"house":Vector2i(0, 7), "tavern":Vector2i(0, -7), "storage":Vector2i(7, 0),
}
var commands: Array[Array] = []
var recording := false
var g: Game
var plan: String
var label: String
var variant: String
var attempts := 0
var repairs := 0
var spent := 0
var first_answer := -1
var failure := ""
var observed := 0


func _init(model: Game, strategy: String, answer: String, record := false) -> void:
	g = model
	plan = strategy
	variant = answer
	label = g.rules.hypotheses[IDS.find(answer)]
	recording = record


func _save(command: Array) -> void:
	if recording:
		commands.append([g.tick] + command)


func _build(kind: String, pivot := Vector2i.ZERO) -> bool:
	var cell: Vector2i = g.castle_cell + (PLOTS[kind] if pivot == Vector2i.ZERO else pivot)
	if g.buildings.get(cell) == kind:
		return true
	if g.build(kind, cell) == "":
		_save(["build", kind, cell.x, cell.y])
		return true
	return false


func _staff(role: String, n: int) -> void:
	var total := mini(n, g.slots(Game.POSTS[role]))
	while g.workers[role] < total and g.available() > 0:
		if g.assign(role, 1) != "":
			break
		_save(["inc_" + role])


func _switch(from: String, to: String) -> void:
	if g.workers[to] or g.slots(Game.POSTS[to]) == 0:
		return
	if g.available() <= 0 and g.on_duty(from) and g.assign(from, -1) == "":
		_save(["dec_" + from])
	_staff(to, 1)


func opening() -> void:
	for kind in ["farm", "lodge", "barracks"]:
		if not _build(kind):
			failure = "Не удалось поставить " + kind
	_staff("farmer", 3)
	_staff("lumberjack", 1)
	_staff("warrior", 3)
	if plan == "garrison":
		_staff("lumberjack", 2)
	else:
		_build("hunting_lodge")
		_staff("hunter", 1)


func _watch() -> void:
	if g.watch.wait_ticks(g.tick):
		return
	var info := g.warning()
	if info.get("kind") in ["sabotage", "recruit", "oath"] and info.departure <= g.rules.patrol_ticks and g.watch.converts < 2:
		if g.send_watch("patrol") == "":
			_save(["patrol"])
	elif g.watch.converts and g.send_watch("inspect") == "":
		_save(["inspect"])


func _explore() -> void:
	var n := g.investigation.reports.size()
	var need := n < 2 or g.investigation.files(g.investigation.hypothesis) < 2
	if need and g.expedition.is_empty() and attempts < 5:
		var site := [Layout.CITY, 3, 2, 0, 1][attempts] as int
		var scout := g.people.pick("farmer" if site == Layout.CITY else "hunter", true)
		if not scout:
			scout = g.people.pick("warrior", true)
		if scout and g.dispatch(scout.id, site) == "":
			attempts += 1
			_save(["dispatch:%d:%d:0" % [scout.id, site]])
	for i in range(observed, n):
		var mark := label
		if plan == "mistake" or (plan == "revise" and i == 0):
			mark = "Культ" if label != "Культ" else "Некромант"
		if g.tag_report(i, mark) == "":
			_save(["mark:%d:%s" % [i, mark]])
		if mark != g.investigation.hypothesis and g.set_hypothesis(mark) == "":
			_save(["theory:" + mark])
	observed = n
	var price := g.protection_price()
	if n > 0 and g.prepared != g.investigation.hypothesis and g.counter() == "":
		spent += price
		if first_answer < 0:
			first_answer = g.tick
		_save(["counter"])
	if g.warning().get("kind") == "ram" and not g.barrier and g.block_trail() == "":
		_save(["barrier"])


func _army() -> void:
	if _build("barracks", Vector2i(0, -4)):
		_staff("warrior", 6)
	_build("house")
	if _build("farm", Vector2i(-4, 4)):
		_staff("farmer", 4)
	_staff("warrior", 6)
	if _build("forge"):
		_staff("smith", 1)


func _study(topic: String) -> void:
	if g.studies.eta or g.studies.learned(topic):
		return
	if _build("library"):
		_switch("hunter", "scholar")
		if g.study(topic) == "":
			_save(["study:" + topic])


func _specialize() -> void:
	if g.prepared != label:
		return
	match variant:
		"necromancer", "swarm", "predator":
			if _build("tower"):
				_staff("archer", 1)
			var pair: Array = {"necromancer":["lore", "seal"], "swarm":["craft", "pitch"], "predator":["craft", "stakes"]}[variant]
			if g.investigation.reports.size() >= 2:
				_study(pair[0] if not g.studies.learned(pair[0]) else pair[1])
			if variant == "predator" and g.dangers.victims and _build("infirmary"):
				_staff("medic", 1)
			if g.studies.completed.size() >= 2 and _build("forge"):
				_switch("scholar", "smith")
		"cult":
			_watch()
			_build("storage")
			_build("house")
			if _build("farm", Vector2i(-4, 4)):
				_staff("farmer", 4)
			if g.tick > 20:
				_study("supply" if not g.studies.learned("supply") else "signal")
		"plague":
			if _build("infirmary"):
				_switch("warrior", "medic")
			for p in g.people.roster:
				if p.sickness and not p.isolated and g.isolate(p.id) == "":
					_save(["isolate:%d" % p.id])
			if g.tick >= 20:
				_study("supply" if not g.studies.learned("supply") else "water")
		"witch":
			if _build("chapel"):
				_switch("warrior", "priest")
			if g.tick >= 20:
				_study("lore" if not g.studies.learned("lore") else "mirror")


func orders() -> void:
	if plan == "base":
		return
	_staff("farmer", 3)
	_staff("lumberjack", 1)
	if plan == "garrison":
		_army()
	elif plan != "delay" or g.day >= 6:
		_explore()
		if plan not in ["investigate", "mistake"]:
			_specialize()
		if g.prepared == "Культ":
			_watch()
	if g.hp + g.rules.repair_hp <= g.rules.castle_hp and g.repair() == "":
		repairs += 1
		_save(["repair"])


func play() -> Dictionary:
	opening()
	while g.result == "" and failure == "":
		orders()
		g.step()
		if g.food < -0.001 or g.wood < -0.001 or g.hp < 0 or g.watch.converts > g.population or g.tick > g.end_tick:
			failure = "Нарушена граница модели"
	return {"turn":g.tick, "win":int(g.result == "win"), "hp":g.hp, "people":g.population, "losses":g.losses,
		"records":g.investigation.reports.size(), "spent":spent, "first":first_answer, "study":g.studies.completed.size(),
		"stopped":g.undead.stopped, "repairs":repairs, "error":failure}
