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
@export var salvage_rate: float

@export_group("Пограничный лес")
@export var timber_bonus: float
@export var forest_cost: float
@export var cover: float
@export var scout_food: int
@export var clues: Array[Dictionary]
@export var hypotheses: PackedStringArray

@export_group("Некромант")
@export var growth: float
@export var raid_threshold: float
@export var group_damage: int
@export var initial_groups: int
@export var reinforcement: int
@export var corruption_interval: int
@export var corruption_damage: int
@export var ward_wood: int
@export var ward_defense: int
