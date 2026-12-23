class_name VillageConfig
extends Resource
## Mon Village (V2-2) : bâtiments, coffre hors ligne, fêtes de palier.

@export var buildings: Array[VillageBuildingDef] = []
## Heures de production gardées dans le coffre sans bonus.
@export var chest_hours: float = 4.0
## Niveaux de village fêtés, et pièces offertes (alignés).
@export var milestones: PackedInt32Array
@export var milestone_coins: PackedInt32Array
## Niveaux de village où le baobab grandit.
@export var baobab_stages: PackedInt32Array
## Un habitant de plus tous les N niveaux.
@export var levels_per_villager: int = 3
@export var max_villagers: int = 9
## Pas de rappel « coffre plein » avant ce délai (h).
@export var notify_min_hours: float = 2.0
@export var notify_quiet_from: int = 22
@export var notify_quiet_to: int = 9


func get_def(id: StringName) -> VillageBuildingDef:
	for b in buildings:
		if b.id == id:
			return b
	return null


func max_total() -> int:
	var n := 0
	for b in buildings:
		n += b.max_level()
	return n
