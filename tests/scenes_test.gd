extends "res://tests/suite.gd"

const Farm = preload("res://actors/buildings/farm.tscn")
var s
var pixels := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	s = Main.instantiate()
	root.add_child(s)
	await process_frame
	s.set_process(false)
	var sorted := {}
	for seed_number in 60:
		s._fixed_enemy = ""
		s._restart(seed_number)
		sorted[s.game.controller.identity()] = true
		if seed_number%5 == 0:
			await process_frame
	check(sorted.size()==6, "Случайный выбор включает шесть противников")
	s._fixed_enemy = "swarm"
	s._restart(1)
	await process_frame
	var g: Game = s.game
	check(g.controller.identity()=="Рой" and s.hud.paused and s.elapsed==0, "Явный выбор и стартовая пауза")
	check(g.layout.terrain.size()==2304 and g.grid.city_cells.size()==261 and g.castle_cell==Vector2i(25,25), "Прочитана авторская карта")
	check(g.layout.sites==Layout.default_map(g.rules).sites, "Порядок маркеров совпал")
	for p in g.layout.terrain:
		var here: Vector2 = Layout.point(s.forest.ground,p)
		for delta in [Vector2.ZERO,Vector2(7,0),Vector2(-7,0),Vector2(0,4),Vector2(0,-4)]:
			check(Layout.pick(s.forest.ground,here+delta)==p, "Изометрия "+str(p))
	for button in s.hud.find_children("*","Button",true,false):
		check(button.has_meta("action") and button.pressed.get_connections().size()==1,"Кнопка %s подключена один раз" % button.name)
	for kind in Game.KINDS:
		var sprite: Sprite2D = s.forest.BUILDINGS[kind].instantiate()
		check(sprite.texture != null and sprite.has_node("WorkSpot") and sprite.has_node("Entrance"), "Постройка " + kind)
		sprite.free()
	for kind in s.forest.units.SCENES:
		var actor: AnimatedSprite2D = s.forest.units.SCENES[kind].instantiate()
		check(actor.sprite_frames.get_frame_count("idle")==2 and actor.sprite_frames.get_frame_count("walk")==4, "Анимации " + kind)
		actor.free()
	await _events()
	await _windows()
	await _reset()
	s.queue_free()
	await process_frame
	await _edited_map()
	print("Actual pointer actions=",pixels)
	done("Scene")


func _point(cell: Vector2i) -> Vector2:
	return s.forest.get_global_transform_with_canvas() * Layout.point(s.forest.ground,cell)


func _mouse(point: Vector2, down: bool, key := MOUSE_BUTTON_LEFT) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.position = point
	mouse.global_position = point
	mouse.pressed = down
	mouse.button_index = key
	root.push_input(mouse,true)


func _click(pos: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	root.push_input(move,true)
	_mouse(pos,true)
	_mouse(pos,false)
	pixels += 1
	await process_frame


func _button(path: String) -> void:
	var button: Button = s.hud.get_node(path)
	check(button.visible and not button.disabled and button.is_visible_in_tree(),"Доступна кнопка "+path)
	await _click(button.get_global_rect().get_center())


func _key(code: Key, physical: Key = KEY_NONE) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = physical
		event.pressed = down
		root.push_input(event,true)
	await process_frame


func _events() -> void:
	var g: Game = s.game
	var c := g.castle_cell
	await _button("Dock/Construction/Farm")
	check(s.forest.selected=="farm","Клик по быстрой постройке")
	await _click(_point(plot(g,"farm")))
	check(g.slots("farm")==3 and s.forest.selected=="", "Ферма на нужной клетке")
	await _click(_point(plot(g,"farm")+Vector2i.ONE))
	check(s.hud.overlay=="building" and s.hud.inspected==plot(g,"farm"), "Открытие карточки по дальней клетке")
	await _button("Shade/Building/Hire")
	check(g.workers.farmer==1, "Назначение из самой постройки")
	await _button("Shade/Building/Fire")
	check(g.workers.farmer==0, "Освобождение работника")
	await _button("Shade/Building/Close")
	await _key(KEY_2)
	await _click(_point(plot(g,"lodge")))
	check(g.slots("lodge")==2 and g.grid.kind_at(plot(g,"lodge")+Vector2i.ONE)=="lodge", "Размер 2×2")
	await _button("Dock/Construction/Catalog")
	check(s.hud.overlay=="catalog", "Все постройки с панели")
	await _button("Shade/Catalog/pick_kind_12")
	await _button("Shade/Catalog/build_wall")
	check(s.hud.selected=="wall" and s.hud.overlay=="", "Выбран частокол")
	var a := c + Vector2i(-3,-4)
	var b := c + Vector2i(2,-4)
	var price := g.wood
	_mouse(_point(a),true)
	await process_frame
	check(s.forest.wall_start==a,"Начало жеста по карте")
	var move := InputEventMouseMotion.new()
	move.position = _point(b)
	move.global_position = move.position
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move,true)
	_mouse(_point(b),false)
	await process_frame
	check(g.grid.durability.size()==6 and g.wood==price-18,"Шесть секций за один жест")
	_mouse(_point(a+Vector2i.DOWN),true)
	_mouse(s.hud.get_node("Header/Pause").get_global_rect().get_center(),false)
	await process_frame
	check(s.forest.wall_start==Grid.NONE and g.grid.durability.size()==6,"Жест отменён при отпускании над интерфейсом")
	_mouse(_point(a),true,MOUSE_BUTTON_RIGHT)
	_mouse(_point(a),false,MOUSE_BUTTON_RIGHT)
	await process_frame
	check(s.hud.selected=="", "ПКМ отменяет выбор")
	var gate := a + Vector2i.RIGHT
	await _click(_point(gate))
	await _button("Shade/Building/Context")
	check(g.grid.kind_at(gate)=="gate" and s.forest.structures[gate].scene_file_path.ends_with("gate.tscn"), "Замена секции на ворота")
	await _click(_point(gate))
	await _button("Shade/Building/Demolish")
	check(g.grid.kind_at(gate)=="" and s.forest.structures.size()==8,"Удаление одной секции")
	var corner := c + Vector2i(6,6)
	var trees: TileMapLayer = s.forest.get_node("Objects/Trees")
	check(not trees.get_parent().y_sort_enabled and trees.get_index() < s.forest.plots.get_index() and s.forest.plots.get_index() < s.forest.objects.get_index(), "Кроны за планом и стенами")
	await _key(KEY_B)
	await _button("Shade/Catalog/pick_kind_12")
	await _button("Shade/Catalog/build_wall")
	await _click(_point(corner))
	await _key(KEY_ESCAPE)
	check(g.grid.kind_at(corner)=="wall", "Построили на краю поляны")
	for mode in [false, true]:
		if mode:
			await _key(KEY_V)
		await _click(_point(corner))
		check(s.forest.planning==mode and s.hud.overlay=="building" and s.hud.inspected==corner,"Выбор секции у деревьев")
		await _key(KEY_ESCAPE)
	await _key(KEY_V)
	for i in 4:
		var pin: Vector2 = s.forest.get_global_transform_with_canvas() * s.forest._pin(i)
		await _click(pin)
		check(s.hud.overlay == "expedition" and s.hud.get_node("Shade/Expedition").site==i, "Нажатие на метку " + str(i))
		await _key(KEY_ESCAPE)
	await _key(KEY_B, KEY_R)
	check(s.hud.overlay=="roster", "Физическая клавиша при другой раскладке")
	await _key(KEY_R)
	check(s.hud.overlay=="", "Повтор закрывает окно")
	await _key(KEY_TAB)
	check(s.hud.overlay=="expedition", "Tab ведёт к маршрутам")
	await _key(KEY_ESCAPE)
	await _button("Header/Speed")
	check(s.hud.speed==2, "Скорость 2×")
	await _button("Header/Speed")
	check(s.hud.speed==4, "Скорость 4×")
	await _button("Header/Speed")
	check(s.hud.speed==1, "Скорость 1×")
	await _key(KEY_SPACE)
	check(not s.hud.paused,"Пробел запускает ход")


func _windows() -> void:
	s._restart(1)
	var g: Game = s.game
	Plan.new(g,"base","swarm").opening()
	s.forest.refresh()
	s._refresh()
	await process_frame
	check(s.forest.units._sprites.size()==8, "Восемь работающих горожан")
	s.hud.paused=false
	for id in s.WINDOWS:
		s._action(id)
		await process_frame
		s._process(9.0)
		var panel: Control = s.hud.get_node("Shade/"+id.to_pascal_case())
		check(panel.visible and panel.get_global_rect().get_center().distance_to(s.hud.size*0.5)<2 and g.tick==0, "Центр и пауза " + id)
		check(s.forest.units.speed==0 and not s.forest.enabled,"Карта под окном заблокирована")
	s.hud.paused=true
	s._action("roster")
	await _button("Shade/Roster/pick_resident_8")
	await _button("Shade/Roster/pick_matching_1")
	await _button("Shade/Roster/pair_8_4")
	check(g.people.person(4).friend==8 and g.people.person(8).friend==4, "Пара через кнопки")
	await _button("Shade/Roster/cancel")
	await _button("Dock/Scouting/Expedition")
	await _button("Shade/Expedition/pick_site_2")
	await _button("Shade/Expedition/pick_page_1")
	await _button("Shade/Expedition/pick_lead_8")
	await _button("Shade/Expedition/pick_pair_1")
	await _button("Shade/Expedition/dispatch_8_2_1")
	check(g.expedition.get("paired",false) and s.hud.overlay=="", "Пара ушла в лес")
	s._action("pause")
	s._process(3.0)
	await process_frame
	check(s.forest.units._sprites.has("scout_0_hunter") and s.forest.units._sprites.has("scout_1_lumberjack"), "Оба видимы в пути")
	s._process(3.0 * g.expedition.eta)
	check(g.investigation.reports.size()==1 and g.investigation.reports[0].label=="", "Возвращение без готовой версии")
	await _button("Dock/Scouting/Dossier")
	await _button("Shade/Dossier/pick_compare_1")
	check(s.hud.get_node("Shade/Dossier").comparing, "Сопоставление наблюдений")
	await _button("Shade/Dossier/pick_focus_0")
	await _button("Shade/Dossier/mark_0_Ведьма")
	await _button("Shade/Dossier/theory_Ведьма")
	await _button("Shade/Dossier/counter")
	check(g.prepared=="Ведьма", "Расход на ошибочный план")
	s._process(3.0 * 4)
	await _key(KEY_E)
	await _button("Shade/Dossier/mark_0_Рой")
	await _button("Shade/Dossier/theory_Рой")
	await _button("Shade/Dossier/counter")
	check(g.prepared=="Рой" and g.investigation.reports[0].label=="Рой", "Пересмотр плана")
	await _key(KEY_J)
	check("Подготовлено" in s.hud.get_node("Shade/Journal/Scroll/Feed").text, "События в летописи")
	await _key(KEY_ESCAPE)


func _reset() -> void:
	s._fixed_enemy="necromancer"
	s._restart(3)
	Plan.new(s.game,"base","necromancer").opening()
	s.forest.refresh()
	s._action("pause")
	s._process(3.0*14)
	await process_frame
	var trees = s.forest.get_node("Objects/Trees")
	check(not trees.affected.is_empty() and not s.game.undead.units.is_empty(), "Туман и нежить на карте")
	var saved: Dictionary = trees.affected.duplicate()
	s._process(300)
	check(s.game.result=="loss" and s.hud.overlay=="end" and s.forest.units.speed==0, "Поражение останавливает отсчёт")
	var turn: int=s.game.tick
	s._process(20)
	check(s.game.tick==turn,"После конца часы заморожены")
	await _button("Shade/End/Debrief")
	check(s.hud.overlay=="dossier", "Просмотр после исхода")
	await _key(KEY_ESCAPE)
	await _button("Shade/End/History")
	check(s.hud.overlay=="journal","История после итога")
	await _key(KEY_ESCAPE)
	await _button("Shade/End/Replay")
	check(s.game.tick==0 and s.game.controller.identity()=="Некромант" and s.game.match_number==3, "Повтор условий")
	check(s.forest.units._sprites.is_empty() and trees.affected.is_empty() and s.forest.structures.size()==1, "Сброс графики")
	for tile in saved:
		check(trees.get_cell_alternative_tile(tile)==saved[tile], "Исходный вариант деревьев")
	for id in Plan.IDS:
		s._action("help")
		await process_frame
		await _button("Shade/Help/new_"+id)
		check(s.game.controller.identity()==s.rules.hypotheses[Plan.IDS.find(id)] and s.game.tick==0 and s.game.investigation.reports.is_empty(), "Ручной выбор "+id)


func _edited_map() -> void:
	var scene := Main.instantiate()
	var ground: TileMapLayer = scene.get_node("Forest/Ground")
	var farm := Farm.instantiate()
	scene.get_node("Forest/Objects/Buildings").add_child(farm)
	var tile := Vector2i(9,8)
	var cell := Layout.center(tile)
	farm.position = ground.map_to_local(tile)
	ground.set_cell(Vector2i(8,9),0,Vector2i(4,0))
	ground.erase_cell(Vector2i(8,7))
	scene.get_node("Forest/ScoutTargets/Site1").position=ground.map_to_local(Vector2i(7,3))
	root.add_child(scene)
	await process_frame
	var game: Game = scene.game
	check(game.slots("farm")==3 and game.wood==112, "Установленная в редакторе ферма")
	check(not game.in_city(Layout.center(Vector2i(8,9))),"Замена поляны на лес")
	check(game.assign("farmer",1)=="" and game.dispatch(1,0)=="", "Ручная расстановка рабочих")
	check(game.expedition.path.back()==Layout.center(Vector2i(7,3)), "Перенос маркера")
	for path_cell in game.expedition.path:
		check(Layout.tile_of(path_cell)!=Vector2i(8,7), "Маршрут обходит удалённый тайл")
	advance(game,game.expedition.eta)
	scene.forest.clicked.emit(cell)
	scene.hud.get_node("Shade/Building/Demolish").pressed.emit()
	check(not game.buildings.has(cell) and not farm.visible,"Разбор начальной постройки")
	scene._restart()
	await process_frame
	check(farm.visible and scene.game.buildings[cell]=="farm" and not scene.game.in_city(Layout.center(Vector2i(8,9))),"Сброс восстанавливает авторскую расстановку")
	scene.queue_free()
	await process_frame
