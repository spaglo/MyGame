extends SceneTree

const Main = preload("res://main.tscn")
const Farm = preload("res://actors/buildings/farm.tscn")
const Layout = preload("res://sim/layout.gd")

var checks := 0
var failures := 0


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		push_error(description)
		failures += 1


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var main := Main.instantiate()
	main.rules = main.rules.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	main.rules.incident_chance = 0.0
	main.rules.discovery_chance = 1.0
	main.rules.buildings.barracks.death_chance = 0.0
	main.rules.buildings.hunting_lodge.death_chance = 0.0
	root.add_child(main)
	await process_frame
	var forest = main.forest
	var hud = main.hud
	var model = main.game
	var trees: TileMapLayer = forest.get_node("Objects/Trees")
	var original_trees := trees.tile_map_data.duplicate()
	var reference = Layout.default_map(main.rules)
	check(main.layout.terrain == reference.terrain, "Исходная карта 16×16 с поляной радиуса 3")
	check(main.layout.sites == reference.sites, "Порядок точек разведки")
	check(forest.structures[model.castle_cell].scene_file_path.ends_with("/castle.tscn"), "Замок из сцены")
	check(hud.paused and model.tick == 0, "Активная пауза на старте")
	var button_count := 0
	for button in hud.find_children("*", "Button", true, false):
		if button.has_meta("action") and not button.pressed.get_connections().is_empty():
			button_count += 1
	check(button_count == hud.find_children("*", "Button", true, false).size(), "Все кнопки подключены")
	model.wood += main.rules.buildings.hunting_lodge.wood
	var cells := [Vector2i(9,8), Vector2i(6,8), Vector2i(8,10), Vector2i(7,7)]
	for i in model.KINDS.size():
		var kind: String = model.KINDS[i]
		var role: String = main.rules.buildings[kind].role
		hud.get_node("Dock/Construction/" + kind.to_pascal_case()).pressed.emit()
		check(hud.selected == kind and forest.selected == kind, "Карточка " + kind)
		forest.clicked.emit(cells[i])
		check(forest.structures[cells[i]].scene_file_path.ends_with("/" + kind + ".tscn"), "Сцена " + kind)
		hud.get_node("Dock/Jobs/" + role.capitalize() + "/Plus").pressed.emit()
		check(model.workers[role] == 1, "Команда назначения " + role)
	await process_frame
	await process_frame
	check(forest.units.get_child_count() == 4, "Анимированные жители появились")
	for actor in forest.units.get_children():
		check(actor is AnimatedSprite2D and actor.sprite_frames.get_frame_count("walk") >= 2 and actor.animation == &"idle", "Кадры и покой " + actor.name)
	hud.get_node("Header/Pause").pressed.emit()
	hud.get_node("Dock/Scouting/Dossier").pressed.emit()
	main._process(4.0)
	check(model.tick == 0 and hud.overlay == "dossier", "Пауза при открытом досье")
	await process_frame
	await process_frame
	var panel: Control = hud.get_node("Shade/Dossier")
	check(panel.get_global_rect().get_center().distance_to(hud.get_global_rect().get_center()) < 2, "Окно по центру")
	panel.get_node("Warrior").pressed.emit()
	check(not model.expedition.is_empty() and hud.overlay == "", "Начало разведки")
	await process_frame
	await process_frame
	check(forest.units.get_child_count() == 4 and forest.units.get_child(0).animation == &"walk", "Смена анимации")
	main._process(model.expedition.duration * model.rules.tick_seconds)
	check(model.clues.size() == 1 and model.expedition.is_empty(), "Возврат с уликой")
	await process_frame
	await process_frame
	check(model.undead.spawned == 1 and forest.units.get_child_count() == 5 and hud.get_node("Danger").visible, "Находка вызвала появление нежити на карте")
	check(trees.tile_map_data != original_trees, "Туман изменил вид леса")
	hud.get_node("Chronicle").pressed.emit()
	check(hud.overlay == "journal" and "потревожил" in hud.get_node("Shade/Journal/Scroll/Feed").text, "События в летописи")
	hud.get_node("Shade/Journal/Close").pressed.emit()
	hud.get_node("Dock/Scouting/Dossier").pressed.emit()
	check(panel.get_node("Scroll/Clues").get_child_count() == 1, "Строка улики")
	panel.get_node("Close").pressed.emit()
	model.investigation.pending = model.rules.incidents[0].duplicate(true)
	hud.get_node("Dock/Scouting/Hunter").pressed.emit()
	check(model.expedition.role == "hunter" and model.on_duty("hunter") == 0, "Охотник отправился по кнопке панели")
	main._process(model.expedition.duration * model.rules.tick_seconds)
	hud.get_node("Dock/Scouting/Dossier").pressed.emit()
	var rows: VBoxContainer = panel.get_node("Scroll/Clues")
	check(rows.get_child_count() == 2 and "Ложный след" in rows.get_child(0).get_node("Name").text and model.clues.size() == 1, "Новый отчёт первым, счётчик улик не изменился")
	panel.get_node("Close").pressed.emit()
	main._process(130.0)
	check(hud.overlay == "end" and model.result == "loss", "Поражение без достаточной обороны")
	hud.get_node("Shade/End/Restart").pressed.emit()
	await process_frame
	await process_frame
	check(main.game != model and main.game.tick == 0 and main.game.clues.is_empty(), "Перезапуск модели")
	check(main.game.undead.spawned == 0 and main.game.investigation.reports.is_empty() and not hud.get_node("Danger").visible, "Сброс врагов, опасности и отчётов")
	check(forest.units.get_child_count() == 0 and forest.objects.get_child_count() == 1, "Перезапуск графики")
	check(forest.ground.get_used_cells().size() == 256 and forest.get_node("Objects/Trees").affected.is_empty(), "Сброс осквернения")
	check(trees.tile_map_data == original_trees, "Восстановлены исходные варианты деревьев")
	main.queue_free()
	await process_frame
	await _edited_map()
	print("Scene checks: %d, failures: %d" % [checks, failures])
	quit(int(failures > 0))


func _edited_map() -> void:
	# Меняем только экземпляр сцены в памяти, рабочие файлы пользователя не затрагиваются.
	var scene := Main.instantiate()
	var ground: TileMapLayer = scene.get_node("Forest/Ground")
	var farm := Farm.instantiate()
	scene.get_node("Forest/Objects/Buildings").add_child(farm)
	var cell := Vector2i(9, 8)
	farm.position = ground.map_to_local(cell)
	ground.set_cell(Vector2i(8, 9), 0, Vector2i(4, 0))
	ground.erase_cell(Vector2i(8, 7))
	scene.get_node("Forest/ScoutTargets/Site1").position = ground.map_to_local(Vector2i(7, 3))
	root.add_child(scene)
	await process_frame
	var game = scene.game
	check(game.slots("farm") == 2 and game.wood == 65, "Установленная в редакторе ферма")
	check(not game.in_city(Vector2i(8,9)), "Замена поляны на лес")
	check(game.build("lodge", Vector2i(6,8)) == "" and game.assign("lumberjack", 1) == "", "Подготовка вылазки")
	check(game.scout("lumberjack") == "" and game.expedition.path.back() == Vector2i(7,3), "Переставленный маркер")
	check(Vector2i(8,7) not in game.expedition.path, "AStar обходит удалённую клетку")
	scene.forest.clicked.emit(cell)
	scene.hud.get_node("Shade/Building/Demolish").pressed.emit()
	check(not game.buildings.has(cell) and not farm.visible, "Разбор начальной постройки")
	scene._restart()
	await process_frame
	check(farm.visible and scene.game.buildings[cell] == "farm" and not scene.game.in_city(Vector2i(8,9)), "Перезапуск восстанавливает авторскую расстановку")
	scene.queue_free()
	await process_frame
