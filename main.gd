extends Node

const Game = preload("res://sim/game.gd")
const Rules = preload("res://data/rules.gd")
const EnemyController = preload("res://sim/enemy_controller.gd")
const Layout = preload("res://sim/layout.gd")

const Modal = preload("res://ui/dialogs/modal.gd")
const WINDOWS := ["help", "catalog", "roster", "research", "dossier", "expedition", "watch", "journal"]
const KEYS := {KEY_B:"catalog", KEY_R:"roster", KEY_T:"research", KEY_E:"dossier",
	KEY_J:"journal", KEY_G:"watch", KEY_F1:"help", KEY_TAB:"expedition"}

@export var rules: Rules
@export var enemy_controller: EnemyController
@export var alternative_controller: EnemyController
@export var other_controllers: Dictionary

@onready var forest = $Forest
@onready var hud = $Overlay/HUD
var game: Game
var layout: Layout
var elapsed := 0.0
var _fixed_enemy := ""


func _ready() -> void:
	layout = forest.read_layout(rules)
	if layout == null:
		set_process(false)
		set_process_unhandled_key_input(false)
		hud.hide()
		return
	hud.action.connect(_action)
	forest.clicked.connect(_click_map)
	forest.wall_requested.connect(_wall)
	forest.survey_requested.connect(_survey)
	var number := -1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed=") and arg.get_slice("=", 1).is_valid_int():
			number = arg.get_slice("=", 1).to_int()
		if arg.begins_with("--enemy=") and arg.get_slice("=", 1) in Modal.IDS:
			_fixed_enemy = arg.get_slice("=", 1)
	_restart(number)


func _restart(number := -1) -> void:
	if number < 0:
		number = randi()
	var rng := RandomNumberGenerator.new()
	rng.seed = number ^ 0x300F
	var key: String = _fixed_enemy if _fixed_enemy != "" else Modal.IDS[rng.randi_range(0, Modal.IDS.size()-1)]
	var enemy := enemy_controller
	if key == "cult":
		enemy = alternative_controller
	elif key in other_controllers:
		enemy = other_controllers[key]
	game = Game.new(rules, enemy, layout, number)
	elapsed = 0.0
	forest.setup(game)
	hud.game = game
	hud.reset()
	hud.get_node("Camera/Planning").set_pressed_no_signal(false)
	_select("")


func _process(delta: float) -> void:
	if not game or hud.paused or hud.overlay != "" or game.result != "":
		return
	elapsed += delta * hud.speed
	while elapsed >= game.rules.tick_seconds and game.result == "":
		elapsed -= game.rules.tick_seconds
		var previous: String = game.log.front()
		var before := Vector2i(game.hp, game.population)
		var losses_before := game.losses
		game.step()
		if game.result != "":
			elapsed = 0.0
			hud.overlay = "end"
			hud.message("")
			_select("")
		elif not game.alerts.is_empty():
			var visible_alerts := game.alerts.slice(0, 3)
			if game.alerts.size() > 3:
				visible_alerts.append("Ещё %d событий в летописи   •   J" % (game.alerts.size() - 3))
			hud.message("\n".join(visible_alerts), game.losses > losses_before)
		elif previous != game.log.front():
			hud.message(game.log.front(), game.hunger > 0 or game.hp < before.x or game.population < before.y)
		forest.refresh()
		hud.refresh()
	forest.fraction = elapsed / game.rules.tick_seconds
	hud.progress(forest.fraction)


func _refresh() -> void:
	forest.enabled = hud.overlay == "" and game.result == ""
	if not forest.enabled:
		forest.cancel_drag()
	forest.units.speed = 0.0 if hud.paused or hud.overlay != "" else float(hud.speed)
	hud.refresh()
	hud.progress(forest.fraction)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if code == KEY_ESCAPE:
		_cancel()
	elif KEYS.has(code):
		var id: String = KEYS[code]
		if game.result != "" and id not in ["journal", "dossier"]:
			return
		_action("cancel" if hud.overlay == id else id)
	elif hud.overlay != "" or game.result != "":
		return
	else:
		match code:
			KEY_SPACE: _action("pause")
			KEY_1, KEY_2, KEY_3, KEY_4: _action("build_" + Game.QUICK[code - KEY_1])
			KEY_HOME: _action("home")
			KEY_V: _action("planning")
			_: return
	get_viewport().set_input_as_handled()


func _select(kind: String) -> void:
	forest.selected = kind
	hud.selected = kind
	forest.cancel_drag()
	forest.refresh()
	_refresh()


func _cancel() -> void:
	hud.overlay = "" if game.result == "" else "end"
	hud.message("")
	_select("")


func _survey(site: int) -> void:
	if hud.overlay == "" and game.result == "":
		hud.get_node("Shade/Expedition").site = site
		_action("expedition")


func _wall(start: Vector2i, end: Vector2i) -> void:
	if hud.overlay != "" or hud.selected != "wall" or game.result != "":
		return
	var error := game.build_wall(start, end)
	if error.is_empty():
		forest.refresh()
		_refresh()
		hud.message(game.log.front())
	else:
		hud.message(error, true)


func _click_map(cell: Vector2i) -> void:
	if hud.overlay != "" or game.result != "":
		return
	if hud.selected == "wall":
		_wall(cell, cell)
	elif hud.selected != "":
		var error := game.build(hud.selected, cell)
		if error.is_empty():
			_select("")
			hud.message(game.log.front())
		else:
			hud.message(error, true)
	elif game.grid.kind_at(cell) != "":
		hud.inspected = game.grid.anchor(cell)
		hud.overlay = "building"
		hud.message("")
		_refresh()
	elif game.in_city(cell):
		hud.message("Сначала выберите постройку внизу или нажмите B.")
	else:
		hud.message("Для вылазки нажмите на метку в лесу или Tab.")


# Отдельные кнопки контекста сохраняют окно здания при назначениях.
func _context() -> String:
	var kind: String = game.buildings.get(hud.inspected, "")
	match kind:
		"castle", "barracks": return "watch"
		"library": return "research"
		"hunting_lodge": return "expedition"
		"tavern": return "invite"
		"wall": return "upgrade_gate"
	return "catalog"


func _intel() -> String:
	match game.warning().get("kind", ""):
		"sabotage", "recruit", "oath": return "watch"
		"infect", "hex": return "roster"
		"brood", "hunt": return "catalog"
	return "dossier"


func _action(id: String) -> void:
	var parts := id.split(":")
	var key := parts[0]
	if game.result != "" and key not in ["restart", "replay", "journal", "dossier", "cancel", "pick"]:
		return
	hud.message("")
	if key == "intel":
		key = _intel()
	if key == "context":
		key = _context()
	if key in WINDOWS:
		hud.open(key)
		_select("")
		return
	if key.begins_with("new_"):
		_fixed_enemy = "" if key == "new_random" else key.trim_prefix("new_")
		_restart()
		return
	if key.begins_with("build_"):
		var kind := key.trim_prefix("build_")
		if kind not in Game.KINDS:
			return
		hud.overlay = ""
		_select(kind if hud.selected != kind else "")
		return
	var error := ""
	var complete := false
	match key:
		"restart":
			_fixed_enemy = ""
			_restart()
			return
		"replay":
			_restart(game.match_number)
			return
		"cancel":
			_cancel()
			return
		"pause": hud.paused = not hud.paused
		"speed": hud.speed = 1 if hud.speed >= 4 else hud.speed * 2
		"home": forest.recall()
		"planning":
			forest.planning = not forest.planning
			hud.get_node("Camera/Planning").set_pressed_no_signal(forest.planning)
			forest.refresh()
			hud.message("План города   •   Снова нажмите V, чтобы вернуть крыши." if forest.planning else "Обзор города")
		"zoom_in", "zoom_out":
			var factor := 1.125 if key == "zoom_in" else 1.0 / 1.125
			forest.camera.zoom = Vector2.ONE * clampf(forest.camera.zoom.x * factor, 1.25, 4.5)
		"pick": hud.pick(parts)
		"mark": error = game.tag_report(int(parts[1]), parts[2])
		"theory": error = game.set_hypothesis(parts[1])
		"rumours":
			hud.open("roster")
			if not game.suspects.is_empty():
				var roster = hud.get_node("Shade/Roster")
				roster.index = game.suspects[0]
				roster.page = floori(game.people.roster.find(game.people.person(roster.index)) / float(roster.PER_PAGE))
		"staff":
			var current: String = game.buildings[hud.inspected]
			var role: String = "" if current == "castle" else game.rules.buildings[current].role
			hud.overlay = "roster"
			hud.get_node("Shade/Roster").focus_resident(game, role)
		"hire", "fire":
			var current: String = game.buildings[hud.inspected]
			error = game.assign(game.rules.buildings[current].role, 1 if key == "hire" else -1)
		"post": error = game.assign_person(int(parts[1]), parts[2])
		"pair":
			error = game.set_pair(int(parts[1]), int(parts[2]))
			if error == "":
				var roster = hud.get_node("Shade/Roster")
				roster.matching = false
				roster.page = floori(game.people.roster.find(game.people.person(roster.index)) / float(roster.PER_PAGE))
		"isolate": error = game.isolate(int(parts[1]))
		"invite":
			error = game.invite()
			if error == "":
				hud.overlay = "roster"
				var roster = hud.get_node("Shade/Roster")
				roster.index = game.people.roster.back().id
				roster.page = floori((game.population - 1) / float(roster.PER_PAGE))
				roster.matching = false
		"dispatch", "study", "analyze", "inquiry", "reinforce", "upgrade_gate", "repair", "counter", "barrier", "demolish", "patrol", "inspect":
			match key:
				"dispatch": error = game.dispatch(int(parts[1]), int(parts[2]), int(parts[3]) == 1)
				"study": error = game.study(parts[1])
				"analyze": error = game.study("", int(parts[1]))
				"patrol", "inspect": error = game.send_watch(key)
				"repair": error = game.repair()
				"inquiry": error = game.send_watch("inspect", int(parts[1]))
				"reinforce": error = game.reinforce(hud.inspected)
				"upgrade_gate": error = game.build("gate", hud.inspected)
				"counter": error = game.counter()
				"barrier": error = game.block_trail()
				"demolish": error = game.demolish(hud.inspected)
			complete = error.is_empty()
		_:
			if key.begins_with("inc_") or key.begins_with("dec_"):
				var delta := 1 if key.begins_with("inc_") else -1
				error = game.assign(key.substr(4), delta)
	if complete:
		hud.overlay = ""
		_select("")
		hud.message(game.log.front())
	else:
		_refresh()
		if error != "":
			hud.message(error, true)
