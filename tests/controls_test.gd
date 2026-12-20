extends "res://tests/suite.gd"

# Повтор тех же приказов через видимые активные кнопки, начиная с пустой сцены.
# Сам тест не вызывает функций изменения симуляции у игрового экземпляра.
var scene
var clicks := 0
var completed := 0
var state := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	scene = Main.instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	for enemy in Plan.IDS:
		for case in [["base", 0], ["adapt", 1], ["revise", 3]]:
			await _replay(enemy,case[0],case[1])
			if failures:
				break
		if failures:
			break
	scene.queue_free()
	await process_frame
	print("Replays=", completed, " buttons=",clicks)
	done("Controls")


func _press(id: String) -> void:
	if failures:
		return
	var container: Control = scene.hud if scene.hud.overlay == "" else scene.hud.get_node("Shade")
	for button in container.find_children("*","Button",true,false):
		if button.get_meta("action","") == id and button.is_visible_in_tree() and not button.disabled:
			clicks += 1
			button.pressed.emit()
			return
	check(false, "%s t=%d • Нет доступной кнопки %s в %s" % [state,scene.game.tick,id,scene.hud.overlay])


func _close() -> void:
	if scene.hud.overlay != "" and scene.hud.overlay != "end":
		_press("cancel")


func _open(window: String) -> void:
	if scene.hud.overlay != window:
		_close()
		_press(window)


func _place(cmd: Array) -> void:
	_close()
	var kind: String = cmd[2]
	if kind not in Game.QUICK:
		_press("catalog")
		_press("pick:kind:%d" % Game.KINDS.find(kind))
	_press("build_"+kind)
	scene.forest.clicked.emit(Vector2i(cmd[3],cmd[4]))
	check(scene.game.grid.kind_at(Vector2i(cmd[3],cmd[4]))==kind,"Размещение • " + kind)


func _job(id: String) -> void:
	_close()
	var role := id.substr(4)
	var kind: String = Game.POSTS[role]
	if kind in Game.QUICK:
		_press(id)
	else:
		scene.forest.clicked.emit(scene.game.castle_cell+Plan.PLOTS[kind])
		_press("hire" if id.begins_with("inc_") else "fire")
		_close()


func _order(cmd: Array) -> void:
	var id: String = cmd[1]
	var parts := id.split(":")
	match parts[0]:
		"build": _place(cmd)
		"repair":
			_close()
			scene.forest.clicked.emit(scene.game.castle_cell)
			_press("repair")
		"patrol","inspect":
			_open("watch")
			_press(id)
		"dispatch":
			_open("expedition")
			_press("pick:site:"+parts[2])
			var j := 0
			for member in scene.game.people.roster:
				if member.id == int(parts[1]): break
				j += int(member.can_travel())
			var page := floori(j/6.0)
			var cur: int = scene.hud.get_node("Shade/Expedition").page
			while cur != page:
				cur += signi(page-cur)
				_press("pick:page:%d"%cur)
			_press("pick:lead:"+parts[1])
			_press(id)
		"mark","theory","counter","barrier":
			_open("dossier")
			if parts[0]=="mark":
				var page := floori((scene.game.investigation.reports.size()-1-int(parts[1]))/6.0)
				if scene.hud.get_node("Shade/Dossier").page!=page:
					_press("pick:page:%d"%page)
				_press("pick:clue:"+parts[1])
			_press(id)
		"study":
			_open("research")
			var tree := Game.Studies.BRANCHES
			for i in tree.size():
				if parts[1] in tree[i]:
					_press("pick:tech:%d" % (i*3+tree[i].find(parts[1])))
			_press(id)
		"isolate":
			_open("roster")
			var p = scene.game.people.person(int(parts[1]))
			var page := floori(scene.game.people.roster.find(p)/8.0)
			var cur: int = scene.hud.get_node("Shade/Roster").page
			while cur != page:
				cur += signi(page-cur)
				_press("pick:page:%d" % cur)
			_press("pick:resident:"+parts[1])
			_press(id)
		_:
			if id.begins_with("inc_") or id.begins_with("dec_"):
				_job(id)
			else:
				check(false,"Неизвестный приказ " + id)


func _replay(enemy: String, strategy: String, seed_number: int) -> void:
	state = "%s %s #%d" % [enemy,strategy,seed_number]
	var model := Game.new(scene.rules,load("res://data/"+enemy+".tres"),scene.layout,seed_number)
	var plan := Plan.new(model,strategy,enemy,true)
	var expected := plan.play()
	check(expected.error=="","Исходный план может быть исполнен")
	scene._fixed_enemy = enemy
	scene._restart(seed_number)
	var g: Game = scene.game
	_press("pause")
	for cmd in plan.commands:
		if failures:
			return
		if g.tick < cmd[0]:
			_close()
			scene._process((cmd[0]-g.tick)*g.rules.tick_seconds)
			await process_frame
		check(g.tick == cmd[0], state + " • время команды")
		_order(cmd)
		if failures:
			return
		if clicks%13==0:
			await process_frame
	_close()
	scene._process((g.end_tick-g.tick)*g.rules.tick_seconds)
	await process_frame
	check(g.tick==expected.turn and g.result==model.result and g.hp==model.hp and g.population==model.population, state + " • исход партии совпал")
	check(g.investigation.reports==model.investigation.reports and g.studies.completed==model.studies.completed, state+" • улики и исследования")
	check(g.journal==model.journal and g.food==model.food and g.wood==model.wood, state+" • идентичные журнал и экономика")
	check(scene.hud.overlay=="end" and enemy!="" and model.controller.identity() in scene.hud.get_node("Shade/End/Seed").text, state+" • итог на экране")
	if strategy=="adapt":
		check(g.result=="win",state+" • достижима победа по плану")
	_press("dossier")
	if not g.investigation.reports.is_empty():
		_press("pick:compare:1")
		_press("pick:focus:%d" % scene.hud.get_node("Shade/Dossier").index)
	_press("cancel")
	_press("journal")
	_press("cancel")
	_press("replay")
	check(scene.game.tick==0 and scene.game.investigation.reports.is_empty() and scene.game.prepared=="" and scene.game.match_number==seed_number,"Сброс "+state)
	completed+=1
	await process_frame
