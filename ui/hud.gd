extends Control

signal action(id: String)

const Game = preload("res://sim/game.gd")
const TEXT := Color("fff3d4")
const DIM := Color("b4c8bd")
const MINT := Color("a5e29b")
const RED := Color("ff9978")

@onready var jobs: Panel = $Dock/Jobs
@onready var scouting: Panel = $Dock/Scouting

var game: Game
var paused := true
var speed := 1
var selected := ""
var overlay := ""
var inspected := Vector2i.ZERO
var notice_left := 0.0


func _ready() -> void:
	for button in find_children("*", "Button", true, false):
		if button.has_meta("action"):
			button.pressed.connect(action.emit.bind(button.get_meta("action")))


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		action.emit("cancel")
		get_viewport().set_input_as_handled()


func message(value: String, bad := false) -> void:
	var caption: Label = $Toast/Padding/Text
	caption.text = value
	caption.add_theme_color_override("font_color", RED if bad else TEXT)
	$Toast.visible = not value.is_empty()
	$Toast.anchor_top = 1.0 if overlay.is_empty() else 0.5
	$Toast.anchor_bottom = $Toast.anchor_top
	$Toast.reset_size()
	$Toast.position.y = size.y - 243 - $Toast.size.y if overlay.is_empty() else size.y * 0.5 + 327
	$Toast.position.x = roundf((size.x - $Toast.size.x) / 2)
	notice_left = 3.4 if $Toast.visible else 0.0


func _process(delta: float) -> void:
	if notice_left > 0:
		notice_left -= delta
		if notice_left <= 0:
			$Toast.hide()


func progress(fraction: float) -> void:
	var ticks: int = game.rules.ticks_per_day
	$Header/Phase.value = 1.0 if game.result == "win" else (game.tick % ticks + fraction) / ticks
	if not game.expedition.is_empty():
		var remaining: float = game.expedition.eta - fraction
		scouting.get_node("Trip").value = 1.0 - remaining / game.expedition.duration
		scouting.get_node("Trip/Status").text = "До возврата  %d с" % ceili(remaining * game.rules.tick_seconds / speed)
	var distance := game.undead.nearest()
	$Danger.visible = distance > 0
	if distance > 0:
		var seconds := ceili((distance - fraction) * game.rules.tick_seconds / speed)
		$Danger.text = "Нежить • %d     До ворот %d с" % [game.undead.units.size(), seconds]


func refresh() -> void:
	$Header.refresh(game, paused, speed)
	_mission()
	_dock()
	var day := game.next_arrival_day()
	$Chronicle.text = "Летопись   •   Приём жителей на %d-й день" % day if day else "Летопись   •   Приём жителей завершён"
	$Chronicle.tooltip_text = game.arrival_blocker() if day else ""
	$Shade.visible = not overlay.is_empty()
	$Dimmer.visible = $Shade.visible
	for panel in $Shade.get_children():
		panel.visible = panel.name.to_lower() == overlay
	match overlay:
		"dossier":
			$Shade/Dossier.refresh(game, speed)
		"journal":
			_journal()
		"help":
			$Shade/Help/Goal.text = "Сохраните замок и население до конца %d-го дня." % game.rules.days
		"building":
			_building()
		"end":
			$Shade/End/Outcome.text = "Город выстоял!" if game.result == "win" else game.log.front()
			$Shade/End/Town.text = "День %d    •    Прочность замка %d    •    Жителей %d" % [game.day, game.hp, game.population]
			$Shade/End/Battle.text = "Остановлено  %d / %d    •    Улик  %d    •    Потерь  %d    •    Прибыло  %d" % [game.undead.stopped, game.undead.spawned, game.clues.size(), game.losses, game.arrivals]


func _journal() -> void:
	var panel := $Shade/Journal
	var day := game.next_arrival_day()
	var blocker := game.arrival_blocker()
	panel.get_node("Arrivals").text = "Следующий приём • день %d" % day if day else "Приём жителей завершён"
	panel.get_node("Capacity").text = "Жители %d / %d     Свободно %d     Прибыло %d     Потери %d" % [game.population, game.rules.population_limit, game.available(), game.arrivals, game.losses]
	var status := "Город готов" if blocker.is_empty() else blocker
	var reserve := maxi(game.rules.arrival_reserve, game.rules.arrival_food)
	panel.get_node("Supply").text = "%s. Запас от %d, на приём уйдёт %d еды." % [status, reserve, game.rules.arrival_food] if day else "До конца обороны новые жители уже не придут."
	panel.get_node("Guard").text = "Воинов у ворот • %d" % game.on_duty("warrior")
	panel.get_node("Enemies").text = "На подходе %d     Остановлено %d     Прорвалось к замку %d" % [game.undead.units.size(), game.undead.stopped, game.undead.spawned - game.undead.stopped - game.undead.units.size()]
	panel.get_node("Scroll/Feed").text = "\n".join(game.journal)
	panel.get_node("Scroll").scroll_vertical = 0


func _mission() -> void:
	var label := "Продержитесь %d дней" % game.rules.days
	var hint := "Постройте ферму на поляне"
	if game.slots("farm") > 0:
		hint = "Назначьте двух фермеров"
	if game.workers.farmer >= 2:
		if game.slots("barracks") == 0 or game.slots("lodge") == 0:
			hint = "Постройте казарму и домик лесоруба"
		elif game.workers.warrior == 0:
			hint = "Назначьте воинов для обороны"
		elif game.workers.lumberjack == 0:
			hint = "Назначьте лесоруба для добычи дерева"
		elif game.slots("hunting_lodge") == 0 and game.wood >= game.rules.buildings.hunting_lodge.wood:
			hint = "Охотничий домик ускорит разведку"
		elif game.clues.is_empty():
			hint = "Отправьте разведчика в лес"
		elif game.hypotheses().size() > 1:
			hint = "Продолжайте поиски улик в лесу"
		elif not game.ward:
			hint = "Установите оберег через досье"
		else:
			hint = "Защищайте замок от набегов"
	if not game.expedition.is_empty():
		hint = game.rules.buildings[Game.SCOUTS[game.expedition.role]].scout_name + " в разведке"
	elif game.hp < game.rules.castle_hp and game.last_repair_day < game.day and game.wood >= game.rules.repair_cost:
		hint = "Нажмите на замок для ремонта"
	if game.hunger > 0:
		hint = "Голод! Увеличьте добычу еды"
	if selected != "":
		label = game.rules.buildings[selected].title
		hint = "ЛКМ по клетке  ·  ПКМ для отмены"
	elif paused and game.tick == 0 and game.workers.farmer >= 2 and game.workers.warrior > 0 and game.expedition.is_empty():
		hint = "Нажмите пробел, чтобы начать"
	$Mission/Title.text = label
	$Mission/Hint.text = hint
	$Mission/Hint.add_theme_color_override("font_color", RED if game.hunger > 0 else TEXT)


func _dock() -> void:
	for kind in Game.KINDS:
		var spec: Resource = game.rules.buildings[kind]
		var card: Button = $Dock/Construction.get_node(kind.to_pascal_case())
		card.set_pressed_no_signal(selected == kind)
		card.get_node("Wood").text = str(spec.wood)
		card.get_node("Wood").add_theme_color_override("font_color", TEXT if game.wood >= spec.wood else RED)
		if card.has_node("Food"):
			card.get_node("Food").text = str(spec.food)
			card.get_node("Food").add_theme_color_override("font_color", TEXT if game.food >= spec.food else RED)
		card.get_node("Title").text = spec.title
		var row := jobs.get_node(spec.role.capitalize())
		row.get_node("Role").text = spec.profession
		row.get_node("Count").text = "%d / %d" % [game.workers[spec.role], game.slots(kind)]
	$Dock/Jobs/Free.text = "Свободно  %d" % game.available()
	$Dock/Jobs/Free.add_theme_color_override("font_color", MINT if game.available() > 0 else DIM)
	$Dock/Scouting/Found.text = "Улики  %d / %d" % [game.clues.size(), game.rules.clues.size()]
	var done: bool = game.clues.size() == game.rules.clues.size()
	var sending := not game.expedition.is_empty()
	$Dock/Scouting/Warrior.visible = not done and not sending
	$Dock/Scouting/Lumberjack.visible = not done and not sending
	$Dock/Scouting/Hunter.visible = not done and not sending
	$Dock/Scouting/Dispatch.text = "В лес за %d еды  •  риск гибели" % game.rules.scout_food
	if sending:
		$Dock/Scouting/Dispatch.text = "Возвращается" if game.expedition.reached else "К месту поисков"
	elif done:
		$Dock/Scouting/Dispatch.text = "Расследование завершено"
	else:
		var route := game.scout_route()
		for role in Game.SCOUTS:
			var spec: Resource = game.rules.buildings[Game.SCOUTS[role]]
			var button: Button = scouting.get_node(role.capitalize())
			button.text = "%s\n%d%%" % [spec.scout_name, roundi(100 * spec.death_chance)]
			var seconds := ceili(game.scout_time(role, route) * game.rules.tick_seconds / speed)
			button.tooltip_text = "В пути %d с. Нужна постройка «%s»." % [seconds, spec.title] if not route.is_empty() else "Нет прохода к месту поисков"
	$Dock/Scouting/Trip.visible = sending or done
	if done:
		$Dock/Scouting/Trip.value = 1.0
		$Dock/Scouting/Trip/Status.text = "Все улики собраны"


func _building() -> void:
	var kind: String = game.buildings[inspected]
	$Shade/Building/Picture.texture = load("res://art/buildings/%s.png" % kind)
	$Shade/Building/Repair.visible = kind == "castle"
	$Shade/Building/Demolish.visible = kind != "castle"
	if kind == "castle":
		$Shade/Building/Name.text = "Замок"
		$Shade/Building/Stat.text = "Прочность  %d / %d" % [game.hp, game.rules.castle_hp]
		$Shade/Building/Detail.text = "Ремонт раз в день. Очагов тумана • %d" % game.corruption.size()
		$Shade/Building/Repair.text = "Ремонт +%d  •  %d дерева" % [game.rules.repair_hp, game.rules.repair_cost]
	else:
		var spec: Resource = game.rules.buildings[kind]
		$Shade/Building/Name.text = spec.title
		$Shade/Building/Stat.text = "%s   •   Рабочих мест  %d" % [spec.profession, spec.slots]
		$Shade/Building/Detail.text = "При разборе лишние работники освободятся."
		if kind == "hunting_lodge":
			$Shade/Building/Detail.text = "Охотник в городе сокращает путь через лес."
		$Shade/Building/Demolish.text = "Разобрать  •  вернуть %d дерева" % floori(spec.wood * 0.5)
