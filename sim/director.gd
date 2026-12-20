extends "res://sim/enemy_controller.gd"

var _plan := {}
var _concealed := false
var _next_fog := 0
var _forest_ready := 0


func prepare(number: int, rules: Resource) -> void:
	_plan = {}
	_concealed = false
	_next_fog = rules.corruption_interval
	_forest_ready = 0
	var growth: float = rules.growth * rules.cover
	if growth <= 0 or rules.raid_threshold <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = number ^ 0x210C
	var early := rng.randi_range(0, 1) == 0
	var wave: int = rules.early_wave if early else rules.late_wave
	var bonus: int = rules.ram_power if early else rules.ritual_power
	# Усиленная группа стоит двух обычных. Предпоследний выход пропускаем.
	var departure: int = rules.grace_ticks + ceili(wave * rules.raid_threshold / growth)
	if bonus <= 0 or departure >= rules.days * rules.ticks_per_day:
		return
	_plan = {"kind": "ram" if early else "ritual", "tick": departure,
		"save_from": rules.grace_ticks + ceili((wave - 1) * rules.raid_threshold / growth),
		"power": bonus, "site": rng.randi()}


func identity() -> String:
	return "Некромант"


func forecast(_tick := 0) -> Dictionary:
	return _plan.duplicate()


# В лесу действует одна группа. Пока она оскверняет опушку, разведчик
# проходит мимо. Если группа вышла из засады, следующий очаг появится позже.
func try_ambush(tick: int, rules: Resource) -> bool:
	if tick < _forest_ready:
		return false
	_forest_ready = tick + rules.ambush_ticks
	_next_fog += rules.ambush_ticks
	return true


func commands(tick: int, power: float, rules: Resource, can_conceal := false) -> Array[String]:
	var actions: Array[String] = []
	if tick >= _next_fog:
		actions.append("defile")
		_next_fog = tick + rules.corruption_interval
		_forest_ready = tick + rules.ambush_ticks
	if tick <= rules.grace_ticks:
		return actions
	actions.append("raise")
	if not _plan.is_empty() and tick == _plan.tick:
		actions.append("assault")
	elif not _plan.is_empty() and tick >= _plan.save_from and tick < _plan.tick:
		return actions
	elif power + rules.growth * rules.cover + 0.0001 >= rules.raid_threshold:
		# Ритуал выгодно скрывать, пока город ещё может собрать оберег.
		# Обман стоит обычного набега, но не сдвигает обещанный срок удара.
		if can_conceal and not _concealed and _plan.get("kind") == "ritual" and tick < _plan.save_from:
			_concealed = true
			actions.append("conceal")
		else:
			actions.append("raid")
	return actions
