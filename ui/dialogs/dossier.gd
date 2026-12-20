extends "res://ui/dialogs/modal.gd"

const PER_PAGE := 6
var comparing := false
var other := 0


func choose(parts: PackedStringArray) -> void:
	match parts[1]:
		"compare":
			comparing = not comparing
			other = maxi(0, index - 1) if index else mini(1, g.investigation.reports.size() - 1)
		"left": index = int(parts[2])
		"right": other = int(parts[2])
		"focus":
			index = int(parts[2])
			comparing = false
		_: super(parts)
	if not comparing and parts[1] == "focus":
		page = floori((g.investigation.reports.size() - 1 - index) / float(PER_PAGE))


func focus_latest(model: Game) -> void:
	comparing = false
	index = maxi(0, model.investigation.reports.size() - 1)
	for i in model.investigation.reports.size():
		if model.investigation.reports[i].tick >= model.investigation.reports[index].tick:
			index = i
	page = maxi(0, floori((model.investigation.reports.size() - 1 - index) / float(PER_PAGE)))


func contents() -> void:
	var book := g.investigation
	var count := book.reports.size()
	var finished := g.result != ""
	if comparing and count:
		_compare()
		return
	if finished:
		heading("Разбор расследования", "Ложные и посторонние следы относятся к «Сомнению». Верность отметок видна только после партии.")
	else:
		heading("Досье угроз", "1. Отнесите улику к угрозе.     2. Примите рабочую версию.     3. Подготовьте защиту.     Своё решение можно изменить.", "E   /   Расследование")
	if count == 0:
		_empty(finished)
		return
	index = clampi(index, 0, count - 1)
	btn(546, 23, 243, 40, "Сопоставить улики" if count > 1 else "Все наблюдения", "pick:compare:1")
	_ledger()
	var report := book.reports[index]
	_finding(report, finished)
	if finished:
		_review(report)
	else:
		_labels(report)
		_preparation(report)


func _empty(finished: bool) -> void:
	box(30, 118, 1140, 248, INSET)
	var value := "Разведчики не принесли улик" if finished else "Сначала нужен след"
	caption(70, 141, 1060, 52, value, 34, LIGHT, 1, true)
	caption(140, 212, 920, 63, "Выберите место и разведчика. Все улики поступают без отметки. У каждого следа может быть и вполне обычное объяснение.", 19, TEXT, 1, false, true)
	if not finished:
		var report := g.warning()
		if report.get("kind") == "ram":
			btn(244, 293, 330, 49, "Выбрать маршрут   •   Tab", "expedition")
			btn(590, 293, 370, 49, "Тропа перекрыта" if g.barrier else "Завал   •   %d дерева" % g.rules.barrier_wood, "barrier", true, g.barrier)
		else:
			btn(435, 293, 330, 49, "Выбрать маршрут   •   Tab", "expedition", true)
	caption(31, 383, 1010, 42, "Справочник угроз", 25, LIGHT, 0, true)
	for i in IDS.size():
		var label: String = g.rules.hypotheses[i]
		var x := 30 + (i % 3) * 384
		var y := 440 + 141 * floori(i / 3.0)
		box(x, y, 372, 131)
		picture(x+13, y+13, 35, 35, "sigils/" + IDS[i])
		caption(x+61, y+12, 290, 34, label, 22, TEXT, 0, true)
		body(x+14, y+51, 346, 74, Evidence.GUIDES[label][1], DIM, 15)


func _ledger() -> void:
	var count := g.investigation.reports.size()
	caption(30, 111, 273, 38, "Находки   •   %d" % count, 24, LIGHT, 0, true)
	pager(30, 603, 280, PER_PAGE, count)
	for offset in PER_PAGE:
		var i := count - 1 - page * PER_PAGE - offset
		if i < 0:
			break
		var r := g.investigation.reports[i]
		var y := 158 + 74 * offset
		card(30, y, 280, 68, "pick:clue:%d" % i, index == i, r.title)
		caption(44, y+5, 253, 27, r.title, 16, TEXT)
		caption(44, y+31, 253, 29, "Без отметки" if r.label == "" else r.label, 15, DIM if r.label == "" else LIGHT)
	if g.result == "":
		btn(30, 659, 280, 48, "Новая вылазка   •   Tab", "expedition")
	else:
		btn(30, 659, 280, 48, "Итоги партии", "cancel")


func _finding(report: Dictionary, finished: bool) -> void:
	box(328, 117, 842, 188, INSET)
	caption(347, 125, 537, 39, report.title, 27, LIGHT, 0, true)
	caption(868, 128, 284, 31, "%s    •    Осмотров %d" % [Layout.SITES[report.site], report.visits], 15, DIM, 2)
	caption(347, 166, 799, 25, "Источник   •   %s   /   %s   /   день %d" % [report.source, g.job_title(report.role), mini(g.rules.days, 1 + floori(float(report.tick) / g.rules.ticks_per_day))], 15, BLUE)
	body(347, 196, 798, 52, report.description)
	if report.detail != "":
		var prefix := "Экспертиза" if report.analyzed else "Мнение специалиста"
		body(347, 246, 801, 55, prefix + "   •   " + report.detail, GREEN, 16)
	elif not finished:
		var eta: int = 1 if g.studies.learned("lore") else g.rules.analyze_ticks
		var title := "Экспертиза   •   %d дерева, %d с" % [g.rules.analyze_wood, seconds(eta)]
		if g.studies.eta and g.studies.report == index:
			title = "Идёт экспертиза"
		caption(347, 249, 442, 39, describe_study(), 16, DIM)
		btn(798, 247, 350, 42, title, "analyze:%d" % index, false, g.studies.eta > 0, "Откроет подробность. Противника выбираете вы.")
	else:
		caption(347, 247, 744, 32, "След не был уточнён.", 16, DIM)


func _labels(report: Dictionary) -> void:
	caption(330, 311, 528, 39, "К какой угрозе относится улика?", 23, LIGHT, 0, true)
	caption(843, 314, 325, 29, "Метка   •   " + (report.label if report.label != "" else "не выбрана"), 16, BLUE, 2)
	for i in IDS.size():
		var x := 328 + (i % 3) * 284
		var y := 354 + floori(i / 3.0) * 53
		var label: String = g.rules.hypotheses[i]
		card(x, y, 274, 47, "mark:%d:%s" % [index, label], report.label == label, Evidence.GUIDES[label][1])
		picture(x+12, y+7, 33, 33, "sigils/" + IDS[i])
		caption(x+55, y, 171, 47, label, 17, LIGHT if report.label == label else TEXT)
		caption(x+220, y, 39, 47, str(g.investigation.count(label)), 16, DIM, 2)
	btn(328, 462, 182, 38, "Сомнение", "mark:%d:Сомнение" % index, report.label == "Сомнение", false, "Возможная ложная наводка.")
	btn(519, 462, 180, 38, "Снять метку", "mark:%d:" % index, false, report.label == "")
	var active: bool = report.label == g.investigation.hypothesis and report.label != ""
	var named: bool = report.label in g.rules.hypotheses
	var adopt: String = "Версия принята" if active else ("Принять версию • " + report.label if named else "Сначала выберите угрозу")
	btn(710, 462, 460, 38, adopt, "theory:" + report.label, named and not active, not named or active)


func _preparation(report: Dictionary) -> void:
	var book := g.investigation
	var theory := book.hypothesis
	var chosen := theory if theory != "" else "не принята"
	var prep: String = Evidence.GUIDES[g.prepared][0] if g.prepared != "" else "нет"
	box(328, 516, 842, 127, INSET)
	caption(346, 522, 405, 35, "Версия   •   " + chosen, 19, LIGHT)
	caption(705, 522, 444, 35, "Защита   •   " + prep, 17, GREEN if g.prepared != "" else DIM, 2)
	var hint := "Укажите угрозу и примите версию. Две точки под общей версией продлевают связь с разведкой."
	var label: String = report.label
	if label in g.rules.hypotheses:
		hint = Evidence.GUIDES[label][1]
	elif label == "Сомнение":
		hint = "Сомнительные находки сохраняются отдельно. Отправьте специалиста на повторный осмотр."
	body(346, 560, 802, 51, hint, TEXT, 16)
	var sites := book.files(theory) if theory != "" else 0
	var status := "Для подготовки нужен воин. Смена защиты стоит %d дерева." % g.rules.switch_wood
	if theory != "":
		status = "Мест по версии • %d / 2. " % mini(sites, 2) + ("Связь с разведкой постоянная." if sites >= 2 else "Ищите подтверждение в другом месте.")
	var warning := g.warning()
	if not warning.is_empty():
		var signal_name: String = Game.ALARMS[warning.kind]
		var when: String = "%s через %d с" % [signal_name, seconds(warning.departure)]
		if warning.has("arrival"):
			when += "  •  У ворот через %d с" % seconds(warning.arrival)
		var source := "Мест по версии %d / 2" % mini(sites, 2) if sites else "Сигнал с башни"
		status = source + "   •   " + when
	caption(346, 607, 791, 29, status, 15, BLUE)
	var info := g.warning()
	if report.site == Layout.CITY and not g.suspects.is_empty() and info.get("kind") != "ram":
		btn(328, 659, 327, 48, "Проверить слухи   •   R", "rumours", false, false, report.get("rumour", ""))
	elif info.get("kind") == "ram":
		btn(328, 659, 327, 48, "Тропа перекрыта" if g.barrier else "Завал   •   %d дерева" % g.rules.barrier_wood, "barrier", false, g.barrier)
	elif info.get("kind") in ["sabotage", "recruit", "oath"]:
		btn(328, 659, 327, 48, "Открыть дозор   •   G", "watch")
	else:
		btn(328, 659, 327, 48, "Снять рабочую версию", "theory:", false, theory == "")
	var ready := theory != "" and book.count(theory) > 0 and g.prepared != theory
	var action := "Нужна рабочая версия"
	if theory != "" and g.prepared == theory:
		action = "Защита действует"
	elif ready:
		action = "%s   •   %d дерева" % [Evidence.GUIDES[theory][0], g.protection_price()]
	btn(666, 659, 504, 48, action, "counter", ready, not ready, "Нужен воин на посту. Верность решения станет ясна по ходу партии.")


func _review(report: Dictionary) -> void:
	var answer := g.debrief(index)
	var label: String = report.label
	var score := g.investigation.results()
	var good := answer == label
	caption(341, 343, 793, 58, "Верно" if good else ("Нет отметки" if label == "" else "Ошибка в версии"), 31, GREEN if good else RED, 0, true)
	caption(341, 409, 808, 46, "Ваш выбор   •   %s           Источник   •   %s" % [label if label != "" else "—", answer], 21)
	body(341, 468, 790, 78, "Что можно было заметить   •   " + g.debrief(index, true), BLUE, 18)
	caption(341, 563, 791, 56, "Верно %d    •    Отмечено %d    •    Всего улик %d" % [score.right, score.marked, score.total], 19, LIGHT)
	btn(868, 659, 302, 48, "Летопись   •   J", "journal")


func _compare() -> void:
	heading("Сопоставление улик", "Сверьте места, свидетельства и заключения специалистов. Стрелки листают находки по отдельности. Метки меняются в досье.")
	btn(546, 23, 243, 40, "К досье", "pick:focus:%d" % index)
	_sheet(30, index, "left")
	if g.investigation.reports.size() > 1:
		_sheet(606, other, "right")
	else:
		box(606, 118, 564, 587, INSET)
		caption(636, 291, 504, 52, "Нужно ещё одно наблюдение", 25, LIGHT, 1, true)
		caption(641, 348, 499, 89, "Сопоставить находки можно после второй вылазки. Два разных специалиста могут уточнить одну улику.", 17, DIM, 1, false, true)
		if g.result == "":
			btn(740, 466, 292, 46, "Выбрать место   •   Tab", "expedition")


func _sheet(x: int, n: int, side: String) -> void:
	var count := g.investigation.reports.size()
	var item := g.investigation.reports[n]
	box(x, 118, 564, 587, INSET)
	btn(x+19, 134, 74, 38, "Назад", "pick:%s:%d" % [side, posmod(n-1,count)], false, count == 1, "", 15)
	btn(x+453, 134, 92, 38, "Вперёд", "pick:%s:%d" % [side, posmod(n+1,count)], false, count == 1, "", 15)
	caption(x+100, 133, 345, 39, "Улика   %d / %d" % [n+1, count], 17, DIM, 1)
	caption(x+21, 183, 524, 46, item.title, 28, LIGHT, 0, true)
	caption(x+21, 234, 530, 35, "%s    •    %s    •    Осмотров %d" % [Layout.SITES[item.site], item.source, item.visits], 16, BLUE)
	body(x+21, 277, 517, 81, item.description)
	var row := 0
	for role in item.observations:
		var y := 360 + 104 * row
		caption(x+21, y, 506, 29, "Экспертиза" if role == "analysis" else g.job_title(role), 18, GREEN)
		body(x+21, y+31, 520, 67, item.observations[role], TEXT, 16)
		row += 1
	if item.get("rumour", "") != "" and row < 2:
		body(x+21, 369 + 104 * row, 520, 83, item.rumour, BLUE, 16)
	elif row == 0:
		body(x+21, 382, 515, 107, "Заключения пока нет. Поможет проверка в библиотеке или повторный осмотр со специалистом.", DIM)
	box(x+21, 571, 522, 1, EDGE)
	caption(x+21, 586, 520, 40, "Метка   •   " + ("не выбрана" if item.label == "" else item.label), 19, LIGHT)
	btn(x+21, 639, 522, 46, "К этой улике", "pick:focus:%d" % n)
