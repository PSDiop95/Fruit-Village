class_name SeasonCore
extends RefCounted
## Saisons (V2-5), logique pure : quelle saison un jour donné, fruits de saison
## récoltés, bâtiments souvenirs. Aucune pièce n'entre ni ne sort d'ici.
##
## On garde le TOTAL récolté, jamais un solde : disponible = récolté - prix des
## niveaux construits. Deux sauvegardes se fusionnent alors sans rien créer.

const DAY := 86400
## Plafond de sécurité (sauvegarde abîmée).
const MAX_EARNED := 100000

var config: SeasonsConfig
var earned: Dictionary = {}  # id -> fruits récoltés en tout
var levels: Dictionary = {}  # id -> niveau du bâtiment (> 0)
## Dernière édition montrée au joueur (« tabaski:20580 »), pour la pastille.
var seen: String = ""


func _init(cfg: SeasonsConfig) -> void:
	config = cfg


# ---------------------------------------------------------------- Calendrier

## « AAAA-MM-JJ » -> numéro de jour (jours depuis 1970) ; -1 si invalide.
static func day_number(date: String) -> int:
	var p := date.strip_edges().split("-")
	if p.size() != 3 or not (p[0].is_valid_int() and p[1].is_valid_int() and p[2].is_valid_int()):
		return -1
	var d := {"year": int(p[0]), "month": int(p[1]), "day": int(p[2]), "hour": 0, "minute": 0, "second": 0}
	if d["month"] < 1 or d["month"] > 12 or d["day"] < 1 or d["day"] > 31:
		return -1
	return floori(float(Time.get_unix_time_from_datetime_dict(d)) / DAY)


static func year_of(day: int) -> int:
	return int(Time.get_date_dict_from_unix_time(day * DAY)["year"])


## Fenêtre [début, fin] (jours compris) de `def` qui contient `day`, sinon (-1, -1).
static func window_at(def: SeasonDef, day: int) -> Vector2i:
	for w in def.windows:
		var r := _range(w, "")
		if r.x >= 0 and day >= r.x and day <= r.y:
			return r
	if def.yearly != "":
		var r := _range(def.yearly, "%04d-" % year_of(day))
		if r.x >= 0 and day >= r.x and day <= r.y:
			return r
	return Vector2i(-1, -1)


static func _range(text: String, prefix: String) -> Vector2i:
	var p := text.split(":")
	if p.size() != 2:
		return Vector2i(-1, -1)
	var a := day_number(prefix + p[0])
	var b := day_number(prefix + p[1])
	return Vector2i(a, b) if a >= 0 and b >= a else Vector2i(-1, -1)


## Saison du jour (la première de la liste en cas de chevauchement), ou null.
func active(day: int) -> SeasonDef:
	for s in config.seasons:
		if window_at(s, day).x >= 0:
			return s
	return null


## Jours restants, aujourd'hui compris (0 si hors saison).
static func days_left(def: SeasonDef, day: int) -> int:
	var w := window_at(def, day)
	return w.y - day + 1 if w.x >= 0 else 0


## Clé d'une édition (« tabaski:20580 ») : la pastille revient chaque année.
static func edition(def: SeasonDef, day: int) -> String:
	return "%s:%d" % [def.id, window_at(def, day).x]


# ---------------------------------------------------------------- Récolte et bâtiment

func level(id: StringName) -> int:
	return int(levels.get(id, 0))


func spent(def: SeasonDef) -> int:
	var n := 0
	for i in mini(level(def.id), def.costs.size()):
		n += def.costs[i]
	return n


func available(def: SeasonDef) -> int:
	return maxi(int(earned.get(def.id, 0)) - spent(def), 0)


func is_max(def: SeasonDef) -> bool:
	return level(def.id) >= def.max_level()


## Fruits demandés pour le prochain niveau, -1 si terminé.
func next_cost(def: SeasonDef) -> int:
	return -1 if is_max(def) else def.costs[level(def.id)]


func can_build(def: SeasonDef) -> bool:
	return def != null and not is_max(def) and available(def) >= next_cost(def)


func add(def: SeasonDef, n: int) -> void:
	if def and n > 0:
		earned[def.id] = mini(int(earned.get(def.id, 0)) + n, MAX_EARNED)


func build(def: SeasonDef) -> bool:
	if not can_build(def):
		return false
	levels[def.id] = level(def.id) + 1
	return true


# ---------------------------------------------------------------- Sauvegarde

func to_dict() -> Dictionary:
	return {"earned": _plain(earned), "levels": _plain(levels), "seen": seen}


## Une saison inconnue (version plus récente du jeu) est conservée telle quelle.
func from_dict(d: Dictionary) -> void:
	earned = _clean(d.get("earned"), MAX_EARNED)
	levels = _clean(d.get("levels"), MAX_EARNED)
	for s in config.seasons:
		if levels.has(s.id):
			levels[s.id] = mini(levels[s.id], s.max_level())
	seen = d["seen"] if d.get("seen") is String else ""


static func _plain(m: Dictionary) -> Dictionary:
	var out := {}
	for k in m:
		out[String(k)] = int(m[k])
	return out


static func _clean(v: Variant, top: int) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for k in v:
			if (v[k] is int or v[k] is float) and int(v[k]) > 0:
				out[StringName(str(k))] = mini(int(v[k]), top)
	return out
