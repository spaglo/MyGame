extends Panel

const Game = preload("res://sim/game.gd")
const Hypothesis = preload("res://ui/dialogs/hypothesis.tscn")
const Clue = preload("res://ui/dialogs/clue.tscn")


func refresh(game: Game, speed: int) -> void:
	var possible := game.hypotheses()
	for child in $Hypotheses.get_children() + $Scroll/Clues.get_children():
		child.get_parent().remove_child(child)
		child.queue_free()
	for title in game.rules.hypotheses:
		var chip := Hypothesis.instantiate()
		chip.get_node("Name").text = title
		chip.get_node("Strike").visible = title not in possible
		if title not in possible:
			chip.get_node("Name").modulate = Color("84958f")
			chip.color = Color("172e37")
		$Hypotheses.add_child(chip)
	var reports := game.investigation.reports
	$Intro.visible = reports.is_empty()
	$Scroll.visible = not reports.is_empty()
	$Scroll.scroll_vertical = 0
	for index in range(reports.size() - 1, -1, -1):
		var clue := reports[index]
		var row := Clue.instantiate()
		row.get_node("Name").text = clue.title
		if not clue.verified:
			row.get_node("Name").text = "Ложный след • " + clue.title
			row.get_node("Name").add_theme_color_override("font_color", Color("ffac8f"))
			row.get_node("Name").add_theme_font_size_override("font_size", 18)
		row.get_node("Source").text = "%s   •   Участок %d, %d" % [clue.source, clue.cell.x + 1, clue.cell.y + 1]
		row.get_node("Description").text = clue.description
		$Scroll/Clues.add_child(row)
	var busy := not game.expedition.is_empty()
	var can_send: bool = not busy and game.clues.size() < game.rules.clues.size()
	$Status.visible = not can_send
	$Status.text = "Разведчик в пути. Закройте досье, чтобы продолжить." if busy else "Все улики собраны"
	$Cost.text = "Вылазка • %d еды     Время в пути и риск гибели" % game.rules.scout_food
	for control in [$Cost, $Warrior, $Lumberjack, $Hunter]:
		control.visible = can_send
	if can_send:
		var path := game.scout_route()
		for role in Game.SCOUTS:
			var spec: Resource = game.rules.buildings[Game.SCOUTS[role]]
			var seconds := ceili(game.scout_time(role, path) * game.rules.tick_seconds / speed)
			var duration := "%d с" % seconds if not path.is_empty() else "нет пути"
			var button: Button = get_node(role.capitalize())
			button.text = "%s · %s · %d%%" % [spec.scout_name, duration, roundi(100 * spec.death_chance)]
	$Counter.theme_type_variation = &""
	$Counter.text = "Оберег • определите угрозу"
	if game.ward:
		$Counter.text = "Оберег установлен"
	elif possible.size() == 1:
		$Counter.text = "Установить оберег  •  %d дерева" % game.rules.ward_wood
		$Counter.theme_type_variation = &"ActionButton"
