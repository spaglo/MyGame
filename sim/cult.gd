extends "res://sim/enemy_controller.gd"

# Одна ячейка за раз. Между сходками она иногда выходит на диверсию.
# Разведка видит следующий реальный приказ, без отдельной имитации таймера.
var _events: Array[Dictionary] = []


func identity() -> String:
	return "Культ"


func prepare(number: int, rules: Resource) -> void:
	_events.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = number ^ 0xC017
	var end: int = rules.days * rules.ticks_per_day
	var turn: int = rules.cult_start
	if turn >= end:
		return
	_events.append({"tick": turn, "kind": "sabotage"})
	turn += rng.randi_range(4, 6)
	var meeting := 0
	while turn < end:
		meeting += 1
		var mass: bool = meeting == rules.mass_meeting
		_events.append({"tick": turn, "kind": "oath" if mass else "recruit"})
		if meeting % 2 == 0 and turn + 3 < end:
			_events.append({"tick": turn + 3, "kind": "sabotage"})
		turn += rules.meeting_gap + rng.randi_range(-1, 1)


func forecast(tick := 0) -> Dictionary:
	for event in _events:
		if event.tick > tick:
			return event.duplicate()
	return {}


func commands(tick: int, _power: float, _rules: Resource, _can_conceal := false) -> Array[String]:
	var actions: Array[String] = []
	for event in _events:
		if event.tick == tick:
			actions.append(event.kind)
			break
	return actions
