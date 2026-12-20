extends Node2D

const Game = preload("res://sim/game.gd")
const Layout = preload("res://sim/layout.gd")
const SCENES := {
	"farmer": preload("res://actors/units/farmer.tscn"),
	"lumberjack": preload("res://actors/units/lumberjack.tscn"),
	"warrior": preload("res://actors/units/warrior.tscn"),
	"hunter": preload("res://actors/units/hunter.tscn"),
	"smith": preload("res://actors/units/smith.tscn"),
	"priest": preload("res://actors/units/priest.tscn"),
	"medic": preload("res://actors/units/medic.tscn"),
	"archer": preload("res://actors/units/archer.tscn"),
	"scholar": preload("res://actors/units/scholar.tscn"),
	"host": preload("res://actors/units/host.tscn"),
	"beetle": preload("res://actors/units/beetle.tscn"),
	"beast": preload("res://actors/units/beast.tscn"),
	"undead": preload("res://actors/units/undead.tscn")
}

var scout_position := Vector2.ZERO
var watch_position := Vector2.ZERO
var speed := 0.0
var _sprites := {}


func reset() -> void:
	for sprite in _sprites.values():
		sprite.queue_free()
	_sprites.clear()


func _place(key: String, role: String, point: Vector2, used: Array) -> void:
	used.append(key)
	if not _sprites.has(key):
		var sprite: AnimatedSprite2D = SCENES[role].instantiate()
		add_child(sprite)
		_sprites[key] = sprite
	var actor: AnimatedSprite2D = _sprites[key]
	if actor.position.x != point.x:
		actor.flip_h = actor.position.x > point.x
	actor.position = point
	actor.speed_scale = maxf(1, speed)
	var animation := &"walk" if speed > 0 else &"idle"
	if actor.animation != animation or not actor.is_playing():
		actor.play(animation)


func _along(path: Array, progress: float, ground: TileMapLayer) -> Vector2:
	var step := clampf(progress, 0.0, path.size() - 1.0)
	var here := Layout.point(ground, path[floori(step)])
	var there := Layout.point(ground, path[ceili(step)])
	return here.lerp(there, fmod(step, 1.0))


func enemy_position(unit: Dictionary, ground: TileMapLayer, fraction: float) -> Vector2:
	var offset: Vector2 = unit.offset
	return (_along(unit.path, unit.step + fraction * Layout.DIV, ground) + offset).round()


func _work_offset(role: String, phase: float) -> Vector2:
	var x := 11.0 * sin(phase)
	match role:
		"archer":
			return Vector2(5 * sin(phase * 0.5), -33)
		"smith", "scholar", "priest":
			return Vector2(x * 0.45, -absf(sin(phase * 2.0)) * 2.5)
	return Vector2(x, -absf(x) * 0.45)


func update_positions(game: Game, structures: Dictionary, ground: TileMapLayer, fraction: float, planning := false) -> void:
	var used := []
	var assigned := {}
	for cell in game.buildings:
		var kind: String = game.buildings[cell]
		if kind == "castle":
			continue
		var spec: Resource = game.rules.buildings[kind]
		if spec.role.is_empty():
			continue
		var first: int = assigned.get(spec.role, 0)
		var count := mini(spec.slots, game.on_duty(spec.role) + int(spec.role == "scholar" and game.studies.eta > 0) - first)
		assigned[spec.role] = first + count
		var work: Marker2D = structures[cell].get_node("WorkSpot")
		for i in count:
			var phase: float = (game.tick + fraction) * 2.0 + i * 2.2 + cell.x
			var point := to_local(work.global_position) + _work_offset(spec.role, phase)
			var key := "%s%d" % [spec.role, first + i]
			_place(key, spec.role, point.round(), used)
			_sprites[key].visible = not planning
	if not game.expedition.is_empty():
		var e := game.expedition
		var route: Array = e.path
		var outward := ceili(e.duration * 0.5)
		var ratio: float = (e.duration - e.eta + fraction) / outward
		if e.reached:
			ratio = (e.eta - fraction) / (e.duration - outward)
		var gate := to_local(structures[game.castle_cell].get_node("Entrance").global_position)
		var progress := clampf(ratio * (route.size() - 1), 0.0, route.size() - 1.0)
		scout_position = gate.lerp(_along(route, progress, ground), minf(progress, 1.0))
		if e.site == Layout.CITY:
			scout_position = gate + Vector2(sin(ratio * PI) * 12.0, ratio * 27.0)
		for i in e.party.size():
			var p := game.people.person(e.party[i])
			_place("scout_%d_" % i + p.role, p.role, scout_position + Vector2(-9, 4) * i, used)
	if game.watch.eta:
		var watch := game.watch
		var t: float = (watch.duration - watch.eta + fraction) / watch.duration
		var gate := to_local(structures[game.castle_cell].get_node("Entrance").global_position)
		# Дозор идёт от ворот вдоль дороги и возвращается. При проверке
		# житель остаётся на площади под стенами замка.
		var distance := 54.0 if watch.order == "patrol" else 18.0
		var y := (1.0 - absf(2.0 * t - 1.0)) * distance
		watch_position = gate + Vector2(7.0 * sin(y * 0.08) + 4.0 * sin(TAU * t), y)
		_place("watch_" + watch.role, watch.role, watch_position.round(), used)
	for unit in game.undead.units:
		_place("enemy_%d" % unit.id, unit.kind, enemy_position(unit, ground, fraction), used)
	for key in _sprites.keys():
		if key not in used:
			_sprites[key].queue_free()
			_sprites.erase(key)
