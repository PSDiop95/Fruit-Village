class_name VillageCore
extends RefCounted
## Mon Village : niveaux, production hors ligne, bonus de partie (logique pure).
## L'heure et sa cohérence sont fournies par l'appelant (anti-triche horloge :
## DailyRewards.coherent()).

const PERK_COINS := &"coins"
const PERK_CHEST := &"chest_hours"
const PERK_GOLD := &"gold"
const PERK_FEVER := &"fever_time"
const PERK_RUSH := &"rush_time"
const PERK_JOKER := &"joker"

var config: VillageConfig
var levels: Dictionary = {}  # id -> niveau (> 0)
var chest: float = 0.0
## Dernière heure prise en compte pour la production (unix, s). 0 = jamais.
var last_time: int = 0
var collected_total: int = 0
## Paliers déjà fêtés (nombre).
var milestones_done: int = 0


func _init(cfg: VillageConfig) -> void:
	config = cfg


func level(id: StringName) -> int:
	return int(levels.get(id, 0))


func total() -> int:
	var n := 0
	for id in levels:
		n += int(levels[id])
	return n


func is_complete() -> bool:
	return total() >= config.max_total()


func is_unlocked(def: VillageBuildingDef) -> bool:
	return def != null and total() >= def.requires


func is_max(def: VillageBuildingDef) -> bool:
	return level(def.id) >= def.max_level()


## Prix du prochain niveau, -1 si terminé.
func next_cost(def: VillageBuildingDef) -> int:
	return -1 if is_max(def) else def.costs[level(def.id)]


func can_build(def: VillageBuildingDef, coins: int) -> bool:
	return is_unlocked(def) and not is_max(def) and coins >= next_cost(def)


## Meilleure construction possible avec `coins` (la moins chère), ou null.
func affordable(coins: int) -> VillageBuildingDef:
	var best: VillageBuildingDef = null
	for b in config.buildings:
		if can_build(b, coins) and (best == null or next_cost(b) < next_cost(best)):
			best = b
	return best


## Prochain achat visé (le moins cher ouvert), ou null si tout est terminé.
func next_goal() -> VillageBuildingDef:
	return affordable(0x7fffffff)


## Monte d'un niveau (le paiement est fait par l'appelant). Produit d'abord au
## tarif de l'ancien niveau. Renvoie les pièces de palier gagnées.
func build(def: VillageBuildingDef, now: int, coherent: bool) -> int:
	accrue(now, coherent)
	levels[def.id] = level(def.id) + 1
	var gift := 0
	while milestones_done < config.milestones.size() and total() >= config.milestones[milestones_done]:
		if milestones_done < config.milestone_coins.size():
			gift += config.milestone_coins[milestones_done]
		milestones_done += 1
	return gift


# ---------------------------------------------------------------- Production

func income_per_hour() -> float:
	var sum := 0.0
	for b in config.buildings:
		var lv := level(b.id)
		if lv > 0 and lv <= b.income.size():
			sum += b.income[lv - 1]
	return sum


func chest_hours() -> float:
	return config.chest_hours + perk(PERK_CHEST)


func capacity() -> int:
	return int(round(income_per_hour() * chest_hours()))


## Met le coffre à jour. Horloge incohérente : rien ne bouge (ni gain, ni
## repère), la production reprend quand l'heure est de nouveau crédible.
func accrue(now: int, coherent: bool) -> void:
	if not coherent:
		return
	if last_time > 0 and now > last_time:
		chest = minf(chest + income_per_hour() * (now - last_time) / 3600.0, maxf(capacity(), chest))
	last_time = now


func available() -> int:
	return int(floor(chest + 0.0001))


func fill_ratio() -> float:
	var c := capacity()
	return clampf(chest / c, 0.0, 1.0) if c > 0 else 0.0


func is_full() -> bool:
	return capacity() > 0 and available() >= capacity()


## Vide le coffre ; renvoie les pièces entières (le reste est gardé).
func collect(now: int, coherent: bool) -> int:
	accrue(now, coherent)
	var n := available()
	chest -= n
	collected_total += n
	return n


## Secondes avant que le coffre soit plein (-1 : aucune production).
func seconds_to_full() -> int:
	var rate := income_per_hour()
	if rate <= 0.0:
		return -1
	return int(ceil(maxf(capacity() - chest, 0.0) / rate * 3600.0))


# ---------------------------------------------------------------- Bonus

func perk_value(def: VillageBuildingDef, lv: int) -> float:
	return def.perk_values[lv - 1] if lv > 0 and lv <= def.perk_values.size() else 0.0


func perk(kind: StringName) -> float:
	var sum := 0.0
	for b in config.buildings:
		if b.perk == kind:
			sum += perk_value(b, level(b.id))
	return sum


func perks() -> GamePerks:
	var p := GamePerks.new()
	p.coins_pct = perk(PERK_COINS)
	p.gold_chance = perk(PERK_GOLD)
	p.fever_time = perk(PERK_FEVER)
	p.rush_time = perk(PERK_RUSH)
	p.joker_every = int(perk(PERK_JOKER))
	return p


## Taille du baobab : 0 (jeune pousse) … nombre de paliers.
func baobab_stage() -> int:
	var s := 0
	for t in config.baobab_stages:
		s += int(total() >= t)
	return s


func villagers() -> int:
	if total() == 0:
		return 1
	return mini(1 + ceili(float(total()) / maxi(config.levels_per_villager, 1)), config.max_villagers)


# ---------------------------------------------------------------- Sauvegarde

func to_dict() -> Dictionary:
	var lv := {}
	for id in levels:
		lv[String(id)] = levels[id]
	return {"levels": lv, "chest": chest, "last_time": last_time,
		"collected_total": collected_total, "milestones_done": milestones_done}


## Valeurs bornées. Un bâtiment inconnu (version plus récente) est conservé
## mais ne compte pas dans la production.
func from_dict(d: Dictionary) -> void:
	levels = {}
	var lv: Variant = d.get("levels", {})
	if lv is Dictionary:
		for k in lv:
			var def := config.get_def(StringName(str(k)))
			var n := maxi(int(lv[k]), 0) if (lv[k] is int or lv[k] is float) else 0
			if def:
				n = mini(n, def.max_level())
			if n > 0:
				levels[StringName(str(k))] = n
	chest = clampf(_num(d.get("chest", 0.0)), 0.0, float(capacity()))
	last_time = maxi(int(_num(d.get("last_time", 0))), 0)
	collected_total = maxi(int(_num(d.get("collected_total", 0))), 0)
	milestones_done = clampi(int(_num(d.get("milestones_done", 0))), 0, config.milestones.size())


static func _num(v: Variant) -> float:
	if v is int or v is float:
		return float(v) if is_finite(float(v)) else 0.0
	return 0.0
