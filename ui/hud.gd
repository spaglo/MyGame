extends Control

signal action(id: String)

const Game = preload("res://sim/game.gd")
const Modal = preload("res://ui/dialogs/modal.gd")
const WatchPanel = preload("res://ui/dialogs/watch.gd")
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
var _fraction := 0.0
var _warning := {}


func _ready() -> void:
	for panel in $Shade.get_children():
		if panel is Modal:
			panel.command.connect(action.emit)
	for button in find_children("*", "Button", true, false):
		if button.has_meta("action"):
			button.pressed.connect(action.emit.bind(button.get_meta("action")))


func open(id: String) -> void:
	overlay = id
	if id == "roster":
		$Shade/Roster.focus_resident(game)
	if id == "dossier":
		$Shade/Dossier.focus_latest(game)


func reset() -> void:
	for panel in $Shade.get_children():
		if panel is Modal:
			panel.reset()
	_fraction = 0.0
	paused = true
	speed = 1
	overlay = ""
	message("")


func pick(parts: PackedStringArray) -> void:
	var current := $Shade.get_node(overlay.to_pascal_case())
	if current is Modal:
		current.choose(parts)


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
	$Toast.position.y = size.y - 243 - $Toast.size.y if overlay.is_empty() else minf(size.y - $Toast.size.y - 8, size.y * 0.5 + 383)
	$Toast.position.x = roundf((size.x - $Toast.size.x) / 2)
	notice_left = 3.4 if $Toast.visible else 0.0


func _process(delta: float) -> void:
	if notice_left > 0:
		notice_left -= delta
		if notice_left <= 0:
			$Toast.hide()


func progress(fraction: float) -> void:
	_fraction = fraction
	var ticks: int = game.rules.ticks_per_day
	$Header/Phase.value = 1.0 if game.result == "win" else (game.tick % ticks + fraction) / ticks
	if not game.expedition.is_empty():
		var remaining: float = game.expedition.eta - fraction
		scouting.get_node("Trip").value = 1.0 - remaining / game.expedition.duration
		scouting.get_node("Trip/Status").text = "До возврата  %d с" % ceili(remaining * game.rules.tick_seconds / speed)
	var distance := game.undead.nearest()
	$Danger.visible = distance > 0 and game.result == ""
	if distance > 0:
		var seconds := ceili((distance - fraction) * game.rules.tick_seconds / speed)
		$Danger.text = "Отрядов • %d     До ворот %d с" % [game.undead.units.size(), seconds]
	var watch := game.watch
	var waiting := watch.wait_ticks(game.tick)
	$Watch.text = "Городской дозор  •  G"
	$Research.text = "Исследования  •  T"
	if game.studies.eta:
		var job: String = "Экспертиза" if game.studies.job == "analysis" else Game.Studies.TECH[game.studies.topic][0]
		$Research.text = "%s  •  %d с  •  T" % [job, ceili((game.studies.eta - fraction) * game.rules.tick_seconds / speed)]
	elif not game.studies.completed.is_empty():
		$Research.text = "Исследования  •  %d из %d  •  T" % [game.studies.completed.size(), Game.Studies.TECH.size()]
	if watch.converts:
		$Watch.text = "Дозор  •  Под влиянием %d  •  Предел %d" % [watch.converts, watch.majority(game.population)]
	$Watch.add_theme_color_override("font_color", RED if watch.converts else TEXT)
	if watch.eta:
		var title := "Патруль" if watch.order == "patrol" else "Проверка"
		$Watch.text = "%s  %d с    •    Под влиянием %d из %d" % [title, ceili((watch.eta - fraction) * game.rules.tick_seconds / speed), watch.converts, game.population]
	elif waiting:
		var ready := ceili((waiting - fraction) * game.rules.tick_seconds / speed)
		$Watch.text = "Дозор через %d с   •   Клятв %d   •   Порог %d" % [ready, watch.converts, watch.majority(game.population)]
		if game.tick + waiting >= game.rules.days * game.rules.ticks_per_day:
			$Watch.text = "Дозор завершён   •   Клятв %d   •   Порог %d" % [watch.converts, watch.majority(game.population)]
	$Intel.visible = not _warning.is_empty() and game.result == ""
	if $Intel.visible:
		var left := ceili((_warning.departure - fraction) * game.rules.tick_seconds / speed)
		if _warning.kind in WatchPanel.EVENTS:
			var advice := "Открыть дозор  •  G"
			if watch.order == "patrol" and watch.eta >= _warning.departure:
				advice = "Патруль на месте"
			elif waiting >= _warning.departure:
				advice = "Патруль не успеет  •  G"
			elif not waiting and _warning.departure <= game.rules.patrol_ticks:
				advice = "Пора выслать патруль  •  G"
			$Intel.text = "%s через %d с\n%s" % [WatchPanel.EVENTS[_warning.kind], left, advice]
			return
		var header: String = Game.ALARMS[_warning.kind]
		var hint := "К досье   •   E"
		match _warning.kind:
			"ram": hint = "Тропа перекрыта" if game.barrier else "Подготовить завал   •   E"
			"ritual": hint = "Оберег готов" if game.prepared == "Некромант" else "Обсудить защиту   •   E"
			"infect", "hex": hint = "Проверить жителей   •   R"
			"brood", "hunt": hint = "Проверить оборону   •   B"
		$Intel.text = "%s через %d с\n%s" % [header, left, hint]


func refresh() -> void:
	_warning = game.warning()
	$Header.refresh(game, paused, speed)
	_mission()
	_dock()
	var day := game.next_arrival_day()
	$Chronicle.text = "Летопись  •  Приём на %d-й день  •  J" % day if day else "Летопись   •   J"
	$Chronicle.tooltip_text = game.arrival_blocker() if day else ""
	var hurt := 0
	for person in game.people.roster:
		hurt += int(person.wound > 0)
	var health := "Все здоровы"
	if hurt or game.people.sick():
		health = "Болеют %d  •  Ранены %d" % [game.people.sick(), hurt]
	if game.panic:
		health = "Паника  %d / %d" % [game.panic, game.rules.panic_ticks]
	var mood := game.people.average()
	$Morale.text = "Дух  %d    •    %s    •    R" % [mood, health]
	$Morale.add_theme_color_override("font_color", RED if mood < 35 or hurt or game.people.sick() else MINT)
	$Morale.tooltip_text = "Среднее настроение. Если дух ниже 20 в течение %d тактов, жители покинут город." % game.rules.panic_ticks
	$Shade.visible = not overlay.is_empty()
	$Dimmer.visible = $Shade.visible
	for panel in $Shade.get_children():
		panel.visible = panel.name.to_lower() == overlay
		if panel.visible and panel is Modal:
			panel.refresh(game, speed, _fraction)
	match overlay:
		"journal": _journal()
		"watch": $Shade/Watch.refresh(game, speed, _fraction)
		"building": _building()
		"end": _outcome()


func _outcome() -> void:
	var enemy := game.controller.identity()
	$Shade/End/Seed.text = "Партия № %d    •    Противник — %s" % [game.match_number, enemy]
	$Shade/End/Outcome.text = "Город выстоял!" if game.result == "win" else game.log.front()
	$Shade/End/Town.text = "День %d    •    Замок %d    •    Жители %d    •    Дух %d" % [game.day, game.hp, game.population, game.people.average()]
	var battle := "Остановлено %d из %d    •    Потерь %d    •    Прибыло %d" % [game.undead.stopped, game.undead.spawned, game.losses, game.arrivals]
	match enemy:
		"Культ":
			battle = "Под влиянием %d из %d    •    Снято клятв %d    •    Перехватов %d" % [game.watch.converts, game.population, game.watch.freed, game.watch.stopped]
		"Хищник":
			battle = "Нападений %d    •    Ранений %d    •    Потерь %d" % [game.dangers.attacks, game.dangers.victims, game.losses]
		"Заражение":
			battle = "Случаев болезни %d    •    Болеют %d    •    Потерь %d" % [game.dangers.infestations, game.people.sick(), game.losses]
		"Рой":
			battle = "Гнёзд %d    •    Волн %d    •    Остановлено %d из %d" % [game.nests.size(), game.dangers.attacks, game.undead.stopped, game.undead.spawned]
		"Ведьма":
			battle = "Проклятий %d    •    Дух %d    •    Паника %d из %d" % [game.dangers.spells, game.people.average(), game.panic, game.rules.panic_ticks]
	$Shade/End/Battle.text = battle
	var marks := game.investigation.results()
	var plan := game.prepared if game.prepared != "" else "нет"
	$Shade/End/Evidence.text = "Отмечено %d из %d    •    Верно %d    •    Защита — %s" % [marks.marked, marks.total, marks.right, plan]


func _journal() -> void:
	var panel := $Shade/Journal
	var day := game.next_arrival_day()
	var blocker := game.arrival_blocker()
	panel.get_node("Arrivals").text = "Следующий приём • день %d" % day if day else "Приём жителей завершён"
	panel.get_node("Capacity").text = "Жители %d / %d     Свободно %d     Прибыло %d     Потери %d" % [game.population, game.housing(), game.available(), game.arrivals, game.losses]
	var status := "Город готов" if blocker.is_empty() else blocker
	var reserve := maxi(game.rules.arrival_reserve, game.rules.arrival_food)
	panel.get_node("Supply").text = "%s. Запас от %d, на приём уйдёт %d еды." % [status, reserve, game.rules.arrival_food] if day else "До конца обороны новые жители уже не придут."
	panel.get_node("Guard").text = "Воинов у ворот %d    •    Под влиянием %d    •    Патруль пресёк %d" % [game.on_duty("warrior"), game.watch.converts, game.watch.stopped]
	panel.get_node("Enemies").text = "На подходе %d     Остановлено %d     Прорвалось к замку %d" % [game.undead.units.size(), game.undead.stopped, game.undead.spawned - game.undead.stopped - game.undead.units.size()]
	panel.get_node("Scroll/Feed").text = "\n".join(game.journal)
	panel.get_node("Scroll").scroll_vertical = 0


func _mission() -> void:
	var label := "Продержитесь %d дней" % game.rules.days
	var hint := "Постройте ферму на поляне"
	var book := game.investigation
	if game.slots("farm") > 0:
		hint = "Назначьте трёх фермеров"
	if game.workers.farmer >= 3:
		if game.slots("lodge") == 0:
			hint = "Постройте домик лесоруба"
		elif game.workers.lumberjack == 0:
			hint = "Назначьте лесоруба"
		elif game.slots("barracks") == 0 or game.workers.warrior == 0:
			hint = "Нужны казарма и воины"
		elif book.reports.is_empty():
			hint = "Выберите место разведки   •   Tab"
		elif book.count("") > 0:
			hint = "Разберите новые улики   •   E"
		elif book.hypothesis == "" or book.count(book.hypothesis) == 0:
			hint = "Примите версию в досье   •   E"
		elif game.prepared != book.hypothesis:
			hint = "Подготовьте защиту   •   E"
		elif book.files(book.hypothesis) < 2:
			hint = "Сверьте следы в двух местах"
		elif not game.slots("library"):
			hint = "Библиотека откроет исследования"
		else:
			hint = "Ваша версия  •  " + book.hypothesis
	if not game.expedition.is_empty():
		hint = "Поиск  •  " + Game.Layout.SITES[game.expedition.site]
	if game.hp <= game.rules.castle_hp - game.rules.repair_hp and game.repair_day() <= game.day and game.wood >= game.rules.repair_cost:
		hint = "Нажмите на замок для ремонта"
	if _warning.get("kind") == "ram" and not game.barrier:
		hint = "Перекройте тропу в досье   •   E"
	if game.watch.converts and not game.watch.wait_ticks(game.tick):
		hint = "Проверьте жителей через дозор   •   G"
	if game.watch.converts + 1 == game.watch.majority(game.population) and game.watch.converts > 0:
		hint = "Ещё одна клятва — и город падёт"
	if game.people.sick():
		hint = "Нужен лекарь или карантин   •   R"
	if game.people.average() < 35:
		hint = "Дух падает. Нужна часовня"
	if game.hunger > 0:
		hint = "Голод! Увеличьте добычу еды"
	if selected != "":
		var spec: Resource = game.rules.buildings[selected]
		label = "%s    •    %d×%d" % [spec.title, spec.size, spec.size]
		hint = "ЛКМ по клетке  ·  ПКМ для отмены"
		if selected == "wall":
			hint = "Проведите ряд мышью  ·  ПКМ — выход"
		elif selected == "gate":
			hint = "Выберите клетку или секцию стены"
	elif paused and game.tick == 0 and game.workers.farmer >= 3 and game.workers.warrior > 0:
		hint = "Нажмите пробел, чтобы начать"
	if game.result != "":
		label = "Город выстоял" if game.result == "win" else "Город пал"
		hint = "Ход партии — в летописи"
	$Mission/Title.text = label
	$Mission/Hint.text = hint
	$Mission/Hint.add_theme_color_override("font_color", RED if game.hunger or game.panic else TEXT)


func _dock() -> void:
	for kind in Game.QUICK:
		var spec: Resource = game.rules.buildings[kind]
		var card: Button = $Dock/Construction.get_node(kind.to_pascal_case())
		card.tooltip_text = "%d×%d    •    %s" % [spec.size, spec.size, spec.description]
		card.set_pressed_no_signal(selected == kind)
		card.get_node("Wood").text = str(spec.wood)
		card.get_node("Wood").add_theme_color_override("font_color", TEXT if game.wood >= spec.wood else RED)
		if card.has_node("Food"):
			card.get_node("Food").text = str(spec.food)
			card.get_node("Food").add_theme_color_override("font_color", TEXT if game.food >= spec.food else RED)
		card.get_node("Title").text = spec.title
		var row := jobs.get_node(spec.role.capitalize())
		row.get_node("Role").text = spec.profession
		var away: int = game.workers[spec.role] - game.on_duty(spec.role)
		if away:
			row.get_node("Role").text += "   −%d" % away
		row.get_node("Role").add_theme_color_override("font_color", Color("f5cd7a") if away else TEXT)
		row.get_node("Count").text = "%d / %d" % [game.workers[spec.role], game.slots(kind)]
	$Dock/Jobs/Free.text = "Свободно  %d" % game.available()
	$Dock/Jobs/Free.add_theme_color_override("font_color", MINT if game.available() > 0 else DIM)
	var book := game.investigation
	var unknown := book.count("")
	$Dock/Scouting/Found.text = "Улики   %d" % book.reports.size()
	scouting.get_node("Dossier").text = "Разобрать %d   •   E" % unknown if unknown else "Досье угроз   •   E"
	scouting.get_node("Dossier").add_theme_color_override("font_color", Color("f5cd7a") if unknown else TEXT)
	var sending := not game.expedition.is_empty()
	scouting.get_node("Trip").visible = sending
	scouting.get_node("Expedition").text = "Отряд в пути   •   Tab" if sending else "Вылазка   •   Tab"
	scouting.get_node("Dispatch").visible = not sending
	scouting.get_node("Dispatch").text = "Версия  •  " + book.hypothesis if book.hypothesis != "" else "Выберите место поисков"


func _building() -> void:
	var kind: String = game.buildings[inspected]
	$Shade/Building/Picture.texture = load("res://art/buildings/%s.png" % kind)
	$Shade/Building/Repair.visible = kind == "castle"
	$Shade/Building/Demolish.visible = kind != "castle"
	$Shade/Building/Staff.visible = true
	$Shade/Building/Reinforce.visible = false
	$Shade/Building/Staff.text = "Жители   •   R"
	$Shade/Building/Fire.visible = false
	$Shade/Building/Hire.visible = false
	$Shade/Building/Context.text = "Меню построек   •   B"
	if kind == "castle":
		$Shade/Building/Name.text = "Замок"
		$Shade/Building/Stat.text = "Прочность  %d / %d" % [game.hp, game.rules.castle_hp]
		$Shade/Building/Context.text = "Дозор   •   G"
		var next := game.repair_day()
		var ready := "Сейчас доступен" if next <= game.day else "Доступен с %d-го дня" % next
		if next > game.rules.days:
			ready = "Больше не успеем"
		var actual := mini(game.rules.castle_hp - game.hp, game.rules.repair_hp)
		if actual == 0:
			ready = "Замок цел"
		var later: int = game.day + game.rules.repair_days
		var after := "Затем с %d-го дня" % later if later <= game.rules.days else "Последняя починка"
		$Shade/Building/Detail.text = "Ремонт раз в %d дн.    •    До %d прочности\n%s" % [game.rules.repair_days, game.rules.repair_hp, ready]
		if actual > 0 and next <= game.day:
			$Shade/Building/Detail.text += "    •    " + after
		$Shade/Building/Repair.text = "Починить +%d  •  %d дерева" % [actual, game.rules.repair_cost]
		$Shade/Building/Repair.disabled = actual == 0 or next > game.day
	else:
		var spec: Resource = game.rules.buildings[kind]
		$Shade/Building/Name.text = spec.title
		var stat := "Участок   %d × %d" % [spec.size, spec.size]
		if spec.role != "":
			stat += "   •   %s  %d / %d" % [spec.profession, game.workers[spec.role], game.slots(kind)]
			$Shade/Building/Fire.visible = true
			$Shade/Building/Hire.visible = true
			$Shade/Building/Hire.tooltip_text = "Назначить свободного жителя на эту работу"
			$Shade/Building/Fire.tooltip_text = "Освободить одного работника"
			$Shade/Building/Hire.disabled = game.available() <= 0 or game.workers[spec.role] >= game.slots(kind)
			$Shade/Building/Fire.disabled = game.on_duty(spec.role) <= 0
		if spec.durability > 0:
			stat += "   •   Прочность %d" % game.grid.durability[inspected]
			$Shade/Building/Staff.visible = false
			$Shade/Building/Reinforce.visible = true
			$Shade/Building/Reinforce.text = "Укрепить +30  •  смола %d" % game.resin
			$Shade/Building/Reinforce.disabled = game.resin == 0 or inspected in game.reinforced
			$Shade/Building/Reinforce.tooltip_text = "Смолу приносят из глубокого леса. Она также ускоряет изучение горящей смолы."
		$Shade/Building/Stat.text = stat
		$Shade/Building/Detail.text = spec.description
		$Shade/Building/Demolish.text = "Разобрать  •  вернуть %d дерева" % floori(spec.wood * 0.5)
		match kind:
			"library": $Shade/Building/Context.text = "Исследования   •   T"
			"tavern": $Shade/Building/Context.text = "Пригласить за %d еды" % game.rules.recruit_food
			"wall": $Shade/Building/Context.text = "Ворота за %d дерева" % game.rules.buildings.gate.wood
			"barracks": $Shade/Building/Context.text = "Дозор   •   G"
			"hunting_lodge": $Shade/Building/Context.text = "Вылазка   •   Tab"
