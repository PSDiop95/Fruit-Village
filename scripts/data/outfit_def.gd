class_name OutfitDef
extends Resource
## Une tenue (coiffe + gilet), portée par n'importe quel compagnon.
## Modèles : hat_<id> et vest_<id> dans CompanionsConfig.outfit_model.
## Texte : OUTFIT_<ID>_NAME.

@export var id: StringName = &""
## Prix en pièces ; 0 = offerte.
@export var price: int = 0
@export var portrait: Texture2D


func name_key() -> String:
	return "OUTFIT_%s_NAME" % String(id).to_upper()
