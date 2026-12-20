extends Panel

const Game = preload("res://sim/game.gd")


func refresh(game: Game, paused: bool, speed: int) -> void:
	var flow := game.income()
	_update_stock($Resources/Food/Line, game.food, flow.x)
	_update_stock($Resources/Wood/Line, game.wood, flow.y)
	$Resources/People/Line/Value.text = "%d / %d" % [game.population, game.housing()]
	$Resources/People.tooltip_text = "Жители и доступное жильё"
	$Speed.tooltip_text = "Скорость 1×, 2× или 4×"
	$Resources/Castle/Line/Value.text = "%d / %d" % [game.hp, game.rules.castle_hp]
	$Day.text = "День %d / %d" % [game.day, game.rules.days]
	$Pause.theme_type_variation = &"ActionButton" if paused else &""
	$Pause.text = "Пауза"
	if paused:
		$Pause.text = "Начать" if game.tick == 0 else "Продолжить"
	$Speed.text = "%d×" % speed


func _update_stock(line: HBoxContainer, stock: float, change: float) -> void:
	line.get_node("Value").text = str(floori(stock))
	var rate: Label = line.get_node("Change")
	rate.text = "" if is_zero_approx(change) else ("%+.1f" % change).replace(".", ",")
	rate.add_theme_color_override("font_color", Color("a5e29b") if change > 0 else Color("ff9978"))
