extends "res://sim/enemy_controller.gd"

# Игровые правила проверяют команды отдельно от выбора противника.
# Второй контроллер сможет выдавать те же команды вместо расписания ИИ.
func commands(tick: int, power: float, rules: Resource) -> Array[String]:
	var actions: Array[String] = ["raise"]
	if tick % rules.corruption_interval == 0:
		actions.append("defile")
	if power + rules.growth * rules.cover >= rules.raid_threshold:
		actions.append("raid")
	return actions
