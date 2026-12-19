extends Resource

# Ресурс в главной сцене можно заменить другим источником команд.
# Контроллеры выдают действия, симуляция по-прежнему проверяет и применяет их.
func commands(_tick: int, _power: float, _rules: Resource) -> Array[String]:
	return []


func reacts_to_discovery() -> bool:
	return false
