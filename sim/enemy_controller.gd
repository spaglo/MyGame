extends Resource


func prepare(_number: int, _rules: Resource) -> void:
	pass


func forecast(_tick := 0) -> Dictionary:
	return {}


func identity() -> String:
	return ""


# Ресурс в главной сцене можно заменить другим источником команд.
# Контроллеры выдают действия, симуляция по-прежнему проверяет и применяет их.
func commands(_tick: int, _power: float, _rules: Resource, _can_conceal := false) -> Array[String]:
	return []


func try_ambush(_tick: int, _rules: Resource) -> bool:
	return false
