extends "res://sim/enemy_controller.gd"

@export_enum("predator", "plague", "swarm", "witch") var kind := "swarm"
const LABELS := {"predator":"Хищник", "plague":"Заражение", "swarm":"Рой", "witch":"Ведьма"}
const ACTION := {"predator":"hunt", "plague":"infect", "swarm":"brood", "witch":"hex"}
var _orders: Array[Dictionary] = []


func identity() -> String:
	return LABELS[kind]


func prepare(number: int, rules: Resource) -> void:
	_orders.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = number ^ 0x4F5C
	var cadence: int = {"predator":rules.predator_interval, "plague":rules.plague_interval,
		"swarm":rules.swarm_interval, "witch":rules.hex_interval}[kind]
	var turn := rng.randi_range(10, 14)
	var wave := 0
	var end: int = rules.days * rules.ticks_per_day
	while turn < end:
		wave += 1
		_orders.append({"tick":turn, "kind":ACTION[kind], "number":wave, "source":rng.randi()})
		turn += cadence + rng.randi_range(-1, 1)


func forecast(tick := 0) -> Dictionary:
	for entry in _orders:
		if entry.tick > tick:
			return entry.duplicate()
	return {}


func commands(tick: int, _power: float, _rules: Resource, _can_conceal := false) -> Array[String]:
	var actions: Array[String] = []
	if kind == "plague" and not _orders.is_empty() and tick > _orders[0].tick and (tick - _orders[0].tick) % _rules.spread_interval == 0:
		actions.append("spread")
	var next := forecast(tick - 1)
	if next.get("tick") == tick:
		actions.append(next.kind)
	return actions
