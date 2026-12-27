class_name CompanionDef
extends Resource
## Un compagnon (animal fétiche) : modèle, prix, capacité utilisable une fois
## par partie. Textes : COMPANION_<ID>_NAME / _POWER / _DESC.

@export var id: StringName = &""
## Prix en pièces ; 0 = offert.
@export var price: int = 0
@export_file("*.glb") var model: String = ""
@export var portrait: Texture2D
## Une des constantes POWER_* de CompanionsCore.
@export var power: StringName = &""
## Réglage de la capacité : nombre de fruits, rang maximum ou secondes.
@export var amount: float = 1.0


func key(suffix: String) -> String:
	return "COMPANION_%s_%s" % [String(id).to_upper(), suffix]
