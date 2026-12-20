extends Resource

@export var title: String
@export var wood: int
@export var food: int
@export var role: String
@export var profession: String
@export var slots: int
@export var yield_food: float
@export var yield_wood: float
@export var defense: int
@export var scouting: float
@export_range(0.0, 1.0, 0.01) var death_chance: float
@export var scout_name: String
@export_range(1, 3) var size := 1
@export_multiline var description := ""
@export var durability := 0
