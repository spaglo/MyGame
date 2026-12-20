extends RefCounted

# Своя последовательность случайных чисел у происшествий. Изменения
# в поведении противника и число вылазок не сдвигают календарь бедствий.
const Evidence = preload("res://data/evidence.gd")
const DOUBT := "Сомнение"

# В списке нет правильного ответа. Метки меняет только команда игрока.
var hypothesis := ""
var last_intel := -1
var _notes: Array[String] = []
var _sources: Array[String] = []
var rng := RandomNumberGenerator.new()
var pending := {}
var reports: Array[Dictionary] = []
var _guarantee_lead := false
var _last := -1


func incident(rules: Resource) -> Dictionary:
	if rules.incidents.is_empty() or rng.randf() >= rules.incident_chance:
		return {}
	var index := rng.randi_range(0, rules.incidents.size() - 1)
	if index == _last:
		index = (index + 1) % rules.incidents.size()
	_last = index
	var event: Dictionary = rules.incidents[index]
	# В очереди максимум один спорный след, чтобы череда происшествий
	# не перекрыла доступ к настоящим уликам.
	if pending.is_empty():
		pending = event.duplicate(true)
	return event


func next_trace() -> Dictionary:
	return {} if _guarantee_lead else pending.duplicate(true)


func can_conceal() -> bool:
	return pending.is_empty() and not _guarantee_lead


func conceal(witch := false) -> void:
	if not can_conceal():
		return
	pending = {
		"title": "Голос у ворот" if witch else "Круги на земле",
		"description": "Видение исчезло вместе с узлом красной нити. На земле нет следов." if witch else "По одной тропе прошли несколько раз. Кто-то заметает следы.",
	}


func record(trip: Dictionary, threat: String, tick: int) -> Dictionary:
	var trace: Dictionary = trip.trace
	var real := trace.is_empty() and Evidence.SAMPLES.has(threat)
	var site: int = trip.site
	var skills: Array = trip.skills
	var sample: Array
	if real:
		sample = Evidence.SAMPLES[threat][site]
		last_intel = tick
	elif not trace.is_empty():
		sample = [trace.title, Evidence.INCIDENTS.get(trace.title, "Здесь произошло что-то странное."), trace.description]
		pending.clear()
	else:
		sample = ["Старый след", "На тропе видны следы костра.", "Здесь останавливались купцы."]
	_guarantee_lead = not real
	var notes := {}
	if trip.expert:
		if real:
			for role in skills:
				var extra: bool = role == Evidence.SPECIALISTS[site][1]
				notes[role] = Evidence.OTHER_OBSERVATIONS[threat][site] if extra else sample[2]
		if notes.is_empty():
			notes[trip.role] = sample[2]
	# Один и тот же след можно уточнить новым специалистом. Повторный
	# осмотр не подменяет ранее сделанную пометку игрока.
	for i in reports.size():
		var known := reports[i]
		if known.site == site and known.title == sample[0]:
			known.visits += 1
			known.tick = tick
			_add_notes(known, notes, trip)
			return known
	var report := {"title":sample[0], "description":sample[1], "site":site, "tick":tick,
		"source":trip.name, "role":trip.role, "detail":"", "observations":{},
		"label":"", "visits":1, "analyzed":false, "cell":trip.path.back()}
	_add_notes(report, notes, trip)
	reports.append(report)
	_notes.append(sample[2])
	_sources.append(threat if real else DOUBT)
	return report


func _add_notes(report: Dictionary, notes: Dictionary, trip: Dictionary) -> void:
	for role in notes:
		if notes[role] not in report.observations.values():
			report.observations[role] = notes[role]
			report.detail = notes[role]
			report.source = trip.name
			report.role = role
			report.analyzed = false


func analyze(index: int) -> void:
	var report := reports[index]
	report.detail = _notes[index]
	report.analyzed = true
	report.observations["analysis"] = report.detail


func mark(index: int, label: String, choices: PackedStringArray) -> String:
	if index < 0 or index >= reports.size():
		return "Выберите улику."
	if label not in choices and label not in ["", DOUBT]:
		return "Такой версии нет."
	reports[index].label = label
	return ""


func count(label: String) -> int:
	var n := 0
	for r in reports:
		n += int(r.label == label)
	return n


func files(label: String) -> int:
	var sites := {}
	for report in reports:
		if report.label == label:
			sites[report.site] = true
	return sites.size()


func adopt(label: String, choices: PackedStringArray) -> String:
	if label != "" and label not in choices:
		return "Сомнение нельзя объявить версией."
	if label != "" and count(label) == 0:
		return "Сначала отнесите к этой угрозе хотя бы одну улику."
	hypothesis = label
	return ""


func results() -> Dictionary:
	# Этот разбор доступен в интерфейсе только после завершения партии.
	var right := 0
	var marked := 0
	for i in reports.size():
		if reports[i].label != "":
			marked += 1
			right += int(reports[i].label == _sources[i])
	return {"right":right, "marked":marked, "total":reports.size()}


func review(index: int, detail: bool) -> String:
	return _notes[index] if detail else _sources[index]
