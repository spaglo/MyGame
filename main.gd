extends Node

const Game = preload("res://sim/game.gd")
const Rules = preload("res://data/rules.gd")
const EnemyController = preload("res://sim/enemy_controller.gd")
const Layout = preload("res://sim/layout.gd")

@export var rules: Rules
@export var enemy_controller: EnemyController

@onready var forest = $Forest
@onready var hud = $Overlay/HUD
var game: Game
var layout: Layout
var elapsed := 0.0


func _ready() -> void:
	layout = forest.read_layout(rules)
	if layout == null:
		set_process(false)
		set_process_unhandled_key_input(false)
		hud.hide()
		return
	hud.action.connect(_action)
	forest.clicked.connect(_click_map)
	_restart()


func _restart() -> void:
	game = Game.new(rules, enemy_controller.duplicate(), layout)
	elapsed = 0.0
	forest.setup(game)
	hud.game = game
	hud.paused = true
	hud.speed = 1
	forest.fraction = 0.0
	hud.message("")
	hud.overlay = ""
	_select("")


func _process(delta: float) -> void:
	if hud.paused or hud.overlay != "" or game.result != "":
		return
	elapsed += delta * hud.speed
	while elapsed >= game.rules.tick_seconds and game.result == "":
		elapsed -= game.rules.tick_seconds
		var previous: String = game.log.front()
		var before := Vector2i(game.hp, game.population)
		var losses_before := game.losses
		game.step()
		if game.result != "":
			hud.overlay = "end"
			hud.message("")
			_select("")
		elif not game.alerts.is_empty():
			hud.message("\n".join(game.alerts), game.losses > losses_before)
		elif previous != game.log.front():
			hud.message(game.log.front(), game.hunger > 0 or game.hp < before.x or game.population < before.y)
		forest.refresh()
		hud.refresh()
	forest.fraction = elapsed / game.rules.tick_seconds
	hud.progress(forest.fraction)


func _refresh() -> void:
	forest.units.speed = 0.0 if hud.paused or hud.overlay != "" else float(hud.speed)
	hud.refresh()
	hud.progress(forest.fraction)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or game.result != "":
		return
	match event.keycode:
		KEY_ESCAPE: _cancel()
		KEY_TAB: _action("cancel" if hud.overlay != "" else "dossier")
		KEY_J: _action("cancel" if hud.overlay != "" else "journal")
		KEY_F1: _action("cancel" if hud.overlay != "" else "help")
		_:
			if hud.overlay != "":
				return
			match event.keycode:
				KEY_SPACE: _action("pause")
				KEY_1: _action("build_farm")
				KEY_2: _action("build_lodge")
				KEY_3: _action("build_barracks")
				KEY_4: _action("build_hunting_lodge")
				KEY_HOME: _action("home")
				_: return
	get_viewport().set_input_as_handled()


func _select(kind: String) -> void:
	forest.selected = kind
	hud.selected = kind
	forest.refresh()
	_refresh()


func _cancel() -> void:
	if game.result == "":
		hud.overlay = ""
		hud.message("")
		_select("")


func _click_map(cell: Vector2i) -> void:
	if hud.overlay != "" or game.result != "":
		return
	if hud.selected != "":
		var error := game.build(hud.selected, cell)
		if error.is_empty():
			_select("")
			hud.message(game.log.front())
		else:
			hud.message(error, true)
	elif game.buildings.has(cell):
		hud.inspected = cell
		hud.overlay = "building"
		hud.message("")
		_refresh()
	elif game.in_city(cell):
		hud.message("Сначала выберите постройку внизу.")
	else:
		hud.message("Для вылазки откройте досье угроз.")


func _action(id: String) -> void:
	if game.result != "" and id != "restart":
		return
	var error := ""
	hud.message("")
	match id:
		"restart": _restart()
		"cancel": _cancel()
		"pause": hud.paused = not hud.paused
		"speed": hud.speed = 2 if hud.speed == 1 else 1
		"home": forest.recall()
		"zoom_in", "zoom_out":
			var factor := 1.125 if id == "zoom_in" else 1.0 / 1.125
			forest.camera.zoom = Vector2.ONE * clampf(forest.camera.zoom.x * factor, 1.25, 4)
		"help", "dossier", "journal":
			_select("")
			hud.overlay = id
		"scout_warrior", "scout_lumberjack", "scout_hunter", "repair", "counter", "demolish":
			match id:
				"repair": error = game.repair()
				"counter": error = game.counter()
				"demolish": error = game.demolish(hud.inspected)
				_: error = game.scout(id.trim_prefix("scout_"))
			if error.is_empty():
				hud.overlay = ""
				_select("")
				hud.message(game.log.front())
		_:
			if id.begins_with("build_"):
				var kind := id.trim_prefix("build_")
				_select(kind if hud.selected != kind else "")
			elif id.begins_with("inc_") or id.begins_with("dec_"):
				var delta := 1 if id.begins_with("inc_") else -1
				error = game.assign(id.substr(4), delta)
	if error != "":
		hud.message(error, true)
	_refresh()
