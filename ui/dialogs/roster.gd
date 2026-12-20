extends "res://ui/dialogs/modal.gd"

const PER_PAGE := 8
const TRAITS := {
	"Сноровка":"Производство еды и дерева выше на 8%.",
	"Следопыт":"Сокращает вылазку на один такт.",
	"Стойкость":"Горожанин легче переносит страх.",
	"Забота":"Даёт напарнику +4 к духу вместо +2.",
}
var matching := false


func reset() -> void:
	super()
	matching = false


func choose(parts: PackedStringArray) -> void:
	if parts[1] == "matching":
		matching = not matching
	else:
		super(parts)


func focus_resident(model: Game, role := "") -> void:
	matching = false
	var p := model.people.pick("")
	if role == "":
		for person in model.people.roster:
			if person.sickness or person.wound:
				p = person
				break
	elif model.workers[role] >= model.slots(Game.POSTS[role]) or not p:
		p = model.people.pick(role)
	if not p:
		p = model.people.roster.front()
	index = p.id
	page = floori(model.people.roster.find(p) / float(PER_PAGE))


func contents() -> void:
	var p := g.people.person(index)
	if not p:
		focus_resident(g)
		p = g.people.person(index)
	var hint := "Выберите жителя и нажмите на профессию. Для назначения нужны свободное место и доступный работник."
	if matching:
		hint = "Выберите второго жителя слева. Если у кого-то уже есть напарник, прежняя пара распадётся."
	heading("Жители   •   %d из %d" % [g.population, g.housing()], hint, "R   /   Город")
	_list(p)
	_profile(p)
	_jobs(p)
	var risk := "Постоялец может оказаться сторонником Культа."
	if not g.on_duty("host"):
		risk = "Для приглашения нужен трактирщик на посту."
	elif g.day < g.next_invite:
		risk = "Новый гость сможет прийти с %d-го дня." % g.next_invite
	elif g.population >= g.housing():
		risk = "Все дома заняты."
	caption(408, 665, 470, 32, risk, 15, DIM)
	btn(880, 656, 290, 51, "Пригласить   •   %d еды" % g.rules.recruit_food, "invite")
	btn(30, 656, 358, 51, "Выбрать постройку   •   B", "catalog")


func _list(p: People.Resident) -> void:
	var title := "Напарник для " + p.title if matching else "Свободно  %d    •    Болеют  %d" % [g.available(), g.people.sick()]
	caption(30, 110, 358, 36, title, 19, LIGHT)
	pager(30, 606, 358, PER_PAGE, g.population)
	for i in range(page * PER_PAGE, mini(page * PER_PAGE + PER_PAGE, g.population)):
		var person := g.people.roster[i]
		var y := 153 + (i % PER_PAGE) * 56
		var id := "pick:resident:%d" % person.id
		if matching:
			id = "pair:%d:%d" % [p.id, person.id] if p.id != person.id else "pick:matching:0"
		var tip := "Сейчас без напарника"
		if person.friend:
			tip = "Напарник • " + g.people.person(person.friend).title
		if person.id in g.suspects:
			tip += ". Имя встречалось в слухах."
		card(30, y, 358, 52, id, index == person.id, tip)
		if person.role != "":
			picture(38, y+5, 48, 41, "units/" + person.role + "_idle_0")
		else:
			picture(49, y+11, 27, 29, "icons/people")
		var named := person.id in g.suspects
		caption(91, y+3, 162, 23, person.title + ("  ?" if named else ""), 17, LIGHT if named or p.id == person.id else TEXT)
		var status := g.job_title(person.role) if person.ready() and not person.sickness else person.state()
		caption(91, y+26, 201, 22, status, 15, DIM if not (person.sickness or person.wound) else RED)
		var tint := RED if person.mood < 35 else GREEN if person.mood >= 80 else LIGHT
		caption(262, y+4, 109, 24, "Дух  %d" % person.mood, 15, tint, 2)
		gauge(278, y+35, 91, person.mood/100.0, tint)


func _profile(p: People.Resident) -> void:
	box(403, 115, 369, 521, INSET)
	caption(420, 125, 179, 45, p.title, 27, LIGHT, 0, true)
	caption(572, 134, 181, 32, "Лояльность  %d" % p.loyalty, 16, BLUE, 2)
	caption(420, 172, 335, 25, "%s    •    %s" % [g.job_title(p.role), p.state()], 16, BLUE)
	var health := "Здоровье в порядке"
	if p.sickness > 0:
		health = "Болезнь  •  до гибели %d с" % seconds(p.sickness)
		if p.isolated:
			var need := g.quarantine_time() - p.quarantine
			health = "Карантин  •  осталось %d с" % seconds(need) if p.sickness >= need else "Срочно нужен лекарь!"
	elif p.wound > 0:
		health = "Ранение  •  отдых ещё %d с" % seconds(p.wound)
	elif p.recovery > 0:
		health = "Иммунитет  •  ещё %d с" % seconds(p.recovery)
	caption(420, 205, 336, 25, health, 16, RED if p.sickness or p.wound else GREEN)
	var progress := "Опыт в профессии  %d    •    Поисков  %d" % [p.experience.get(p.role, 0), p.trips]
	caption(420, 236, 340, 23, progress, 15, DIM)
	caption(420, 272, 334, 26, p.trait_name, 18, LIGHT)
	body(420, 304, 332, 54, TRAITS[p.trait_name], TEXT, 16)
	box(420, 354, 334, 1, EDGE)
	var buddy := g.people.person(p.friend)
	caption(420, 366, 335, 27, "Напарник   •   " + (buddy.title if buddy else "нет"), 18, LIGHT)
	body(420, 402, 331, 106, "Напарники поддерживают дух и лечат раны. Вместе безопаснее в лесу, но выше риск передачи болезни.", DIM, 16)
	var action := "Отменить выбор" if matching else "Сменить напарника" if buddy else "Найти напарника"
	btn(420, 502, 208, 42, action, "pick:matching:1", matching, p.duty != "", "", 16)
	btn(635, 502, 119, 42, "Разъединить", "pair:%d:0" % p.id, false, not buddy or p.duty != "", "", 14)
	btn(420, 558, 334, 52, "Снять карантин" if p.isolated else "Изолировать   •   −6 духа", "isolate:%d" % p.id, p.sickness > 0 and not p.isolated, p.duty != "", "Изоляция прекращает контакты и работу. Дух снижается на 4 в день. Лекарь может помочь раньше.")


func _jobs(p: People.Resident) -> void:
	caption(790, 110, 378, 38, "Посты   •   занято / всего", 22, LIGHT, 0, true)
	var keys := Game.POSTS.keys()
	for i in keys.size():
		var role: String = keys[i]
		var kind: String = Game.POSTS[role]
		var spec: Resource = g.rules.buildings[kind]
		var x := 789 + (i % 2) * 194
		var y := 155 + floori(i / 2.0) * 62
		var filled: bool = g.slots(kind) <= g.workers[role]
		var assigned := p.role == role
		card(x, y, 187, 56, "post:%d:%s" % [p.id, role], assigned, spec.title + ". " + spec.description)
		caption(x+12, y+4, 166, 25, spec.scout_name, 16, LIGHT if assigned else DIM if filled else TEXT)
		var info := "%d / %d" % [g.workers[role], g.slots(kind)]
		caption(x+12, y+29, 160, 22, info if g.slots(kind) else spec.title, 14, DIM if filled else GREEN)
	btn(789, 472, 381, 45, "Освободить от работы", "post:%d:" % p.id, false, p.role == "" or p.duty != "")
	var text := "Низкий дух снижает добычу. Низкая лояльность облегчает вербовку."
	if g.panic:
		text = "Паника! На спасение города осталось %d с. Нужен служитель или трактирщик." % seconds(g.rules.panic_ticks - g.panic)
	elif p.id in g.suspects:
		text = "Имя упоминалось в слухах. Ошибка обойдётся в 6 духа и 8 лояльности."
	var busy := g.watch.wait_ticks(g.tick)
	var status := "Проверить   •   %d дерева, %d с" % [g.rules.inquiry_wood, seconds(g.rules.inquiry_ticks)]
	if busy:
		status = "Дозор занят   •   %d с" % seconds(busy)
	body(790, 528, 380, 56, text, RED if g.panic else DIM, 15)
	btn(789, 586, 381, 50, status, "inquiry:%d" % p.id, false, busy > 0 or p.duty != "", "Личная проверка снимает тайную клятву. Невиновный теряет 6 духа и 8 лояльности.")
