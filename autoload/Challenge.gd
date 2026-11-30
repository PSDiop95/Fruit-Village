extends Node
## Autoload Challenge (V2-1) : Défi du jour. Logique : ChallengeCore.
## Récompenses calculées par le Core ; ici : versement (Wallet), sauvegarde
## IMMÉDIATE (registre + solde dans la même écriture atomique), analytics.
## 100 % hors ligne : l'essai gratuit ne dépend d'aucun service.

signal changed

var config: ChallengeConfig = preload("res://data/challenge.tres")
var core: ChallengeCore
var clock := MetaClock.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	core = ChallengeCore.new(config)
	SaveManager.register_system("challenge", self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		refresh()


func save_state() -> Dictionary:
	return core.to_dict()


func load_state(d: Dictionary) -> void:
	core = ChallengeCore.new(config)
	core.from_dict(d)
	core.roll(clock.utc_day())
	changed.emit()


func use_clock(c: MetaClock) -> void:
	clock = c
	refresh()


## Passe au jour UTC courant (minuit UTC) si besoin.
func refresh() -> void:
	var before := core.day
	core.roll(clock.utc_day())
	if core.day != before:
		changed.emit()


func is_unlocked() -> bool:
	return Progression.is_unlocked(ProgressionCore.CHALLENGE)


func day() -> int:
	refresh()
	return core.day


func seed() -> int:
	refresh()
	return core.seed_of_day()


func attempts_left() -> int:
	refresh()
	return core.attempts_left()


func can_play() -> bool:
	refresh()
	return is_unlocked() and core.can_start()


## Bouton « Essai bonus » : visible seulement si une rewarded est prête.
func can_offer_extra() -> bool:
	refresh()
	return is_unlocked() and core.can_grant_ad_attempt() \
		and AdsManager.is_rewarded_ready(AdsConfig.CHALLENGE_RETRY)


## Lance la rewarded de l'essai bonus. `on_done(granted: bool)`.
func request_extra(on_done: Callable = Callable()) -> bool:
	if not can_offer_extra():
		return false
	var granted := [false]
	var started := AdsManager.show_rewarded(AdsConfig.CHALLENGE_RETRY, func() -> void:
		granted[0] = grant_extra(),
		func(_rewarded: bool) -> void:
			if on_done.is_valid():
				on_done.call(granted[0]))
	return started


## Callback rewarded UNIQUEMENT. Sauvegarde immédiate.
func grant_extra() -> bool:
	refresh()
	if not core.grant_ad_attempt():
		return false
	SaveManager.save_data()
	changed.emit()
	return true


## Premier lâcher d'une partie de Défi : l'essai est consommé et sauvegardé.
func begin_attempt() -> int:
	refresh()
	var index := core.begin_attempt()
	if index == 0:
		return 0
	SaveManager.save_data()
	Analytics.log_event(&"daily_challenge_started", {"mode": "challenge", "day": core.day,
		"attempt": _attempt_kind(index), "level": Progression.level()})
	changed.emit()
	return index


func is_attempt_active() -> bool:
	return core.is_active()


## Fin de l'essai : récompense (une fois par jour UTC) versée et sauvegardée
## dans la même écriture. Renvoie {"reward", "index", "best", "best_today", "attempts_left"}.
func finish_attempt(score: int) -> Dictionary:
	if not core.is_active():
		return {"reward": 0, "index": 0, "best": false, "best_today": core.best_today,
			"attempts_left": core.attempts_left()}
	var res := core.finish_attempt(score, DailyRewards.coherent())
	var reward: int = res["reward"]
	if reward > 0:
		Wallet.earn(reward, &"challenge")
	SaveManager.save_data()
	var kind := _attempt_kind(int(res["index"]))
	Analytics.log_event(&"daily_challenge_completed", {"mode": "challenge", "day": core.day,
		"score": score, "attempt": kind, "result": "best" if res["best"] else "done",
		"level": Progression.level()})
	if reward > 0:
		Analytics.log_event(&"daily_challenge_rewarded", {"mode": "challenge", "day": core.day,
			"score": score, "reward": reward})
	res["best_today"] = core.best_today
	res["attempts_left"] = core.attempts_left()
	changed.emit()
	return res


## Secondes avant le prochain défi (minuit UTC).
func seconds_until_next() -> int:
	return (core.day + 1) * ChallengeCore.DAY - clock.now()


func _attempt_kind(index: int) -> String:
	return "free" if core.is_free_attempt(index) else "rewarded"
