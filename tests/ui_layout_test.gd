extends "res://tests/suite.gd"

var s
var seen := {}
var screens := 0


func _initialize() -> void:
	call_deferred("_run")


func _warn_once(issue: String) -> void:
	if not seen.has(issue):
		seen[issue]=true
		check(false,issue)


func _validate(panel: Control) -> void:
	screens+=1
	var buttons := []
	for child in panel.get_children():
		if not child is Control or not child.is_visible_in_tree():
			continue
		var frame: Rect2 = child.get_rect()
		var tag := str(panel.name) + " / " + str(child.name)
		if child is Button:
			for previous in buttons:
				if previous.get_rect().intersects(frame):
					_warn_once("Пересечение кнопок • " + tag+" и "+str(previous.name))
			buttons.append(child)
			check(child.pressed.get_connections().size()==1,"Нет команды "+tag)
		if frame.end.x > panel.size.x or frame.end.y > panel.size.y or frame.position.x < 0 or frame.position.y < 0:
			_warn_once("За пределами панели • %s • %s" % [tag,frame])
		if child is Label:
			var font: Font = child.get_theme_font("font")
			var pt: int = child.get_theme_font_size("font_size")
			if child.autowrap_mode == TextServer.AUTOWRAP_OFF:
				for line in child.text.split("\n"):
					var width := font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
					if width > frame.size.x + 1:
						_warn_once("Строка длиннее поля на %d • %s • %s" % [width-frame.size.x,panel.name,line])
			else:
				var count: int = child.get_line_count()
				var shown: int = child.get_visible_line_count()
				if count > shown:
					_warn_once("Видно %d/%d строк • %s • %s" % [shown,count,panel.name,child.text])


func _screen(id: String) -> void:
	s._action(id)
	await process_frame
	var panel: Control = s.hud.get_node("Shade/"+id.to_pascal_case())
	_validate(panel)
	check(panel.visible and Rect2(Vector2.ZERO,s.hud.size).encloses(panel.get_global_rect()),"Окно помещается • "+id)


func _run() -> void:
	s = Main.instantiate()
	root.add_child(s)
	s.set_process(false)
	await process_frame
	s._fixed_enemy="cult"
	s._restart(19)
	var g: Game=s.game
	g.wood=700
	g.food=700
	for id in ["catalog","dossier","roster","research","expedition","watch","help","journal"]:
		await _screen(id)
	s._cancel()
	Plan.new(g,"base","cult").opening()
	for kind in Plan.PLOTS:
		if kind not in Game.QUICK:
			var error:=g.build(kind,plot(g,kind))
			check(error.is_empty(),kind+error)
	g.build("wall",g.castle_cell+Vector2i(-3,6))
	g.build("gate",g.castle_cell+Vector2i(-2,6))
	for i in 10: g._add_person()
	for role in Game.POSTS:
		if g.workers[role]==0:
			g.assign(role,1)
	s.forest.refresh()
	s._refresh()
	for pivot in g.buildings:
		s._click_map(pivot)
		await process_frame
		_validate(s.hud.get_node("Shade/Building"))
		s._cancel()
	for i in Game.KINDS.size():
		s.hud.get_node("Shade/Catalog").index=i
		await _screen("catalog")
	g.set_pair(1,2)
	g.people.person(1).sickness=14
	g.suspects.append(1)
	await _screen("roster")
	for p in g.people.roster:
		s._action("pick:resident:%d"%p.id)
		await process_frame
		_validate(s.hud.get_node("Shade/Roster"))
	for i in 9:
		s.hud.get_node("Shade/Research").index=i
		await _screen("research")
	for i in 5:
		s.hud.get_node("Shade/Expedition").site=i
		await _screen("expedition")
	s._cancel()
	for label in g.rules.hypotheses:
		for i in Layout.SITES.size():
			var effort := {"site":i, "trace":{}, "path":g.grid.route(i),"expert":true,
				"role":"warrior", "skills":Game.Evidence.SPECIALISTS[i], "name":"Мирослава и Ярослав"}
			var item := g.investigation.record(effort,label,g.tick)
			item.rumour="Упоминались Мирослава и Ярослав."
			var idx:=g.investigation.reports.size()-1
			guess(g,label,idx)
			g.prepared="Заражение" if label!="Заражение" else "Некромант"
			await _screen("dossier")
			s._action("pick:compare:1")
			await process_frame
			_validate(s.hud.get_node("Shade/Dossier"))
	var no_skill := {"site":1,"trace":{"title":"Старая тропа","description":"Дожди смыли следы."},"path":g.grid.route(1),"role":"farmer", "name":"Савва", "expert":false,"skills":[]}
	g.investigation.record(no_skill,"Культ",1)
	await _screen("dossier")
	s._cancel()
	g.result="loss"
	g.log.push_front("Из-за паники жители покинули город.")
	s.hud.overlay="end"
	s._refresh()
	await process_frame
	_validate(s.hud.get_node("Shade/End"))
	await _screen("dossier")
	print("Dialog states=",screens)
	s.queue_free()
	await process_frame
	done("Layout")
