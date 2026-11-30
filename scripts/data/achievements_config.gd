class_name AchievementsConfig
extends Resource
## V2-1.3 : catalogue des succès (barème validé le 30/11/2026, 05 §4).

const CATEGORIES: Array[StringName] = [&"fusion", &"score", &"progression", &"challenge", &"orders",
	&"collection", &"loyalty"]

@export var achievements: Array[AchievementDef] = []


func get_def(id: StringName) -> AchievementDef:
	for a in achievements:
		if a.id == id:
			return a
	return null
