class_name CompanionsCore
extends RefCounted
## Compagnons et tenues possédés, choix du joueur et règles des capacités.
## Logique pure (tests : test_companions.gd) ; paiement dans l'autoload.

## Retire le ou les fruits les plus hauts.
const POWER_PICK := &"pick"
## Le fruit tenu copie le plus gros fruit du panier (rang plafonné).
const POWER_MIMIC := &"mimic"
## Aucun débordement possible pendant quelques secondes.
const POWER_CALM := &"calm"
## Secoue tout le panier.
const POWER_ROAR := &"roar"
## Retire les plus petits fruits.
const POWER_TRAMPLE := &"trample"

var config: CompanionsConfig
## Achetés (identifiants, y compris ceux d'une version plus récente du jeu).
var owned: Array[StringName] = []
var outfits: Array[StringName] = []
var _companion: StringName = &""
var _outfit: StringName = &""


func _init(cfg: CompanionsConfig) -> void:
	config = cfg


func owns(id: StringName) -> bool:
	var d := config.get_companion(id)
	return d != null and (d.price <= 0 or id in owned)


func owns_outfit(id: StringName) -> bool:
	var d := config.get_outfit(id)
	return d != null and (d.price <= 0 or id in outfits)


## Compagnon choisi (le premier si le choix n'est plus valable).
func companion() -> CompanionDef:
	return config.get_companion(_companion) if owns(_companion) else config.companions[0]


func outfit() -> OutfitDef:
	return config.get_outfit(_outfit) if owns_outfit(_outfit) else config.outfits[0]


func select(id: StringName) -> bool:
	if not owns(id):
		return false
	_companion = id
	return true


func select_outfit(id: StringName) -> bool:
	if not owns_outfit(id):
		return false
	_outfit = id
	return true


## Acheté puis choisi aussitôt. Faux si inconnu ou déjà possédé.
func grant(id: StringName) -> bool:
	if config.get_companion(id) == null or owns(id):
		return false
	owned.append(id)
	return select(id)


func grant_outfit(id: StringName) -> bool:
	if config.get_outfit(id) == null or owns_outfit(id):
		return false
	outfits.append(id)
	return select_outfit(id)


## Quelque chose de nouveau à la portée du joueur ?
func affordable(coins: int) -> bool:
	for d in config.companions:
		if not owns(d.id) and coins >= d.price:
			return true
	for d in config.outfits:
		if not owns_outfit(d.id) and coins >= d.price:
			return true
	return false


## Rang copié par le perroquet : le plus gros du panier, plafonné ; -1 si cela
## ne ferait pas mieux que le fruit déjà tenu.
static func mimic_rank(ranks: Array[int], held: int, max_rank: int) -> int:
	var best := -1
	for r in ranks:
		best = maxi(best, mini(r, max_rank))
	return best if best > held else -1


## Indices des `count` plus petits rangs (ordre stable : partie reproductible).
static func smallest(ranks: Array[int], count: int) -> Array[int]:
	var idx: Array[int] = []
	idx.assign(range(ranks.size()))
	idx.sort_custom(func(a: int, b: int) -> bool:
		return ranks[a] < ranks[b] if ranks[a] != ranks[b] else a < b)
	return idx.slice(0, maxi(count, 0))


func to_dict() -> Dictionary:
	return {"owned": _strings(owned), "outfits": _strings(outfits),
		"companion": String(_companion), "outfit": String(_outfit)}


func from_dict(d: Dictionary) -> void:
	owned = _ids(d.get("owned"))
	outfits = _ids(d.get("outfits"))
	_companion = StringName(str(d.get("companion", "")))
	_outfit = StringName(str(d.get("outfit", "")))


static func _strings(ids: Array[StringName]) -> Array:
	return ids.map(func(i: StringName) -> String: return String(i))


static func _ids(v: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	if v is Array:
		for x in v:
			if (x is String or x is StringName) and not StringName(x) in out and not str(x).is_empty():
				out.append(StringName(x))
	return out
