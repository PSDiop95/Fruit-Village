class_name VillageBuildingDef
extends Resource
## Un bâtiment du village (data/village.tres). Un élément de tableau par niveau.
## Nom et description : clés VILLAGE_<ID>_NAME et VILLAGE_<ID>_DESC.

@export var id: StringName
@export var costs: PackedInt32Array
## Pièces par heure à chaque niveau.
@export var income: PackedFloat32Array
## Bonus de partie : coins | chest_hours | gold | fever_time | rush_time | joker.
@export var perk: StringName
@export var perk_values: PackedFloat32Array
## Niveau de village (somme des niveaux) nécessaire pour commencer.
@export var requires: int = 0
## Emplacement dans le décor (x, z) et orientation.
@export var plot: Vector2
@export var yaw_degrees: float = 0.0


func max_level() -> int:
	return costs.size()
