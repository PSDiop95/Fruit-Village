class_name ChallengeCore
extends RefCounted
## Défi du jour (V2-1) — logique pure, sans scène ni autoload.
## - Jour = jour UTC (minuit UTC pour tous, quel que soit le fuseau).
## - Graine commune dérivée du jour : mêmes fruits pour tous les joueurs.
##   (Pas de déterminisme physique entre appareils : les scores ne sont pas
##   parfaitement comparables.)
## - Essais : `free_attempts` gratuits + `ad_attempts` accordés par rewarded.
## - Récompense : une seule par jour UTC, au PREMIER essai (gratuit) terminé.
##   La marque `rewarded_day` est posée AVANT le versement (registre).
## - Un essai commencé mais jamais terminé (appli tuée) est consommé sans
##   récompense au chargement suivant.
## - Horloge reculée : le jour effectif ne redescend jamais (max_day_seen).

const DAY := 86400

var config: ChallengeConfig
## Jour UTC effectif de l'état courant.
var day: int = -1
var max_day_seen: int = -1
var attempts_used: int = 0
var ad_attempts_granted: int = 0
var best_today: int = 0
## Dernier jour UTC dont la récompense a été versée (-1 : jamais).
var rewarded_day: int = -1
## Essai en cours : {} ou {"day": int, "index": int} (index 1 = premier essai).
var active: Dictionary = {}
## Historique, plus récent en dernier : {"day", "best", "attempts", "reward", "interrupted"}.
var history: Array[Dictionary] = []
var best_ever: int = 0
## Jours où au moins un essai a été terminé.
var days_completed: int = 0
var _today_reward: int = 0
var _today_finished: bool = false
var _today_interrupted: int = 0


func _init(p_config: ChallengeConfig) -> void:
	config = p_config


static func utc_day(unix: int) -> int:
	return floori(float(unix) / DAY)


## Graine du jour : entier 32 bits non nul, calcul indépendant du moteur
## (pas de hash() Godot, dont l'algorithme peut changer entre versions).
static func seed_for(p_day: int, salt: int) -> int:
	var x := (p_day ^ salt) & 0xFFFFFFFF
	for i in 3:
		x = ((x >> 16) ^ x) & 0xFFFFFFFF
		x = (x * 0x45d9f3b) & 0xFFFFFFFF
	x = ((x >> 16) ^ x) & 0xFFFFFFFF
	return x if x != 0 else 1


func seed_of_day() -> int:
	return seed_for(day, config.seed_salt)


## Fait avancer l'état au jour UTC `now_day` (jamais en arrière). Archive la
## journée précédente si elle a eu des essais. Renvoie le jour effectif.
func roll(now_day: int) -> int:
	var target := maxi(now_day, max_day_seen)
	max_day_seen = target
	# Partie commencée avant minuit UTC : elle se termine sur son propre jour.
	if not active.is_empty():
		return day
	if target != day:
		_archive()
		day = target
		attempts_used = 0
		ad_attempts_granted = 0
		best_today = 0
		_today_reward = 0
		_today_finished = false
		_today_interrupted = 0
	return day


func attempts_total() -> int:
	return config.free_attempts + ad_attempts_granted


func attempts_left() -> int:
	return maxi(attempts_total() - attempts_used, 0)


func can_start() -> bool:
	return active.is_empty() and attempts_left() > 0


## Essai bonus proposable (rewarded) : plus d'essai, bonus pas encore accordé.
func can_grant_ad_attempt() -> bool:
	return active.is_empty() and attempts_left() == 0 and ad_attempts_granted < config.ad_attempts


## À appeler UNIQUEMENT depuis le callback rewarded.
func grant_ad_attempt() -> bool:
	if not can_grant_ad_attempt():
		return false
	ad_attempts_granted += 1
	return true


## Premier lâcher de la partie : l'essai est consommé. Renvoie l'index (1..n) ou 0.
func begin_attempt() -> int:
	if not can_start():
		return 0
	attempts_used += 1
	active = {"day": day, "index": attempts_used}
	return attempts_used


func is_active() -> bool:
	return not active.is_empty()


func is_free_attempt(index: int) -> bool:
	return index >= 1 and index <= config.free_attempts


## Fin de l'essai en cours. `coherent` faux (horloge suspecte) : aucune
## récompense. Renvoie {"reward": int, "index": int, "best": bool}.
func finish_attempt(score: int, coherent: bool = true) -> Dictionary:
	if active.is_empty():
		return {"reward": 0, "index": 0, "best": false}
	var index := int(active.get("index", 0))
	active = {}
	score = maxi(score, 0)
	var is_best := score > best_today
	best_today = maxi(best_today, score)
	best_ever = maxi(best_ever, score)
	if not _today_finished:
		_today_finished = true
		days_completed += 1
	var reward := 0
	if coherent and is_free_attempt(index) and rewarded_day != day:
		rewarded_day = day  # marque AVANT tout versement : jamais deux fois
		reward = config.reward_for(score)
		_today_reward = reward
	return {"reward": reward, "index": index, "best": is_best}


func already_rewarded_today() -> bool:
	return rewarded_day == day


## Récompense que donnerait `score` (affichage), 0 si déjà versée aujourd'hui.
func preview_reward(score: int) -> int:
	return 0 if already_rewarded_today() else config.reward_for(score)


## Historique complet, journée en cours incluse si elle a eu des essais.
func full_history() -> Array[Dictionary]:
	var out := history.duplicate(true)
	if attempts_used > 0 or _today_interrupted > 0:
		out.append(_today_entry())
	return out


func _today_entry() -> Dictionary:
	return {"day": day, "best": best_today, "attempts": attempts_used, "reward": _today_reward,
		"interrupted": _today_interrupted}


func _archive() -> void:
	if day < 0 or (attempts_used == 0 and _today_interrupted == 0):
		return
	history.append(_today_entry())
	while history.size() > config.history_days:
		history.pop_front()


func to_dict() -> Dictionary:
	return {"day": day, "max_day_seen": max_day_seen, "attempts_used": attempts_used,
		"ad_attempts_granted": ad_attempts_granted, "best_today": best_today,
		"rewarded_day": rewarded_day, "active": active.duplicate(), "history": history.duplicate(true),
		"best_ever": best_ever, "days_completed": days_completed, "today_reward": _today_reward,
		"today_finished": _today_finished, "today_interrupted": _today_interrupted}


## Chargement : valeurs assainies. Un essai `active` sauvegardé vient d'une
## session interrompue (plantage, appli tuée) : consommé, sans récompense.
func from_dict(d: Dictionary) -> void:
	day = int(d.get("day", -1))
	max_day_seen = maxi(int(d.get("max_day_seen", day)), day)
	attempts_used = maxi(int(d.get("attempts_used", 0)), 0)
	ad_attempts_granted = clampi(int(d.get("ad_attempts_granted", 0)), 0, config.ad_attempts)
	best_today = maxi(int(d.get("best_today", 0)), 0)
	rewarded_day = int(d.get("rewarded_day", -1))
	best_ever = maxi(int(d.get("best_ever", 0)), best_today)
	days_completed = maxi(int(d.get("days_completed", 0)), 0)
	_today_reward = maxi(int(d.get("today_reward", 0)), 0)
	_today_finished = bool(d.get("today_finished", false))
	_today_interrupted = maxi(int(d.get("today_interrupted", 0)), 0)
	history.clear()
	var h: Variant = d.get("history", [])
	if h is Array:
		for e in h:
			if e is Dictionary:
				history.append({"day": int(e.get("day", 0)), "best": maxi(int(e.get("best", 0)), 0),
					"attempts": maxi(int(e.get("attempts", 0)), 0), "reward": maxi(int(e.get("reward", 0)), 0),
					"interrupted": maxi(int(e.get("interrupted", 0)), 0)})
	while history.size() > config.history_days:
		history.pop_front()
	active = {}
	var a: Variant = d.get("active", {})
	if a is Dictionary and not (a as Dictionary).is_empty():
		# Essai jamais terminé : consommé (attempts_used le compte déjà).
		if int(a.get("day", -1)) == day:
			_today_interrupted += 1
