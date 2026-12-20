extends "res://ui/dialogs/modal.gd"

const NAMES := ["Снабжение", "Оборона", "Знания"]
const TINT := [GREEN, LIGHT, BLUE]
const ICONS := ["food", "castle", "book"]


func contents() -> void:
	heading("Исследования", "У каждой ветви одна основа и два продолжения. Учёный ведёт одно исследование или одну экспертизу за раз.", "T   /   Библиотека")
	for column in Studies.BRANCHES.size():
		var x := 30 + column * 384
		var tint: Color = TINT[column]
		picture(x+2, 116, 35, 35, "icons/" + ICONS[column])
		caption(x+49, 114, 306, 42, NAMES[column], 24, tint, 0, true)
		var branch: Array = Studies.BRANCHES[column]
		var line_color := tint if g.studies.learned(branch[0]) else EDGE
		box(x+15, 267, 2, 181, line_color)
		for row in 3:
			var id: String = branch[row]
			var data: Array = Studies.TECH[id]
			var pos := 164 + row * 116
			var shift := 31 if row else 0
			if row:
				box(x+15, pos+51, 16, 2, line_color)
			var n := column * 3 + row
			var w := 372 - shift
			var left := x + shift
			card(left, pos, w, 104, "pick:tech:%d" % n, index == n, data[4])
			var status := "%d дерева   •   %d с" % [data[2], seconds(g.study_time(id))]
			var tone := DIM
			if g.studies.learned(id):
				status = "Изучено"
				tone = GREEN
			elif g.studies.topic == id:
				status = "В работе   •   %d с" % seconds(g.studies.eta)
				tone = LIGHT
			elif row and not g.studies.learned(branch[0]):
				status = "Нужно   •   " + Studies.TECH[branch[0]][0]
			caption(left+16, pos+9, w-32, 34, data[0], 22, TEXT, 0, true)
			caption(left+16, pos+55, w-32, 33, status, 16, tone)
			if g.studies.topic == id:
				gauge(left+15, pos+90, w-30, 1.0 - (g.studies.eta - part) / g.studies.duration, LIGHT)
	var chosen: String = Studies.BRANCHES[floori(index / 3.0)][index % 3]
	var topic: Array = Studies.TECH[chosen]
	box(30, 518, 1140, 115, INSET)
	caption(48, 529, 575, 42, topic[0], 26, LIGHT, 0, true)
	caption(566, 532, 582, 33, describe_study(), 17, BLUE, 2)
	var description: String = topic[4]
	if chosen == "pitch":
		description += " Образец смолы сократит срок до 2 тактов."
	body(48, 575, 1085, 50, description)
	btn(30, 654, 224, 52, "Жители   •   R", "roster")
	btn(266, 654, 229, 52, "Улики   •   E", "dossier")
	var status := g.studies.blocked(chosen)
	var fuel := " + смола" if chosen == "pitch" and g.resin else ""
	if status == "" and not g.slots("library"):
		btn(812, 654, 358, 52, "Выбрать библиотеку", "build_library", true)
	elif status == "" and not g.on_duty("scholar"):
		btn(812, 654, 358, 52, "Назначить учёного", "roster", true)
	else:
		if status == "" and g.wood < topic[2]:
			status = "Не хватает дерева"
		if status == "" and g.tick + topic[3] > g.end_tick:
			status = "Не успеем до конца обороны"
		btn(782, 654, 388, 52, "Изучить   •   %d дерева" % topic[2] + fuel if status == "" else status, "study:" + chosen, true, status != "", "", 16)
	caption(505, 657, 265, 44, "Изучено  %d / %d" % [g.studies.completed.size(), Studies.TECH.size()], 18, DIM, 1)
