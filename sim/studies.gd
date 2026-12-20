extends RefCounted

# Три базовых направления, каждое открывает две специализации.
const BRANCHES := [["supply", "water", "signal"], ["craft", "pitch", "stakes"], ["lore", "seal", "mirror"]]
const TECH := {
	"supply": ["Севооборот", "", 16, 5, "Фермеры дают на 20% больше еды."],
	"water": ["Чистая вода", "supply", 20, 6, "Медленнее передаётся болезнь. Изоляция быстрее лечит."],
	"signal": ["Тайные знаки", "supply", 18, 5, "Дозор принимает приказы на 3 такта чаще."],
	"craft": ["Каменная кладка", "", 18, 5, "Стены и ворота получают ещё 20 прочности."],
	"pitch": ["Горящая смола", "craft", 20, 6, "Стрелки наносят вдвое больше урона. Рой теряет бойца в каждой волне."],
	"stakes": ["Силки", "craft", 16, 5, "Снижают риск нападения в лесу и снимают 28 силы у Хищника."],
	"lore": ["Полевые записи", "", 14, 4, "Вылазки короче на такт. Проверка улик за 1 такт."],
	"seal": ["Солнечная печать", "lore", 22, 6, "Нежить при выходе теряет до 14 силы. Помогает и без оберега."],
	"mirror": ["Лунное стекло", "lore", 18, 5, "Смягчает порчу Ведьмы. В городе каждый день прибавляется 2 настроения."],
}
var completed: Array[String] = []
var job := ""
var topic := ""
var analyst := 0
var report := -1
var eta := 0
var duration := 0


func learned(id: String) -> bool:
	return id in completed


func blocked(id: String) -> String:
	if not TECH.has(id):
		return "Нет такого исследования."
	if learned(id):
		return "Уже изучено."
	var requirement: String = TECH[id][1]
	if requirement != "" and not learned(requirement):
		return "Сначала изучите «%s»." % TECH[requirement][0]
	if eta > 0:
		return "В библиотеке уже идёт работа."
	return ""


func start(id: String, worker: int, length: int, clue := -1) -> void:
	job = "analysis" if clue >= 0 else "research"
	topic = id
	analyst = worker
	report = clue
	eta = length
	duration = length


func reset() -> void:
	job = ""
	topic = ""
	analyst = 0
	eta = 0
	report = -1
