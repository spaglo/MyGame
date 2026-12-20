extends "res://tests/suite.gd"

# Длинные серии с нестандартными решениями. Проверяем состояние на каждом такте,
# в том числе после потери работника, смены ролей и перекладки проходов.
var rng := RandomNumberGenerator.new()
var actions := 0
var turns := 0


func _initialize() -> void:
	var count := 25
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--count="):
			count = maxi(1,arg.get_slice("=",1).to_int())
	for enemy in Plan.IDS:
		var controller: Resource = load("res://data/"+enemy+".tres")
		for n in count:
			rng.seed = n ^ 0x5EED
			var g := Game.new(Game.DEFAULT_RULES,controller,null,n)
			var strategy := Plan.new(g,"base",enemy)
			strategy.opening()
			var slots := g.grid.city_cells
			var state := "%s %d" % [enemy,n]
			while g.result == "":
				for i in rng.randi_range(1,4):
					_random_action(g,slots)
					actions += 1
				if g.tick%5 == 0:
					_check_grid(g,state)
				g.step()
				turns += 1
				invariant(g,state)
				_check_jobs(g,state)
				if failures or g.tick > g.end_tick:
					done("Stress")
					return
			_check_grid(g,state)
			check(g.tick <= g.end_tick and not g.result.is_empty(),state + " • итог")
	print("Random games=", count*Plan.IDS.size()," turns=",turns," commands=",actions)
	done("Stress")


func _pick(options: Array):
	return options[rng.randi_range(0,options.size()-1)]


func _random_action(g: Game, land: Array) -> void:
	var p: Game.People.Resident = _pick(g.people.roster)
	var cell: Vector2i = _pick(land)
	var kind: String = _pick(Game.KINDS)
	var label: String = _pick(Array(g.rules.hypotheses)+["","Сомнение"])
	match rng.randi_range(0,23):
		0,1: g.build(kind,cell)
		2: g.demolish(cell)
		3: g.build_wall(cell,cell+Vector2i.RIGHT*rng.randi_range(0,4))
		4: g.build("gate",cell)
		5: g.reinforce(cell)
		6,7: g.assign_person(p.id,_pick(Game.POSTS.keys()+[""]))
		8: g.set_pair(p.id,0 if p.friend else _pick(g.people.roster).id)
		9: g.isolate(p.id)
		10,11: g.dispatch(p.id,rng.randi_range(0,4),p.friend>0)
		12: g.send_watch("inspect",p.id if rng.randf()<0.5 else 0)
		13: g.send_watch("patrol")
		14: g.invite()
		15: g.study(_pick(Game.Studies.TECH.keys()))
		16: g.study("",rng.randi_range(0,g.investigation.reports.size()))
		17: g.tag_report(rng.randi_range(0,g.investigation.reports.size()),label)
		18: g.set_hypothesis(label)
		19: g.counter()
		20: g.block_trail()
		21: g.repair()
		22: g.assign("farmer",1)
		23: g.assign("lumberjack",1)


func _check_grid(g: Game, context: String) -> void:
	var area := 0
	for pivot in g.buildings:
		var kind: String = g.buildings[pivot]
		var cells := g.grid.footprint(pivot,kind)
		area += cells.size()
		for point in cells:
			check(g.grid.anchor(point)==pivot and g.in_city(point),context+" • целое здание")
		check((pivot in g.grid.durability) == (kind in Grid.FORTS),context+" • укрепление")
	check(area == g.grid.occupied.size(),context+" • нет наложений")
	for cell in g.expedition.get("path",[]):
		check(not g.grid.paths.is_point_solid(cell),context+" • проходимая вылазка")
	for unit in g.undead.units:
		check(unit.power > 0 and unit.step >= 0 and unit.step+1 < unit.path.size() and unit.path.back()==g.castle_cell, context+" • боевой путь")


func _check_jobs(g: Game,context: String) -> void:
	var names := {}
	for p in g.people.roster:
		check(p.id not in names and p.loyalty >= 0 and p.loyalty <= 100 and p.mood >= 0 and p.mood <= 100,context+" • личность")
		names[p.id]=true
		match p.duty:
			"scout": check(p.id in g.expedition.get("party",[]),context+" • разведка")
			"research","analysis": check(g.studies.analyst==p.id,context+" • библиотека")
			"patrol","inspect": check(g.watch.worker==p.id,context+" • дозор")
	for role in g.workers:
		var n := 0
		for p in g.people.roster:
			if p.role==role: n+=1
		check(n==g.workers[role],context+" • число работников "+role)
	check(g.population<=g.housing() and g.population==g.rules.population+g.arrivals-g.losses,context+" • население")
