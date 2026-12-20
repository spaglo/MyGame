extends "res://ui/dialogs/modal.gd"


func contents() -> void:
	heading("Строительство", "Выберите здание, проверьте цену и укажите место на поляне. Красным отмечено то, на что сейчас не хватает запасов.", "B   /   Меню построек")
	for i in Game.KINDS.size():
		var kind: String = Game.KINDS[i]
		var data: Resource = g.rules.buildings[kind]
		var x := 30 + 164 * (i % 7)
		var y := 115 + 186 * floori(i / 7.0)
		card(x, y, 156, 178, "pick:kind:%d" % i, i == index, data.description)
		caption(x+10, y+6, 73, 21, "%d×%d" % [data.size, data.size], 15, LIGHT)
		var amount := g.buildings.values().count(kind)
		if amount > 0:
			caption(x+79, y+6, 66, 21, "Есть %d" % amount, 14, GREEN, 2)
		picture(x+38, y+17, 80, 80, "buildings/" + kind)
		caption(x+6, y+94, 144, 52, data.title, 15, TEXT, 1, false, true)
		price(x+20, y+146, data.wood, data.food)
	var chosen: String = Game.KINDS[index]
	var spec: Resource = g.rules.buildings[chosen]
	box(30, 495, 1140, 146, INSET)
	picture(44, 500, 130, 130, "buildings/" + chosen)
	caption(185, 506, 612, 41, spec.title, 29, LIGHT, 0, true)
	body(185, 551, 587, 78, spec.description)
	caption(788, 515, 360, 29, "Участок  %d × %d     •     %d клет." % [spec.size, spec.size, spec.size ** 2], 17, BLUE)
	caption(788, 551, 360, 27, building_post(chosen), 16)
	if spec.durability > 0:
		caption(788, 588, 360, 28, "Прочность  %d" % (spec.durability + (20 if g.studies.learned("craft") else 0)), 16, GREEN)
	else:
		price(790, 594, spec.wood, spec.food)
	caption(32, 665, 518, 39, "В запасе   •   дерево %d   •   еда %d" % [floori(g.wood), floori(g.food)], 18, DIM)
	var enough: bool = g.wood >= spec.wood and g.food >= spec.food
	btn(855, 656, 315, 53, "Выбрать место" if enough else "Не хватает запасов", "build_" + chosen, true, not enough)
	btn(581, 656, 258, 53, "Назначить жителей", "roster")
