extends Panel

const Game = preload("res://sim/game.gd")
const Hypothesis = preload("res://ui/dialogs/hypothesis.tscn")
const Clue = preload("res://ui/dialogs/clue.tscn")


func refresh(game: Game) -> void:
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
	$Intro.visible = game.clues.is_empty()
	$Scroll.visible = not game.clues.is_empty()
	for clue in game.clues:
		var row := Clue.instantiate()
		row.get_node("Name").text = clue.title
		row.get_node("Source").text = "%s   •   Участок %d, %d" % [clue.source, clue.cell.x + 1, clue.cell.y + 1]
		row.get_node("Description").text = clue.description
		$Scroll/Clues.add_child(row)
	var busy := not game.expedition.is_empty()
	var can_send: bool = not busy and game.clues.size() < game.rules.clues.size()
	$Status.visible = not can_send
	$Status.text = "Разведчик в пути. Закройте досье, чтобы продолжить." if busy else "Все улики собраны"
	$Cost.text = "Запасы на вылазку • %d ед. еды" % game.rules.scout_food
	for control in [$Cost, $Warrior, $Lumberjack]:
		control.visible = can_send
	$Counter.theme_type_variation = &""
	$Counter.text = "Оберег • определите угрозу"
	if game.ward:
		$Counter.text = "Оберег установлен"
	elif possible.size() == 1:
		$Counter.text = "Установить оберег  •  %d дерева" % game.rules.ward_wood
		$Counter.theme_type_variation = &"ActionButton"
