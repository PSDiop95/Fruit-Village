extends Node
## Autoload Rush (V2-2) : record et compteur du mode contre la montre.

signal changed

var config: RushConfig = preload("res://data/rush.tres")
var best: int = 0
var plays: int = 0


func _ready() -> void:
	SaveManager.register_system("rush", self)


func save_state() -> Dictionary:
	return {"best": best, "plays": plays}


func load_state(d: Dictionary) -> void:
	best = maxi(int(d.get("best", 0)), 0)
	plays = maxi(int(d.get("plays", 0)), 0)
	changed.emit()


func is_unlocked() -> bool:
	return Progression.is_unlocked(ProgressionCore.RUSH)


## Fin de partie Rush. true : nouveau record.
func record(score: int) -> bool:
	plays += 1
	var is_record := score > best
	best = maxi(best, score)
	SaveManager.request_save()
	changed.emit()
	return is_record
