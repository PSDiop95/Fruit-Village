extends Node
## Autoload Achievements (V2-1.3). Logique : AchievementsCore. Lit les
## statistiques des systèmes existants (SaveManager, Progression, Collection,
## Challenge, Orders, DailyRewards) — aucune donnée dupliquée — et tient ses
## compteurs à vie propres. Déblocage rétroactif au chargement (joueurs V1).
## Réclamation : registre + solde dans la même écriture (save_data immédiat).

signal changed
signal unlocked(def: AchievementDef)

const FEATURE := &"achievements"
## Section de sauvegarde. Pas « achievements » : ce nom est déjà réservé
## (format différent) par les fixtures V2-0 ; une section inconnue n'est jamais
## réinterprétée ni écrasée (04_SAVE_SYSTEM_RULES).
const SAVE_KEY := "achievements_v21"

var config: AchievementsConfig = preload("res://data/achievements.tres")
var core: AchievementsCore
var clock := MetaClock.new()
var _ready_done: bool = false


func _ready() -> void:
	core = AchievementsCore.new(config)
	SaveManager.register_system(SAVE_KEY, self)
	Progression.level_up.connect(func(_l: int, _u: Array[StringName], _c: int) -> void: check())
	Collection.fruit_unlocked.connect(func(_r: int) -> void: check())
	Challenge.changed.connect(check)
	Orders.changed.connect(check)
	DailyRewards.claimed.connect(func(_i: int, _r: DailyRewardDef, streak: int) -> void:
		core.raise_to(&"best_streak", streak)
		check())
	_ready_done = true
	check()


func save_state() -> Dictionary:
	return core.to_dict()


func load_state(d: Dictionary) -> void:
	core = AchievementsCore.new(config)
	core.from_dict(d)
	if _ready_done:
		check.call_deferred()  # rétroactif : les autres systèmes sont chargés
	changed.emit()


## Statistiques lues dans les systèmes existants.
func external_stats() -> Dictionary:
	var stamps := 0
	for o in Orders.config.orders:
		if Orders.core.stars_of(o.id) >= 3:
			stamps += 1
	return {
		&"best_score": SaveManager.best_score,
		&"best_rank": SaveManager.best_rank,
		&"games": SaveManager.games_played,
		&"level": Progression.level(),
		&"album": Collection.count(),
		&"challenges": Challenge.core.days_completed,
		&"challenge_best": Challenge.core.best_ever,
		&"orders_done": Orders.core.orders_done(),
		&"stars": Orders.core.total_stars(),
		&"stamps": stamps,
		&"best_streak": DailyRewards.core.streak,
	}


func value_of(def: AchievementDef) -> int:
	return core.value_of(def.stat, external_stats())


func progress(def: AchievementDef) -> int:
	return core.progress(def, external_stats())


## Évalue et débloque. Renvoie le nombre de nouveaux succès.
func check() -> int:
	if core == null:
		return 0
	var fresh := core.evaluate(external_stats(), clock.now())
	for a in fresh:
		Analytics.log_event(&"achievement_unlocked", {"achievement_id": String(a.id),
			"category": String(a.category), "reward": a.reward})
		unlocked.emit(a)
	if not fresh.is_empty():
		SaveManager.request_save()
		changed.emit()
	return fresh.size()


# ---------------------------------------------------------------- Événements de partie (GameMeta)

func on_merge(rank_created: int, combo: int) -> void:
	core.add(&"merges", 1)
	core.raise_to(&"best_combo", combo)
	if rank_created < 0:
		core.add(&"baobabs", 1)


func on_game_end(score: int) -> void:
	core.add(&"total_score", score)
	check()
	SaveManager.request_save()


# ---------------------------------------------------------------- Réclamation

func claimable_count() -> int:
	return core.claimable_count()


func claim(id: StringName) -> int:
	var reward := core.claim(id)
	if reward <= 0:
		return 0
	Wallet.earn(reward, &"achievement")
	SaveManager.save_data()
	changed.emit()
	return reward
