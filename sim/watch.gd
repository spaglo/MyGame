extends RefCounted

# Учёт влияния не меняет профессию жителя и не создаёт лишних людей.
# Одновременно можно держать один городской наряд и одну лесную вылазку.
var converts := 0
var exposed := false
var stopped := 0
var freed := 0
var next_order_tick := 0
var order := ""
var role := ""
var worker := 0
var subject := 0
var eta := 0
var duration := 0
var alarm := ""
var alarm_tick := -1


func majority(population: int) -> int:
	return floori(population / 2.0) + 1


func wait_ticks(tick: int) -> int:
	return maxi(eta, next_order_tick - tick)


func start(task: String, member, length: int, next_tick: int) -> void:
	order = task
	role = member.role
	worker = member.id
	member.duty = task
	duration = length
	eta = length
	next_order_tick = next_tick


func finish() -> void:
	subject = 0
	worker = 0
	order = ""
	role = ""
	eta = 0


func release(amount: int) -> int:
	var n := mini(converts, amount)
	converts -= n
	freed += n
	return n


func intercept() -> bool:
	if order != "patrol":
		return false
	stopped += 1
	finish()
	return true
