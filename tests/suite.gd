extends SceneTree

const Game = preload("res://sim/game.gd")
const Layout = preload("res://sim/layout.gd")
const Grid = preload("res://sim/grid.gd")
const Peace = preload("res://sim/enemy_controller.gd")
const Plan = preload("res://tests/plan.gd")
const Main = preload("res://main.tscn")
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func done(suite: String) -> void:
	print("%s checks=%d failures=%d" % [suite, checks, failures])
	quit(int(failures != 0))


func advance(g: Game, n: int) -> void:
	for i in n:
		g.step()


func town(key := "", number := 0, setup := true) -> Game:
	var enemy: Peace = Peace.new() if key == "" else load("res://data/" + key + ".tres")
	var rules := Game.DEFAULT_RULES.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	rules.incident_chance = 0.0
	rules.discovery_chance = 0.0
	for spec in rules.buildings.values():
		spec.death_chance = 0.0
	var g := Game.new(rules, enemy, null, number)
	if setup:
		Plan.new(g, "base", key if key != "" else "swarm").opening()
	return g


func plot(g: Game, kind: String) -> Vector2i:
	return g.castle_cell + Plan.PLOTS[kind]


func search(g: Game, site: int, role := "hunter", pair := false) -> void:
	var p := g.people.pick(role, true)
	check(p != null, "Есть разведчик " + role)
	if p:
		var error := g.dispatch(p.id, site, pair)
		check(error == "", "Отряд вышел • " + error)
		if error == "":
			advance(g, g.expedition.duration)


func guess(g: Game, label: String, index := 0) -> void:
	check(g.tag_report(index, label) == "", "Ручная пометка • " + label)
	check(g.set_hypothesis(label) == "", "Принята версия • " + label)


func invariant(g: Game, context: String) -> void:
	var count := 0
	var oaths := 0
	var busy := 0
	for p in g.people.roster:
		count += int(not p.role.is_empty())
		oaths += int(p.oath)
		busy += int(not p.duty.is_empty())
		if p.friend:
			var partner := g.people.person(p.friend)
			check(partner != null and partner.friend == p.id and p.id != partner.id, "Симметричная связь " + context)
	var jobs := 0
	for role in g.workers:
		check(g.workers[role] <= g.slots(Game.POSTS[role]), "Вместимость " + context)
		jobs += g.workers[role]
	check(count == jobs and oaths == g.watch.converts, "Люди и рабочие места " + context)
	check(busy == g.expedition.get("party", []).size() + int(g.watch.eta > 0) + int(g.studies.eta > 0), "Один человек на одно задание " + context)
	check(g.food >= -0.001 and g.wood >= -0.001 and g.hp >= 0, "Ресурсы " + context)
