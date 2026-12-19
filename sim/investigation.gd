extends RefCounted

# Своя последовательность случайных чисел у происшествий. Изменения
# в поведении противника и число вылазок не сдвигают календарь бедствий.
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


func record(report: Dictionary, real: bool) -> void:
	report.verified = real
	reports.append(report)
	_guarantee_lead = not real
	if not real:
		pending.clear()
