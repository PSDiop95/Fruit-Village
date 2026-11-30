class_name OrdersCore
extends RefCounted
## V2-1.2 : progression des Commandes du marché (pur, testable).
## - Déblocage séquentiel : commande i jouable si i == 0 ou si i-1 a ≥ 1 étoile.
## - Étoiles max conservées par identifiant stable (jamais de baisse).
## - Récompense : pièces pour les étoiles NOUVELLES seulement. Le meilleur
##   nombre d'étoiles est enregistré AVANT le versement : il sert de registre
##   (« order:<id>:star<n> » déjà payé ⇔ stars[id] >= n).

var config: OrdersConfig
## id (String) -> étoiles max (1..3)
var stars: Dictionary = {}
## id -> meilleur score
var best: Dictionary = {}
var attempts: int = 0
var completed_count: int = 0


func _init(p_config: OrdersConfig) -> void:
	config = p_config


func count() -> int:
	return config.orders.size()


func stars_of(id: StringName) -> int:
	return int(stars.get(String(id), 0))


func is_unlocked(index: int) -> bool:
	if index < 0 or index >= count():
		return false
	return index == 0 or stars_of(config.orders[index - 1].id) >= 1


## Première commande pas encore réussie (ou la dernière si tout est fait).
func next_index() -> int:
	for i in count():
		if stars_of(config.orders[i].id) == 0:
			return i
	return count() - 1


func total_stars() -> int:
	var t := 0
	for k in stars:
		t += int(stars[k])
	return t


func orders_done() -> int:
	var n := 0
	for o in config.orders:
		if stars_of(o.id) > 0:
			n += 1
	return n


## Enregistre un résultat. Renvoie {"stars", "new_stars", "coins", "first_clear"}.
func record(index: int, got: int, score: int) -> Dictionary:
	var res := {"stars": 0, "new_stars": 0, "coins": 0, "first_clear": false}
	if not is_unlocked(index):
		return res
	attempts += 1
	var o: OrderDef = config.orders[index]
	var key := String(o.id)
	got = clampi(got, 0, 3)
	best[key] = maxi(int(best.get(key, 0)), maxi(score, 0))
	var prev := stars_of(o.id)
	res["stars"] = got
	if got <= prev:
		return res
	stars[key] = got  # registre AVANT versement
	if prev == 0:
		completed_count += 1
		res["first_clear"] = true
	res["new_stars"] = got - prev
	res["coins"] = (got - prev) * config.coins_per_star(o.tier)
	return res


func to_dict() -> Dictionary:
	return {"stars": stars.duplicate(), "best": best.duplicate(), "attempts": attempts}


## Chargement assaini. Identifiants inconnus (commande retirée d'une version)
## CONSERVÉS tels quels : jamais d'effacement silencieux.
func from_dict(d: Dictionary) -> void:
	stars.clear()
	best.clear()
	var s: Variant = d.get("stars", {})
	if s is Dictionary:
		for k in s:
			var v := clampi(int(s[k]), 0, 3)
			if v > 0:
				stars[String(k)] = v
	var b: Variant = d.get("best", {})
	if b is Dictionary:
		for k in b:
			best[String(k)] = maxi(int(b[k]), 0)
	attempts = maxi(int(d.get("attempts", 0)), 0)
	completed_count = orders_done()
