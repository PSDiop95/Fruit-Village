class_name IapCore
extends RefCounted
## Règles des achats (V2-3), pures : quoi livrer, une seule fois par transaction.
## - le store est la source de vérité des droits définitifs ; `owned` n'est
##   qu'une copie locale (jeu hors ligne) corrigée par reconcile() ;
## - `credited` : empreintes des transactions déjà livrées. Elles sont dans la
##   même sauvegarde que les pièces : les deux avancent ou reculent ensemble.
##   C'est pourquoi SaveRecovery.fence ne reporte PAS ce journal (sinon un achat
##   absent du portefeuille restauré serait déclaré livré).

const GRANTED := &"granted"
const OWNED := &"owned"
const DUPLICATE := &"duplicate"
const PENDING := &"pending"
const REVOKED := &"revoked"
const INVALID := &"invalid"

const MAX_CREDITED := 400
const MAX_QUANTITY := 10

var config: IapConfig
var owned: Dictionary = {}  # String -> true
var credited: Array[String] = []
## V2-4 : contenu de chaque livraison (empreinte -> « produit:quantité »), pour
## ne pas perdre un achat quand deux appareils sont réunis (SaveMerge).
var paid: Dictionary = {}


func _init(p_config: IapConfig) -> void:
	config = p_config


static func fingerprint(transaction: String) -> String:
	return transaction.sha256_text().left(24)


func is_owned(id: StringName) -> bool:
	return owned.has(String(id))


func has_no_ads() -> bool:
	for p in config.products:
		if p.no_ads and is_owned(p.id):
			return true
	return false


## Applique un achat. Renvoie {result, coins, powerups, finalize} : l'appelant
## verse, SAUVEGARDE, puis seulement clôt l'achat auprès du store si `finalize`.
func apply(p: IapPurchase) -> Dictionary:
	var def := config.get_def(p.product)
	if def == null:
		return _out(INVALID)
	match p.state:
		IapPurchase.State.PENDING:
			return _out(PENDING)
		IapPurchase.State.REVOKED:
			if not def.consumable:
				owned.erase(String(def.id))
			return _out(REVOKED)
	if p.transaction.is_empty():
		return _out(INVALID)
	var key := fingerprint(p.transaction)
	if not def.consumable:
		owned[String(def.id)] = true
	if credited.has(key):
		return _out(DUPLICATE if def.consumable else OWNED, true)
	# Achat définitif restauré : le droit revient, les pièces ne sont pas reversées.
	if not def.consumable and not p.fresh:
		return _out(OWNED, true)
	var n := clampi(p.quantity, 1, MAX_QUANTITY) if def.consumable else 1
	credited.append(key)
	paid[key] = "%s:%d" % [def.id, n]
	_trim()
	var out := _out(GRANTED, true)
	out["coins"] = def.coins * n
	var pw := {}
	for id in def.powerups:
		pw[StringName(id)] = int(def.powerups[id]) * n
	out["powerups"] = pw
	return out


static func _out(result: StringName, finalize := false) -> Dictionary:
	return {"result": result, "coins": 0, "powerups": {}, "finalize": finalize}


## Aligne les droits définitifs sur la liste COMPLÈTE donnée par le store
## (remboursement, changement de compte). Renvoie true si un droit a changé.
func reconcile(store_owned: Array[StringName]) -> bool:
	var changed := false
	for p in config.products:
		if p.consumable:
			continue
		var has := p.id in store_owned
		if has != is_owned(p.id):
			changed = true
			if has:
				owned[String(p.id)] = true
			else:
				owned.erase(String(p.id))
	return changed


func to_dict() -> Dictionary:
	var ids := owned.keys()
	ids.sort()
	return {"owned": ids, "credited": credited.duplicate(), "paid": paid.duplicate()}


func _trim() -> void:
	if credited.size() > MAX_CREDITED:
		credited = credited.slice(credited.size() - MAX_CREDITED)
	for k in paid.keys():
		if not credited.has(k):
			paid.erase(k)


func from_dict(d: Dictionary) -> void:
	owned.clear()
	credited.clear()
	paid.clear()
	var o: Variant = d.get("owned", [])
	if o is Array:
		for id in o:
			if id is String and not (id as String).is_empty():
				owned[id] = true
	var c: Variant = d.get("credited", [])
	if c is Array:
		for k in c:
			if k is String and not (k as String).is_empty() and not credited.has(k):
				credited.append(k)
	var pd: Variant = d.get("paid", {})
	if pd is Dictionary:
		for k in pd:
			paid[str(k)] = str(pd[k])
	_trim()
