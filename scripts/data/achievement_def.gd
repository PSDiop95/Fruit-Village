class_name AchievementDef
extends Resource
## V2-1.3 : un succès. Nom / description : clés ACH_<ID>_NAME / ACH_<ID>_DESC
## (localization/translations.csv). Condition : `stat` >= `target`.

## Identifiant stable (sauvegarde, analytics) : ne jamais le changer.
@export var id: StringName
## fusion, score, progression, challenge, orders, collection, loyalty
@export var category: StringName
## Statistique suivie (voir AchievementsCore.STATS).
@export var stat: StringName
@export var target: int = 1
## Pièces versées à la réclamation (une seule fois).
@export var reward: int = 20


func name_key() -> String:
	return "ACH_%s_NAME" % String(id).to_upper()


func desc_key() -> String:
	return "ACH_%s_DESC" % String(id).to_upper()
