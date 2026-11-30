class_name AchievementsCore
extends RefCounted
## V2-1.3 : succès (pur, testable). Statistiques : compteurs à vie propres
## (fusions, score cumulé, meilleur combo, baobabs, meilleure série) + valeurs
## lues dans les systèmes existants (fournies par l'autoload : record, plus gros
## fruit, parties, niveau, album, défi, commandes).
## - Déblocage automatique, daté (unix), jamais retiré.
## - Récompense à la réclamation, une seule fois : l'id est ajouté à `claimed`
##   AVANT le versement (registre).

const OWN_STATS: Array[StringName] = [&"merges", &"total_score", &"best_combo", &"baobabs", &"best_streak"]
const MAX_STATS: Array[StringName] = [&"best_combo", &"best_streak"]

var config: AchievementsConfig
## Compteurs propres (OWN_STATS).
var counters: Dictionary = {}
## id (String) -> unix du déblocage
var unlocked: Dictionary = {}
## ids (String) réclamés
var claimed: Dictionary = {}


func _init(p_config: AchievementsConfig) -> void:
	config = p_config
	for s in OWN_STATS:
		counters[String(s)] = 0


func add(stat: StringName, amount: int) -> void:
	if amount > 0 and counters.has(String(stat)):
		counters[String(stat)] = int(counters[String(stat)]) + amount


func raise_to(stat: StringName, value: int) -> void:
	if counters.has(String(stat)):
		counters[String(stat)] = maxi(int(counters[String(stat)]), value)


## Valeur d'une stat : compteur propre, sinon `external` (systèmes existants).
func value_of(stat: StringName, external: Dictionary) -> int:
	if counters.has(String(stat)):
		return maxi(int(counters[String(stat)]), int(external.get(stat, 0)))
	return int(external.get(stat, 0))


func progress(def: AchievementDef, external: Dictionary) -> int:
	return mini(value_of(def.stat, external), def.target)


func is_unlocked(id: StringName) -> bool:
	return unlocked.has(String(id))


func is_claimed(id: StringName) -> bool:
	return claimed.has(String(id))


func can_claim(id: StringName) -> bool:
	return is_unlocked(id) and not is_claimed(id)


func claimable_count() -> int:
	var n := 0
	for a in config.achievements:
		if can_claim(a.id):
			n += 1
	return n


## Débloque tout ce qui est atteint. Renvoie les définitions nouvellement débloquées.
func evaluate(external: Dictionary, now: int) -> Array[AchievementDef]:
	var out: Array[AchievementDef] = []
	for a in config.achievements:
		if is_unlocked(a.id):
			continue
		if value_of(a.stat, external) >= a.target:
			unlocked[String(a.id)] = now
			out.append(a)
	return out


## Réclamation : renvoie la récompense (0 si impossible ou déjà réclamé).
func claim(id: StringName) -> int:
	var a := config.get_def(id)
	if a == null or not can_claim(id):
		return 0
	claimed[String(id)] = true  # registre AVANT versement
	return maxi(a.reward, 0)


func to_dict() -> Dictionary:
	var c: Array[String] = []
	for k in claimed:
		c.append(String(k))
	c.sort()
	return {"counters": counters.duplicate(), "unlocked": unlocked.duplicate(), "claimed": c}


## Chargement assaini ; ids inconnus conservés (jamais d'effacement silencieux).
func from_dict(d: Dictionary) -> void:
	var cs: Variant = d.get("counters", {})
	if cs is Dictionary:
		for k in cs:
			counters[String(k)] = maxi(int(cs[k]), 0)
	unlocked.clear()
	var u: Variant = d.get("unlocked", {})
	if u is Dictionary:
		for k in u:
			unlocked[String(k)] = maxi(int(u[k]), 0)
	claimed.clear()
	var cl: Variant = d.get("claimed", [])
	if cl is Array:
		for k in cl:
			if unlocked.has(String(k)):
				claimed[String(k)] = true
