extends RefCounted

# Житель сохраняет личность, опыт, здоровье и связи при смене профессии.
class Resident:
	var id := 0
	var title := ""
	var trait_name := ""
	var role := ""
	var duty := ""
	var mood := 65
	var loyalty := 65
	var wound := 0
	var sickness := 0
	var isolated := false
	var quarantine := 0
	var oath := false
	var friend := 0
	var trips := 0
	var experience := {}
	var recovery := 0

	func ready() -> bool:
		return duty.is_empty() and not isolated and wound == 0

	func can_travel() -> bool:
		return ready() and sickness == 0 and not role.is_empty()

	func adjust(amount: int) -> void:
		if amount < -1 and trait_name == "Стойкость":
			amount = ceili(amount * 0.75)
		mood = clampi(mood + amount, 0, 100)

	func output() -> float:
		if not ready():
			return 0.0
		var amount := 1.0
		if trait_name == "Сноровка":
			amount += 0.08
		if experience.get(role, 0) >= 5:
			amount += 0.08
		if mood < 35:
			amount -= 0.25
		elif mood >= 80:
			amount += 0.1
		if sickness:
			amount *= 0.55
		return amount

	func state() -> String:
		if duty != "":
			return {"scout":"Вылазка", "patrol":"Патруль", "inspect":"Проверка", "research":"Исследование", "analysis":"Экспертиза"}.get(duty, duty)
		if isolated:
			return "Изоляция"
		if wound:
			return "Ранение"
		if sickness:
			return "Болезнь"
		return "Свободен" if role.is_empty() else "На посту"

const NAMES := ["Рада", "Савва", "Арина", "Глеб", "Лука", "Ярина", "Мирон", "Инга", "Тихон", "Вера",
	"Данила", "Агата", "Ратмир", "Марта", "Яков", "Лада", "Фёдор", "Ника", "Иван", "Мирослава", "Ян", "Ульяна", "Степан", "Софья"]
const TRAITS := ["Сноровка", "Следопыт", "Стойкость", "Забота"]
var roster: Array[Resident] = []
var workers := {}
var _serial := 0
var _offset := 0


func _init(balance: Resource, number: int) -> void:
	for spec in balance.buildings.values():
		if spec.role != "":
			workers[spec.role] = 0
	_offset = posmod(number, NAMES.size())
	for i in balance.population:
		add()


func add() -> Resident:
	var p := Resident.new()
	var index := _serial + _offset
	_serial += 1
	p.id = _serial
	p.loyalty = 48 + posmod(index * 17, 35)
	p.title = NAMES[index % NAMES.size()]
	if _serial > NAMES.size():
		p.title += " " + str(_serial)
	p.trait_name = TRAITS[index % TRAITS.size()]
	roster.append(p)
	return p


func person(id: int) -> Resident:
	if id:
		for p in roster:
			if p.id == id:
				return p
	return null


func change(p: Resident, role: String) -> void:
	if not p.role.is_empty():
		workers[p.role] -= 1
	p.role = role
	if role != "":
		workers[role] += 1


func remove(p: Resident) -> void:
	var friend := person(p.friend)
	if friend:
		friend.friend = 0
		friend.adjust(-20)
	change(p, "")
	roster.erase(p)
	morale(-5)


func link(p: Resident, q: Resident) -> void:
	unlink(p)
	unlink(q)
	p.friend = q.id
	q.friend = p.id


func unlink(p: Resident) -> void:
	var q := person(p.friend)
	if q:
		q.friend = 0
	p.friend = 0


func available() -> int:
	return count("")


func count(role: String) -> int:
	var n := 0
	for p in roster:
		if p.role == role and p.ready():
			n += 1
	return n


func pick(role: String, healthy := false) -> Resident:
	var candidate: Resident
	for p in roster:
		if p.role != role or not p.ready() or (healthy and p.sickness):
			continue
		if not candidate or p.trips > candidate.trips or p.trips == candidate.trips and candidate.sickness and not p.sickness:
			candidate = p
	return candidate


func production(role: String) -> float:
	var n := 0.0
	for p in roster:
		if p.role == role:
			n += p.output()
	return n


func average() -> int:
	var total := 0
	for p in roster:
		total += p.mood
	return roundi(float(total) / maxi(1, roster.size()))


func sick() -> int:
	var n := 0
	for p in roster:
		n += int(p.sickness > 0)
	return n


func morale(change_by: int) -> void:
	for p in roster:
		p.adjust(change_by)


func resolve(p: Resident) -> int:
	# Вербовщикам проще склонить недовольного человека, особенно через напарника.
	var friend := person(p.friend)
	var contact := friend and friend.oath and not friend.isolated
	return p.loyalty + p.mood - (35 if contact else 0)


func dawn(bonus: int) -> void:
	for p in roster:
		var net := bonus
		var trust := -3 if p.isolated or p.mood < 35 else int(p.ready() and p.role != "")
		if p.ready() and p.role != "":
			p.experience[p.role] = p.experience.get(p.role, 0) + 1
		if p.sickness or p.wound:
			net -= 5
		if p.isolated:
			net -= 4
		var q := person(p.friend)
		if q and not p.isolated and not q.isolated and p.duty == "" and q.duty == "":
			trust += -3 if q.oath else 2
			net += 4 if q.trait_name == "Забота" else 2
			if p.wound and not q.wound:
				p.wound = maxi(0, p.wound - 2)
		p.adjust(net)
		p.loyalty = clampi(p.loyalty + trust, 0, 100)


func treatment() -> Resident:
	# Лекарь в первую очередь помогает заболевшим с наименьшим запасом времени.
	var target: Resident
	for p in roster:
		if p.sickness and (not target or p.sickness < target.sickness):
			target = p
	if not target:
		for p in roster:
			if p.wound:
				target = p
				break
	if target:
		target.sickness = 0
		target.wound = 0
		target.isolated = false
		target.quarantine = 0
		target.recovery = 12
		target.adjust(10)
	return target


func unbind(amount: int) -> int:
	var n := 0
	for p in roster:
		if n >= amount:
			break
		if p.oath:
			p.oath = false
			p.loyalty = mini(100, p.loyalty + 22)
			p.adjust(6)
			n += 1
	return n
