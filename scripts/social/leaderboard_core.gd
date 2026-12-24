class_name LeaderboardCore
extends RefCounted
## Meilleur score de la semaine (pur). Tient aussi lieu de file d'attente : seul
## le meilleur score compte, donc « à envoyer » = meilleur > dernier envoyé.
## Un score d'une semaine finie n'est jamais envoyé : le store le classerait
## dans la semaine en cours.

const DAY := 86400
const WEEK := 7 * DAY

var config: SocialConfig
## Numéro de la semaine en cours (-1 : jamais joué).
var week: int = -1
var best: int = 0
var games: int = 0
## Meilleur score reconnu par le store cette semaine.
var sent: int = 0
## Semaines finies, la plus récente d'abord : [{"w": int, "s": int}].
var history: Array[Dictionary] = []


func _init(p_config: SocialConfig) -> void:
	config = p_config


## Numéro de semaine d'une heure unix (s, UTC).
func week_of(unix: int) -> int:
	# 01/01/1970 = jeudi (jour 4, dimanche = 0).
	return floori(float(unix + _shift()) / WEEK)


func week_start(w: int) -> int:
	return w * WEEK - _shift()


func seconds_left(unix: int) -> int:
	return maxi(week_start(week_of(unix) + 1) - unix, 0)


func _shift() -> int:
	return config.week_utc_offset_hours * 3600 + (4 - config.week_start_weekday) * DAY


## Passe à la semaine de `unix`. true si la semaine a changé. Jamais en arrière.
func roll(unix: int) -> bool:
	var w := week_of(unix)
	if w <= week:
		return false
	if week >= 0 and best > 0:
		history.push_front({"w": week, "s": best})
		if history.size() > config.history_weeks:
			history.resize(config.history_weeks)
	week = w
	best = 0
	games = 0
	sent = 0
	return true


## Fin d'une partie classique. true : meilleur score de la semaine battu.
func record(score: int, unix: int) -> bool:
	roll(unix)
	games += 1
	if score <= best:
		return false
	best = score
	return true


## Score à envoyer maintenant (0 : rien).
func pending(unix: int) -> int:
	return best if week_of(unix) == week and best > sent else 0


func mark_sent(score: int, w: int) -> void:
	if w == week:
		sent = maxi(sent, mini(score, best))


func to_dict() -> Dictionary:
	return {"week": week, "best": best, "games": games, "sent": sent, "history": history.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	week = maxi(int(d.get("week", -1)), -1)
	best = maxi(int(d.get("best", 0)), 0)
	games = maxi(int(d.get("games", 0)), 0)
	sent = clampi(int(d.get("sent", 0)), 0, best)
	history.clear()
	var h: Variant = d.get("history", [])
	if h is Array:
		for e in h:
			if e is Dictionary and history.size() < config.history_weeks:
				history.append({"w": int(e.get("w", 0)), "s": maxi(int(e.get("s", 0)), 0)})
