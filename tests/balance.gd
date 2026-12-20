extends SceneTree

const Main = preload("res://main.tscn")
const Game = preload("res://sim/game.gd")
const Plan = preload("res://tests/plan.gd")
var first := 0
var count := 100
var failed := false
var output: FileAccess


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := Main.instantiate()
	root.add_child(scene)
	await process_frame
	var plans := Plan.PLANS.duplicate()
	var enemies := Plan.IDS.duplicate()
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--from": first = int(value)
			"--count": count = maxi(1, int(value))
			"--plan": plans = Array(value.split(","))
			"--enemy": enemies = Array(value.split(","))
			"--log":
				if not value.is_valid_filename():
					push_error("Недопустимое имя файла")
					quit(1)
					return
				output = FileAccess.open("res://tmp/" + value, FileAccess.WRITE)
				if not output:
					quit(1)
					return
	print("seeds ", first, "..", first+count-1, "    wins / games   avg ticks | hp | population | reports | research | repairs")
	for enemy in enemies:
		for plan in plans:
			if enemy not in Plan.IDS or plan not in Plan.PLANS:
				push_error("Неизвестный сценарий")
				quit(1)
				return
			var controller: Resource = load("res://data/" + enemy + ".tres")
			var wins := 0
			var totals := [0, 0, 0, 0, 0, 0]
			for seed_number in range(first, first+count):
				var g := Game.new(scene.rules, controller, scene.layout, seed_number)
				var trial := Plan.new(g, plan, enemy)
				var row := trial.play()
				wins += row.win
				if output:
					row.seed = seed_number
					row.enemy = enemy
					row.plan = plan
					output.store_line(JSON.stringify(row))
				if row.error != "":
					failed = true
					push_error(row.error)
				var values := [row.turn, row.hp, row.people, row.records, row.study, row.repairs]
				for i in totals.size():
					totals[i] += values[i]
			var nums := PackedStringArray()
			for total in totals:
				nums.append("%5.1f" % (float(total) / count))
			print("%-12s %-13s %3d / %d    " % [enemy, plan, wins, count] + " | ".join(nums))
	if output:
		output.close()
	quit(int(failed))
