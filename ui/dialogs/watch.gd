extends Panel

const Game = preload("res://sim/game.gd")
const EVENTS := {"sabotage": "Диверсия", "recruit": "Вербовка", "oath": "Массовая клятва"}


func refresh(game: Game, speed: int, fraction: float) -> void:
	var watch := game.watch
	var rules := game.rules
	var seconds: float = rules.tick_seconds / speed
	var limit := watch.majority(game.population)
	$Influence.text = "Под влиянием %d из %d" % [watch.converts, game.population]
	$Limit.text = "Город падёт при %d из %d" % [limit, game.population]
	for cell in $People.get_children():
		$People.remove_child(cell)
		cell.queue_free()
	for i in game.population:
		var cell := ColorRect.new()
		cell.color = Color("db795c") if i < watch.converts else Color("506e68")
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		$People.add_child(cell)
	var info := game.warning()
	var event: String = info.get("kind", "")
	var armed: bool = event in EVENTS and info.departure <= rules.patrol_ticks
	var waiting := watch.wait_ticks(game.tick)
	var until_order := ceili((waiting - fraction) * seconds)
	var end: int = rules.days * rules.ticks_per_day
	$Report/Next.text = "Сведений о встречах в городе нет"
	$Report/Hint.text = "Ищите следы в городе и лесу. Если большинство жителей даст клятву, город падёт."
	if event in EVENTS:
		$Report/Next.text = "%s через %d с" % [EVENTS[event], ceili((info.departure - fraction) * seconds)]
		if watch.order == "patrol" and watch.eta >= info.departure:
			$Report/Hint.text = "Патруль успеет перехватить группу."
		elif waiting >= info.departure:
			$Report/Hint.text = "Дозор не успеет. После встречи проверьте жителей." if event != "sabotage" else "Дозор не успеет к диверсии. Под угрозой запасы."
			if event == "oath" and game.investigation.hypothesis == "Культ":
				$Report/Hint.text = "Патруль не успеет. В досье можно провести облаву."
		elif waiting > 0:
			$Report/Hint.text = "Следующий патруль можно отправить через %d с." % until_order
		elif not armed:
			$Report/Hint.text = "Сейчас рано. Дождитесь, пока до встречи останется не более %d с." % ceili(rules.patrol_ticks * seconds)
		elif event == "oath":
			$Report/Hint.text = "Двое могут дать клятву. Поможет патруль или облава через досье."
		elif event == "sabotage":
			$Report/Hint.text = "Под угрозой запасы. Патруль, отправленный сейчас, успеет вмешаться."
		else:
			$Report/Hint.text = "Патруль, отправленный сейчас, сорвёт встречу."
	elif game.investigation.hypothesis == "Культ":
		$Report/Hint.text = "Новых встреч не замечено. Проверьте тех, кто уже дал клятву."
	elif game.investigation.hypothesis == "Некромант":
		$Report/Hint.text = "Патруль не отражает нападения у ворот. Оставьте там стражу."
	elif not game.investigation.reports.is_empty():
		$Report/Hint.text = "Срок донесения истёк. Отправьте разведчика за новой уликой." if info.is_empty() else "Сведения о движении у ворот смотрите в досье."
	$PatrolInfo.text = "Воин покинет ворота на %d с.\nПресечёт одну диверсию или\nвербовку и сразу вернётся." % ceili(rules.patrol_ticks * seconds)
	$CheckInfo.text = "Охотник или воин за %d с снимет\nодну клятву. Если занят охотник,\nна проверку пойдёт воин." % ceili(rules.inspection_ticks * seconds)
	$Patrol.text = "Патруль  •  %d еды" % rules.patrol_food
	$Patrol.theme_type_variation = &"ActionButton" if armed and not waiting and game.on_duty("warrior") else &""
	$Inspect.text = "Проверка  •  %d дерева" % rules.inspection_wood
	$Inspect.theme_type_variation = &"ActionButton" if watch.converts > 0 else &""
	$Patrol.disabled = waiting > 0
	$Inspect.disabled = waiting > 0 or game.tick + rules.inspection_ticks > end
	if game.tick + waiting + rules.inspection_ticks > end:
		$Inspect.text = "Проверка не успеет"
	$Status.text = "Приказ раз в %d с    •    Воинов у ворот %d    •    Охотников в городе %d" % [ceili(game.watch_delay() * seconds), game.on_duty("warrior"), game.on_duty("hunter")]
	if watch.eta:
		var task := "Патруль" if watch.order == "patrol" else "Проверка"
		if watch.subject:
			task = "Личная проверка"
		$Status.text = "%s    •    Осталось %d с    •    Следующий приказ через %d с" % [task, ceili((watch.eta - fraction) * seconds), until_order]
	elif waiting:
		$Status.text = "Наряд вернулся    •    Следующий приказ через %d с" % until_order
		if game.tick + waiting >= end:
			$Status.text = "Наряд вернулся. До конца обороны новых выходов не будет."
	$Dossier.text = "Открыть досье угроз   •   E"
	if game.investigation.hypothesis == "Культ" and not watch.exposed:
		$Dossier.text = "Перейти к облаве в досье"
