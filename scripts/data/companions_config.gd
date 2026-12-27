class_name CompanionsConfig
extends Resource
## Compagnons et tenues (data/companions.tres). Le premier de chaque liste est
## offert et porté par défaut.

@export var companions: Array[CompanionDef] = []
@export var outfits: Array[OutfitDef] = []
@export_file("*.glb") var outfit_model: String = "res://assets/models/tenues.glb"

@export_group("Capacités")
## Rugissement : impulsion donnée aux fruits (m/s), plus forte que « Secouer ».
@export var roar_horizontal: float = 3.2
@export var roar_vertical: float = 4.5


func get_companion(id: StringName) -> CompanionDef:
	for d in companions:
		if d.id == id:
			return d
	return null


func get_outfit(id: StringName) -> OutfitDef:
	for d in outfits:
		if d.id == id:
			return d
	return null
