extends Node2D

const Game = preload("res://sim/game.gd")
const SCENES := {
	"farmer": preload("res://actors/units/farmer.tscn"),
	"lumberjack": preload("res://actors/units/lumberjack.tscn"),
	"warrior": preload("res://actors/units/warrior.tscn"),
	"hunter": preload("res://actors/units/hunter.tscn"),
	"undead": preload("res://actors/units/undead.tscn")
}

var scout_position := Vector2.ZERO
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


func enemy_position(unit: Dictionary, ground: TileMapLayer, fraction: float) -> Vector2:
	var here := ground.map_to_local(unit.path[unit.step])
	var next := ground.map_to_local(unit.path[unit.step + 1])
	return here.lerp(next, fraction).round()


func update_positions(game: Game, structures: Dictionary, ground: TileMapLayer, fraction: float) -> void:
	var used := []
	var assigned := {}
	for cell in game.buildings:
		var kind: String = game.buildings[cell]
		if kind == "castle":
			continue
		var spec: Resource = game.rules.buildings[kind]
		var first: int = assigned.get(spec.role, 0)
		var count := mini(spec.slots, game.on_duty(spec.role) - first)
		assigned[spec.role] = first + count
		var work: Marker2D = structures[cell].get_node("WorkSpot")
		for i in count:
			var phase: float = (game.tick + fraction) * 2.0 + i * 2.2 + cell.x
			var x := roundf(18 * sin(phase))
			var point := to_local(work.global_position) + Vector2(x, -absf(x)*0.45)
			_place("%s%d" % [spec.role, first + i], spec.role, point.round(), used)
	if not game.expedition.is_empty():
		var e := game.expedition
		var route: Array = e.path
		var outward := ceili(e.duration * 0.5)
		var ratio: float = (e.duration - e.eta + fraction) / outward
		if e.reached:
			ratio = (e.eta - fraction) / (e.duration - outward)
		var step := clampf(ratio * (route.size() - 1), 0, route.size() - 1)
		var start := ground.map_to_local(route[floori(step)])
		if step < 1:
			start = to_local(structures[game.castle_cell].get_node("Entrance").global_position)
		var end := ground.map_to_local(route[ceili(step)])
		scout_position = start.lerp(end, fmod(step, 1.0))
		_place("scout_" + e.role, e.role, scout_position, used)
	for unit in game.undead.units:
		_place("undead_%d" % unit.id, "undead", enemy_position(unit, ground, fraction), used)
	for key in _sprites.keys():
		if key not in used:
			_sprites[key].queue_free()
			_sprites.erase(key)
