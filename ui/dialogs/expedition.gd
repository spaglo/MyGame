extends "res://ui/dialogs/modal.gd"

const PER_PAGE := 6
var site := 3
var paired := false


func reset() -> void:
	super()
	paired = false
	site = 3


func choose(parts: PackedStringArray) -> void:
	match parts[1]:
		"site": site = int(parts[2])
		"pair": paired = not paired
		"lead":
			paired = false
			index = int(parts[2])
		_: super(parts)


func contents() -> void:
	heading("Разведка", "Выберите место и ведущего. На время поисков весь отряд оставляет свои посты. Стоимость и риск зависят от состава.", "Tab   /   Вылазка")
	if not g.expedition.is_empty():
		_on_road()
		return
	caption(30, 111, 300, 38, "1   Место", 24, LIGHT, 0, true)
	caption(372, 111, 344, 38, "2   Кто пойдёт", 24, LIGHT, 0, true)
	caption(764, 111, 388, 38, "3   Подготовка", 24, LIGHT, 0, true)
	for i in Layout.SITES.size():
		var y := 158 + 98 * i
		var amount := 0
		for clue in g.investigation.reports:
			amount += int(clue.site == i)
		card(30, y, 324, 89, "pick:site:%d" % i, site == i)
		caption(44, y+5, 292, 28, "%d    %s" % [i+1, Layout.SITES[i]], 18, LIGHT if i == site else TEXT)
		caption(44, y+32, 292, 24, Layout.FOCUS[i], 15, DIM)
		var risk := "Риск • " + str(Layout.RISKS[i]).to_lower() if i != Layout.CITY else "Без боя"
		caption(44, y+56, 179, 24, risk, 15, RED if i == 2 else GREEN if i >= 3 else TEXT)
		caption(216, y+56, 120, 24, "Улик %d" % amount, 15, BLUE, 2)
	var ready: Array[People.Resident] = []
	for p in g.people.roster:
		if p.can_travel():
			ready.append(p)
	var leader := g.people.person(index)
	if not leader or not leader.can_travel():
		index = 0
		paired = false
		page = 0
		if not ready.is_empty():
			leader = ready[0]
			for p in ready:
				if p.role in Evidence.SPECIALISTS[site]:
					leader = p
					break
			index = leader.id
			page = floori(ready.find(leader) / float(PER_PAGE))
	pager(372, 602, 363, PER_PAGE, ready.size())
	for i in range(page * PER_PAGE, mini((page + 1) * PER_PAGE, ready.size())):
		var p := ready[i]
		var y := 158 + 73 * (i % PER_PAGE)
		var expert: bool = p.role in Evidence.SPECIALISTS[site] or p.trips >= 3
		card(372, y, 363, 67, "pick:lead:%d" % p.id, index == p.id)
		picture(381, y+9, 52, 48, "units/" + p.role + "_idle_0")
		caption(438, y+6, 190, 27, p.title, 18, LIGHT if p.id == index else TEXT)
		caption(438, y+32, 279, 26, "%s    •    Вылазок %d" % [g.job_title(p.role), p.trips], 15, DIM)
		if expert:
			caption(608, y+7, 111, 23, "Эксперт", 15, GREEN, 2)
	box(753, 158, 417, 478, INSET)
	var specialists: Array = Evidence.SPECIALISTS[site]
	caption(771, 170, 375, 30, "Знают местность", 20, LIGHT, 0, true)
	caption(771, 204, 379, 29, "%s и %s" % [g.job_title(specialists[0]), g.job_title(specialists[1]).to_lower()], 17)
	if ready.is_empty():
		body(390, 175, 328, 175, "Нет здоровых работников на посту. Назначьте свободного жителя на работу или дождитесь его возвращения.", DIM)
		btn(388, 330, 326, 50, "Распределить жителей   •   R", "roster", true)
		body(772, 251, 378, 200, "После трёх успешных вылазок разведчик становится экспертом на всех маршрутах. Любой здоровый работник может собрать первую улику.", DIM)
	else:
		_loadout(leader)
	btn(30, 659, 324, 48, "Досье угроз   •   E", "dossier")
	btn(372, 659, 363, 48, "Напарники и посты   •   R", "roster")


func _absence(missed: Dictionary) -> String:
	var info := PackedStringArray()
	if missed.food > 0:
		info.append(("−%.1f еды" % missed.food).replace(".", ","))
	if missed.wood > 0:
		info.append(("−%.1f дерева" % missed.wood).replace(".", ","))
	if missed.guard > 0:
		info.append("−%d защиты" % missed.guard)
	for role in missed.posts:
		info.append("−1 " + g.job_title(role).to_lower())
	return "На время выхода   •   " + "   /   ".join(info)


func _loadout(leader: People.Resident) -> void:
	var buddy := g.people.person(leader.friend)
	var both := buddy != null and buddy.can_travel()
	if not both:
		paired = false
	var profile := g.scout_profile(leader.id, site, paired)
	var companion := "Назначьте напарника в списке жителей"
	if buddy:
		companion = "Взять с собой  •  " + buddy.title if both else buddy.title + " сейчас недоступен"
	btn(771, 244, 380, 44, ("Вместе   •   " + buddy.title) if paired else companion, "pick:pair:1", paired, not both, "Риск гибели ведущего вдвое ниже. Учитывается опыт обоих участников.", 15)
	body(771, 298, 377, 54, _absence(profile.missed), LIGHT, 16)
	box(771, 355, 380, 1, EDGE)
	caption(771, 364, 373, 31, profile.name, 20, LIGHT)
	var risk := ("%.1f%%" % (profile.risk * 100.0)).replace(".", ",")
	caption(771, 407, 375, 27, "В пути %d с     •     Еда %d" % [seconds(profile.duration), profile.food], 18, TEXT)
	caption(771, 441, 380, 27, "Риск гибели в пути   •   " + risk, 17, GREEN if site == Layout.CITY else TEXT)
	var effect := "Эксперт уточнит находку." if profile.expert else "Обычный осмотр. Детали можно проверить в библиотеке."
	if profile.skills.size() > 1:
		effect = "Два специалиста могут заметить разные подробности."
	body(771, 478, 374, 52, effect, GREEN if profile.expert else DIM, 16)
	var memo: String = [
		"В лесу возможна засада. Житель оставит свой пост на всё время пути.",
		"Очевидцы помнят лица и приметы. В пути возможна засада.",
		"Первая настоящая улика здесь даёт смолу для стен или исследований, 9 дерева и 4 еды.",
		"Короткая проверка следов. В лесу возможна засада.",
		"Без боя и походных пайков. Опрос займёт только рабочее время."
	][site]
	var error := ""
	if profile.path.is_empty():
		error = "Путь перекрыт. Поставьте ворота или разберите препятствие."
	elif g.food < profile.food:
		error = "Не хватает еды на путь."
	elif g.tick + profile.duration > g.end_tick:
		error = "Отряд не успеет вернуться до конца обороны."
	body(771, 545, 376, 82, error if error != "" else memo, RED if error != "" else BLUE, 16)
	btn(753, 659, 417, 48, "Отправить отряд   •   %d еды" % profile.food if profile.food else "Начать опрос", "dispatch:%d:%d:%d" % [index, site, int(paired)], true, error != "")


func _on_road() -> void:
	var trip := g.expedition
	box(30, 120, 1140, 495, INSET)
	picture(533, 145, 134, 117, "units/" + trip.role + "_walk_1")
	caption(100, 274, 1000, 57, trip.name + "   /   " + Layout.SITES[trip.site], 34, LIGHT, 1, true)
	caption(100, 351, 1000, 40, "Обратный путь" if trip.reached else "Поиск улик", 22, TEXT, 1)
	gauge(250, 419, 700, 1.0 - (trip.eta - part) / trip.duration)
	caption(160, 441, 880, 45, "До возвращения  %d с" % seconds(trip.eta), 21, GREEN, 1)
	caption(128, 512, 944, 43, "Закройте окно, чтобы пошло время. После возвращения отряда откройте досье и отметьте улику.", 16, DIM, 1)
	btn(30, 654, 300, 52, "Открыть досье   •   E", "dossier")
	btn(858, 654, 312, 52, "К городу", "cancel", true)
