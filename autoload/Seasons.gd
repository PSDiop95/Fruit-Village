extends Node
## Autoload Seasons (V2-5) : saison du jour, fruits récoltés, bâtiments
## souvenirs. Logique : SeasonCore. Même horloge gardée que les récompenses :
## téléphone reculé dans le temps, aucune saison. 100 % hors ligne.

signal changed
signal built(id: StringName, level: int)

const SAVE_KEY := "seasons"

var config: SeasonsConfig = preload("res://data/seasons.tres")
var core: SeasonCore
## Aperçu (tests, captures, `-- --season=tabaski` en debug) : saison imposée.
var forced: StringName = &""


func _ready() -> void:
	core = SeasonCore.new(config)
	if OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--season="):
				forced = StringName(a.trim_prefix("--season="))
	SaveManager.register_system(SAVE_KEY, self)


func save_state() -> Dictionary:
	return core.to_dict()


func load_state(d: Dictionary) -> void:
	core = SeasonCore.new(config)
	core.from_dict(d)
	changed.emit()


func today() -> int:
	return DailyRewards.clock.today()


## Saison en cours, ou null.
func current() -> SeasonDef:
	if forced != &"":
		return config.get_def(forced)
	return core.active(today()) if DailyRewards.coherent() else null


func days_left() -> int:
	var def := current()
	if def == null:
		return 0
	return maxi(SeasonCore.days_left(def, today()), 1)


## Fruits de saison fusionnés pendant une partie de la saison `def`.
func earn(def: SeasonDef, n: int = 1) -> void:
	core.add(def, n)
	SaveManager.request_save()
	changed.emit()


## Construit un niveau du bâtiment de la saison EN COURS.
func build(id: StringName) -> bool:
	var def := current()
	if def == null or def.id != id or not core.build(def):
		return false
	SaveManager.save_data()
	Analytics.log_event(&"season_built", {"season": String(id), "building_level": core.level(id)})
	built.emit(id, core.level(id))
	changed.emit()
	return true


## Pastille du menu : nouvelle saison, ou bâtiment prêt à monter.
func has_news() -> bool:
	var def := current()
	return def != null and (core.can_build(def) or core.seen != SeasonCore.edition(def, today()))


func mark_seen() -> void:
	var def := current()
	if def == null:
		return
	var e := SeasonCore.edition(def, today())
	if core.seen != e:
		core.seen = e
		SaveManager.request_save()
		changed.emit()


## Clé de texte : SEASON_<ID>_<champ>.
static func key(id: StringName, field: String) -> String:
	return String(Loc.data_key("SEASON", id, field))
