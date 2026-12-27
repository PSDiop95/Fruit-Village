class_name SeasonsConfig
extends Resource
## Calendrier des saisons (data/seasons.tres). En cas de chevauchement, la
## première de la liste l'emporte.

@export var seasons: Array[SeasonDef] = []


func get_def(id: StringName) -> SeasonDef:
	for s in seasons:
		if s.id == id:
			return s
	return null
