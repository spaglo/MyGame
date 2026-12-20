extends Resource

@export_group("Город")
@export var grid_size: int
@export var radius: int
@export var tick_seconds: float
@export var ticks_per_day: int
@export var days: int
@export var starting_food: int
@export var starting_wood: int
@export var population: int
@export var castle_hp: int
@export var buildings: Dictionary
@export var ration: float
@export var hunger_grace: int
@export var repair_cost: int
@export var repair_hp: int
@export_range(1, 12) var repair_days := 1
@export var salvage_rate: float

@export_group("Пограничный лес")
@export var timber_bonus: float
@export var forest_cost: float
@export var cover: float
@export var scout_food: int
@export var hypotheses: PackedStringArray
@export_range(0.0, 1.0, 0.01) var incident_chance: float
@export var incidents: Array[Dictionary]
@export var trail_cost: float

@export_group("Поселенцы")
@export_range(1, 12) var arrival_days: int
@export var population_limit: int
@export var housing := 9
@export var arrival_reserve: int
@export var arrival_food: int

@export_group("Некромант")
@export var growth: float
@export var raid_threshold: float
@export var group_damage: int
@export var grace_ticks: int
@export_range(0.0, 1.0, 0.01) var discovery_chance: float
@export_range(1, 10) var ambush_ticks := 2
@export var corruption_interval: int
@export var corruption_damage: int
@export var ward_wood: int
@export var ward_defense: int

@export_group("Усиленный набег")
@export_range(2, 60) var early_wave := 4
@export_range(2, 60) var late_wave := 9
@export var ram_power := 0
@export var ritual_power := 0
@export var barrier_wood := 16
@export var ward_per_fog := 0

@export_group("Городской дозор")
@export_range(1, 30) var patrol_ticks := 4
@export var patrol_food := 5
@export_range(1, 30) var inspection_ticks := 4
@export var inspection_wood := 12
@export var inquiry_wood := 6
@export var inquiry_ticks := 2
@export_range(1, 30) var watch_interval := 9

@export_group("Культ")
@export_range(1, 100) var cult_start := 8
@export_range(5, 40) var meeting_gap := 6
@export_range(1, 10) var mass_meeting := 5
@export var sabotage_food := 7
@export var sabotage_wood := 12
@export var crackdown_wood := 24

@export_group("Расследование и город")
@export var switch_wood := 12
@export var analyze_wood := 4
@export var analyze_ticks := 3
@export var recruit_food := 9
@export var tower_damage := 12
@export var tower_range := 9
@export var weapon_wood := 3
@export var weapon_power := 3

@export_group("Новые угрозы")
@export_range(4, 30) var swarm_interval := 12
@export_range(4, 30) var predator_interval := 12
@export_range(4, 30) var plague_interval := 13
@export_range(3, 30) var spread_interval := 7
@export_range(5, 80) var illness_ticks := 20
@export_range(4, 30) var hex_interval := 10
@export_range(1, 25) var panic_ticks := 5
