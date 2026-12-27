class_name HeroTips
extends RefCounted
## Ce que dit la mascotte dans sa bulle au menu : UNE chose à la fois, la plus
## utile maintenant. Logique pure, sans nœud (tests : test_title_menu.gd).
## Que du concret : une bulle n'annonce jamais ce qui n'est pas disponible.

## Nouveau joueur : ses premières pièces, son premier bâtiment.
const GUIDE := &"guide"
const COMPANIONS := &"companions"
const DAILY := &"daily"
const MISSIONS := &"missions"
const ACHIEVEMENTS := &"achievements"
const VILLAGE := &"village"
const CHALLENGE := &"challenge"
const SEASON := &"season"
const RECORD := &"record"
const WELCOME := &"welcome"
## Du plus au moins pressant.
const ORDER: Array[StringName] = [GUIDE, DAILY, ACHIEVEMENTS, MISSIONS, VILLAGE, COMPANIONS, CHALLENGE, SEASON]


## `ready` : id -> vrai si disponible ; `best_score` : record du joueur.
## Retour : {"id", "key" (traduction), "args"}.
static func pick(ready: Dictionary, best_score: int) -> Dictionary:
	for id in ORDER:
		if bool(ready.get(id, false)):
			return {"id": id, "key": "TIP_%s" % String(id).to_upper(), "args": []}
	if best_score > 0:
		return {"id": RECORD, "key": "TIP_RECORD", "args": [best_score]}
	return {"id": WELCOME, "key": "TIP_WELCOME", "args": []}
