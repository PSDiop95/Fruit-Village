class_name SaveMerge
extends RefCounted
## V2-4 : que faire de la sauvegarde en ligne ? (pur, sans disque ni réseau)
##
## Chaque envoi porte un numéro de version tiré au hasard et la liste de ses
## ancêtres (section `cloud` du fichier). On sait ainsi qui descend de qui,
## sans jamais comparer des dates (l'horloge d'un téléphone n'est pas fiable).
##
## Deux parties jouées en parallèle ne se fusionnent pas toutes seules : pièces,
## village et journal d'achats forment un tout (additionner créerait des pièces).
## Le joueur choisit donc une base ; on y ajoute ce qui ne donne aucune pièce
## (records, album, XP, étoiles) et les achats payés dans l'autre partie.

enum Plan { NOTHING, UPLOAD, TAKE_REMOTE, CONFLICT }

## Sections propres à l'appareil : jamais prises en ligne.
const LOCAL_SECTIONS: Array[String] = ["social", "cloud", "ads"]
const MAX_ANCESTORS := 40
## Sections liées aux pièces : jamais recopiées d'une partie à l'autre, même
## absentes de la base (combine traite `iap` et `achievements` à part).
const COIN_SECTIONS: Array[String] = ["wallet", "village", "iap", "achievements", "missions", "daily",
	"companions"]


## `state` : section `cloud` locale {rev, print, seen}.
static func plan(local: Dictionary, remote: Dictionary, state: Dictionary) -> Plan:
	var rc := section(remote, "cloud")
	var rev := str(rc.get("rev", ""))
	var seen := _list(state.get("seen"))
	var now := fingerprint(local)
	if is_blank(local):
		return Plan.NOTHING if is_blank(remote) else Plan.TAKE_REMOTE
	if now == fingerprint(remote):
		return Plan.NOTHING
	if not rev.is_empty() and rev in seen:
		return Plan.UPLOAD  # la version en ligne est un ancêtre de la nôtre
	var base := str(state.get("rev", ""))
	if not base.is_empty() and base in _list(rc.get("seen")) and now == str(state.get("print", "")):
		return Plan.TAKE_REMOTE  # rien joué ici depuis : on suit l'autre appareil
	return Plan.CONFLICT


## Partie sans aucune progression (installation neuve).
static func is_blank(p: Dictionary) -> bool:
	var w := section(p, "wallet")
	return _int(_dict(p, "core").get("games_played")) == 0 and _int(section(p, "progression").get("xp")) == 0 \
		and _int(w.get("earned")) == 0 and _int(w.get("spent")) == 0 \
		and _list(section(p, "iap").get("credited")).is_empty()


## Empreinte de la progression : ne change que si le joueur a fait quelque
## chose (ni l'heure, ni la production du village, ni les compteurs de pub).
static func fingerprint(p: Dictionary) -> String:
	var core := _dict(p, "core")
	var w := section(p, "wallet")
	var parts := [_int(core.get("best_score")), _int(core.get("best_rank")), _int(core.get("games_played")),
		_int(w.get("coins")), _int(w.get("earned")), _int(w.get("spent")), _ints(w.get("stock")),
		_int(section(p, "progression").get("xp")), _ints(section(p, "village").get("levels")),
		_ints(section(p, "orders").get("stars")), _int(section(p, "rush").get("best")),
		_set_of(section(p, "collection").get("found")), _set_of(section(p, "achievements").get("claimed")),
		_set_of(section(p, "iap").get("credited")), _set_of(section(p, "iap").get("owned"))]
	# V2-5 : seulement s'il y a quelque chose, l'empreinte des autres ne bouge pas.
	var seasons := section(p, "seasons")
	for f in ["earned", "levels"]:
		if not _ints(seasons.get(f)).is_empty():
			parts.append([f, _ints(seasons.get(f))])
	var pets := section(p, "companions")
	for f in ["owned", "outfits"]:
		if not _list(pets.get(f)).is_empty():
			parts.append([f, _set_of(pets.get(f))])
	return JSON.stringify(parts).sha256_text().left(24)


## Union de deux parties divergentes : `base` choisie, complétée par `other`.
static func combine(base: Dictionary, other: Dictionary, shop: IapConfig, max_coins: int = 0) -> Dictionary:
	var out := base.duplicate(true)
	var sys: Dictionary = _dict(out, "systems")
	out["systems"] = sys
	# Section absente de la base (version plus récente du jeu) : conservée.
	for k in _dict(other, "systems"):
		if not sys.has(k) and not k in COIN_SECTIONS:
			sys[k] = _dict(other, "systems")[k].duplicate(true) if _dict(other, "systems")[k] is Dictionary \
				else _dict(other, "systems")[k]
	var core := _dict(out, "core")
	out["core"] = core
	for k in ["best_score", "best_rank", "games_played"]:
		core[k] = maxi(_int(core.get(k)), _int(_dict(other, "core").get(k)))
	_max_fields(sys, other, "progression", ["xp"])
	_max_fields(sys, other, "rush", ["best", "plays"])
	_max_fields(sys, other, "challenge", ["best_ever", "days_completed"])
	_max_fields(sys, other, "orders", ["attempts"])
	_max_maps(sys, other, "orders", ["stars", "best"])
	_max_maps(sys, other, "collection", ["specials"])
	_max_maps(sys, other, "achievements", ["counters"])
	# Totaux récoltés : le maximum ne crée aucun fruit (voir SeasonCore).
	_max_maps(sys, other, "seasons", ["earned", "levels"])
	_union_found(sys, other)
	_union_unlocked(sys, other)
	_best_week(sys, other)
	_carry_purchases(sys, other, shop, max_coins)
	return out


## Récompenses d'achat payées dans `other` et absentes de la base : versées une
## fois (les autres pièces de `other`, elles, ne le sont pas).
static func _carry_purchases(sys: Dictionary, other: Dictionary, shop: IapConfig, max_coins: int) -> void:
	var o := section(other, "iap")
	if o.is_empty():
		return
	var iap := _own(sys, "iap")
	var owned := _list(iap.get("owned"))
	for id in _list(o.get("owned")):
		if not id in owned:
			owned.append(id)
	owned.sort()
	iap["owned"] = owned
	var credited := _list(iap.get("credited"))
	var paid := _dict(iap, "paid")
	var o_paid := _dict(o, "paid")
	var w := _own(sys, "wallet")
	var stock := _dict(w, "stock")
	for key in _list(o.get("credited")):
		if key in credited:
			continue
		credited.append(key)
		if not o_paid.has(key):
			continue
		paid[key] = o_paid[key]
		var tag := str(o_paid[key]).split(":")
		var def := shop.get_def(StringName(tag[0]))
		if def == null:
			continue
		var n := clampi(int(tag[1]) if tag.size() > 1 else 1, 1, IapCore.MAX_QUANTITY)
		var before := _int(w.get("coins"))
		var coins := before + def.coins * n
		if max_coins > 0:
			coins = maxi(mini(coins, max_coins), before)
		w["coins"] = coins
		w["earned"] = _int(w.get("earned")) + coins - before
		for id in def.powerups:
			stock[String(id)] = _int(stock.get(String(id))) + int(def.powerups[id]) * n
	w["stock"] = stock
	iap["credited"] = credited
	iap["paid"] = paid


static func _union_found(sys: Dictionary, other: Dictionary) -> void:
	var o := _list(section(other, "collection").get("found"))
	if o.is_empty():
		return
	var c := _own(sys, "collection")
	var seen := {}
	for r in _list(c.get("found")) + o:
		seen[_int(r)] = true
	var ranks := seen.keys()
	ranks.sort()
	c["found"] = ranks


## Succès obtenus des deux côtés ; les récompenses déjà touchées suivent la base
## (celles de l'autre partie sont parties avec son porte-monnaie).
static func _union_unlocked(sys: Dictionary, other: Dictionary) -> void:
	var o := _dict(section(other, "achievements"), "unlocked")
	if o.is_empty():
		return
	var a := _own(sys, "achievements")
	var u := _dict(a, "unlocked")
	for k in o:
		if not u.has(k):
			u[k] = o[k]
	a["unlocked"] = u


## Classement : la semaine la plus récente ; même semaine, le meilleur score.
static func _best_week(sys: Dictionary, other: Dictionary) -> void:
	var o := section(other, "leaderboard_queue")
	if o.is_empty():
		return
	var l := _own(sys, "leaderboard_queue")
	var lw := _int(l.get("week", -1)) if not l.is_empty() else -1
	if _int(o.get("week", -1)) > lw:
		sys["leaderboard_queue"] = o.duplicate(true)
	elif _int(o.get("week", -1)) == lw:
		for k in ["best", "games", "sent"]:
			l[k] = maxi(_int(l.get(k)), _int(o.get(k)))


static func _max_fields(sys: Dictionary, other: Dictionary, name: String, fields: Array) -> void:
	var o := section(other, name)
	if o.is_empty():
		return
	var b := _own(sys, name)
	for f in fields:
		if o.has(f):
			b[f] = maxi(_int(b.get(f)), _int(o[f]))


static func _max_maps(sys: Dictionary, other: Dictionary, name: String, fields: Array) -> void:
	var o := section(other, name)
	if o.is_empty():
		return
	var b := _own(sys, name)
	for f in fields:
		var om := _dict(o, f)
		if om.is_empty():
			continue
		var bm := _dict(b, f)
		for k in om:
			bm[k] = maxi(_int(bm.get(k)), _int(om[k]))
		b[f] = bm


## Ce qui part en ligne : tout, sauf l'état propre à cet appareil.
static func outgoing(local: Dictionary, rev: String, seen: Array, unix: int) -> Dictionary:
	var out := local.duplicate(true)
	var sys := _dict(out, "systems")
	for k in LOCAL_SECTIONS:
		sys.erase(k)
	sys["cloud"] = {"rev": rev, "seen": seen.duplicate(), "time": unix}
	out["systems"] = sys
	return out


## Ce qui s'installe sur l'appareil : `data` avec les réglages et l'état propres
## à cet appareil. L'habillage du panier suit la partie (il est gagné).
static func incoming(data: Dictionary, local: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	var sys := _dict(out, "systems")
	for k in LOCAL_SECTIONS:
		sys.erase(k)
		var mine := section(local, k)
		if not mine.is_empty():
			sys[k] = mine.duplicate(true)
	out["systems"] = sys
	var core := _dict(out, "core")
	var skin: Variant = _dict(core, "settings").get("basket_skin", "")
	var settings := _dict(_dict(local, "core"), "settings").duplicate(true)
	settings["basket_skin"] = str(skin)
	core["settings"] = settings
	out["core"] = core
	return out


## Versions connues après avoir adopté `remote` : les nôtres et les siennes.
static func ancestors(seen: Array, remote: Dictionary) -> Array:
	var rc := section(remote, "cloud")
	return push_all(push_all(seen, _list(rc.get("seen"))), [rc.get("rev", "")])


static func push_all(seen: Array, revs: Array) -> Array:
	var out: Array = seen.duplicate()
	for r in revs:
		if not str(r).is_empty():
			out.erase(str(r))
			out.append(str(r))
	return out.slice(maxi(out.size() - MAX_ANCESTORS, 0))


## Chiffres montrés au joueur pour choisir.
static func summary(p: Dictionary) -> Dictionary:
	var lv := 0
	var levels := _dict(section(p, "village"), "levels")
	for k in levels:
		lv += _int(levels[k])
	return {"xp": _int(section(p, "progression").get("xp")), "coins": _int(section(p, "wallet").get("coins")),
		"best": _int(_dict(p, "core").get("best_score")), "games": _int(_dict(p, "core").get("games_played")),
		"village": lv, "time": _int(section(p, "cloud").get("time"))}


static func section(p: Dictionary, name: String) -> Dictionary:
	return _dict(_dict(p, "systems"), name)


## Section modifiable de `sys` (créée si absente ou abîmée).
static func _own(sys: Dictionary, name: String) -> Dictionary:
	if not sys.get(name) is Dictionary:
		sys[name] = {}
	return sys[name]


static func _dict(d: Dictionary, key: String) -> Dictionary:
	var v: Variant = d.get(key)
	return v if v is Dictionary else {}


static func _list(v: Variant) -> Array:
	return (v as Array).duplicate() if v is Array else []


static func _int(v: Variant) -> int:
	return int(v) if v is int or v is float else 0


## Contenu d'une liste sans tenir compte de l'ordre (les achats eux-mêmes, pas
## leur nombre : deux téléphones peuvent avoir fait chacun le même achat).
static func _set_of(v: Variant) -> Array:
	var out := _list(v).map(func(x: Variant) -> String: return str(_int(x)) if x is int or x is float else str(x))
	out.sort()
	return out


## Dictionnaire id -> nombre, trié et sans zéro (comparable après JSON).
static func _ints(v: Variant) -> Array:
	var out := []
	if v is Dictionary:
		var keys: Array = (v as Dictionary).keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
		for k in keys:
			if _int(v[k]) != 0:
				out.append([str(k), _int(v[k])])
	return out
