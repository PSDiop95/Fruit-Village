class_name GameMeta
extends Node
## Pont partie → systèmes méta (aucune UI) : missions, album, analytics en
## direct ; pièces, XP, compteur de parties à la clôture (finalize).
## La clôture a lieu quand la partie est vraiment finie : offre « Continuer »
## refusée / indisponible, Rejouer, Menu. Idempotente.

signal finalized(summary: Dictionary)

var game: Game
var merges: int = 0
var combos: int = 0
var drops: int = 0
var powerups_used: int = 0
var duration: float = 0.0
var is_finalized: bool = false
## {score, max_rank, coins, xp, levels, level_coins, cause, duration, …}
var summary: Dictionary = {}
## V2-1 : Commande en cours (null hors MODE_ORDER).
var order_run: OrderRun
var _settle: float = 0.0


func bind(g: Game) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_PAUSABLE
	game.dropped.connect(_on_dropped)
	game.merged.connect(_on_merged)
	game.powerups.used.connect(_on_powerup_used)
	game.powerups.ability_used.connect(func(d: CompanionDef) -> void:
		Analytics.log_event(&"companion_ability", {"companion": String(d.id)}))
	if game.is_order():
		order_run = OrderRun.new(game.order)
		game.score_changed.connect(order_run.set_score)
		game.danger_changed.connect(func(_r: float, state: DangerMonitor.State) -> void:
			if state != DangerMonitor.State.SAFE:
				order_run.on_danger())
		Orders.on_started(game.order_index)
	Missions.refresh()
	AdsManager.notify_game_started()
	Analytics.log_event(&"game_start", {"games_played": SaveManager.games_played,
		"level": Progression.level()})


func _process(delta: float) -> void:
	if game and not game.is_over:
		var dt := delta / maxf(Engine.time_scale, 0.01)
		duration += dt
		# Commande : tous les lâchers joués → la partie se termine une fois
		# les fusions retombées (settle_seconds).
		if order_run and not order_run.can_drop():
			_settle += dt
			if _settle >= Orders.config.settle_seconds:
				game._end_game()


## V2-1 : lâcher encore autorisé (Commande : limite de lâchers).
func can_drop() -> bool:
	return order_run == null or order_run.can_drop()


func _on_dropped(fruit: Fruit) -> void:
	drops += 1
	if drops == 1 and game.is_challenge():
		Challenge.begin_attempt()  # essai consommé et sauvegardé dès le 1er lâcher
	if order_run:
		order_run.on_drop()
		_settle = 0.0
	if fruit.kind == &"":
		Collection.discover(fruit.rank)


func _on_merged(rank_created: int, _pos: Vector3, _points: int, combo: int) -> void:
	merges += 1
	Achievements.on_merge(rank_created, combo)
	if rank_created < 0:
		Collection.discover_special(Collection.BAOBAB)  # album : carte « Moment Baobab »
	Missions.report(MissionDef.Kind.MERGES)
	# Un combo = une cascade qui atteint x2 (comptée une fois).
	if combo == 2:
		combos += 1
		Missions.report(MissionDef.Kind.COMBOS)
		if order_run:
			order_run.on_event(MissionDef.Kind.COMBOS)
	if order_run:
		order_run.on_event(MissionDef.Kind.MERGES)
		if rank_created >= 0:
			order_run.on_event(MissionDef.Kind.CREATE_RANK, 1, rank_created)
	var rank := rank_created if rank_created >= 0 else game.catalog.max_rank() + 1
	Analytics.log_event(&"merge", {"rank": rank + 1})
	if rank_created >= 0:
		Collection.discover(rank_created)
		Missions.report(MissionDef.Kind.CREATE_RANK, 1, rank_created)


func _on_powerup_used(id: StringName, source: StringName) -> void:
	powerups_used += 1
	Missions.report(MissionDef.Kind.POWERUPS)
	Analytics.log_event(&"powerup_used", {"type": String(id), "source": String(source)})


## « Continuer » proposable ? (rewarded prête, pas encore utilisé)
func can_continue() -> bool:
	var cfg := AdsManager.config
	return game.is_over and not is_finalized and game.allows_continue() \
		and game.continues_used < cfg.continue_max_per_game \
		and AdsManager.is_rewarded_ready(AdsConfig.CONTINUE)


## Clôt la partie : pièces, XP, missions, analytics. Sans effet si la partie
## n'a pas commencé (aucun lâcher) ou si elle est déjà close.
func finalize(cause: StringName) -> Dictionary:
	if is_finalized:
		return summary
	is_finalized = true
	if drops == 0 and not game.is_over:
		summary = {}
		return summary
	var score := game.score
	var coins := 0
	var market_bonus := 0  # V2-2 : bonus du village, compris dans `coins`
	# Commandes : pas de pièces de score (anti-farm, 05 §3) ; étoiles nouvelles seulement.
	if game.is_order():
		pass
	elif not game.is_challenge() or Challenge.config.score_coins:
		coins = Wallet.economy.coins_for_score(score)
		market_bonus = int(round(coins * game.perks.coins_pct))
		coins = Wallet.earn(coins + market_bonus, &"game")
	var challenge := {}
	if game.is_challenge():
		challenge = Challenge.finish_attempt(score)
	Missions.report(MissionDef.Kind.GAMES)
	Missions.report(MissionDef.Kind.SCORE_SINGLE, score)
	var prog := Progression.add_game(score, merges)
	if not game.is_over:
		# Partie abandonnée (menu) : comptée et enregistrée ici.
		game.record_result()
	Achievements.on_game_end(score)
	# V2-4 : semaine en cours (parties classiques) puis sauvegarde en ligne.
	var week_best := game.mode == Game.MODE_CLASSIC and Leaderboards.record(score)
	CloudSave.autosync()
	AdsManager.notify_game_finished()
	Analytics.log_event(&"game_over", {"mode": String(game.mode), "score": score, "max_fruit": game.max_rank_reached + 1,
		"duration": int(duration), "cause": String(cause), "merges": merges,
		"continues": game.continues_used, "fevers": game.fever.count, "gold_coins": game.gold_coins,
		"season_fruits": game.season_fruits, "village_level": Village.core.total()})
	summary = {
		"score": score, "max_rank": game.max_rank_reached, "coins": coins,
		"xp": prog["xp"], "levels": prog["levels"], "level_coins": prog["coins"],
		"cause": cause, "duration": duration, "merges": merges, "combos": combos,
		"mode": game.mode, "gold_coins": game.gold_coins, "market_bonus": market_bonus,
		"fevers": game.fever.count, "start_best": game.start_best,
		"week_best": week_best and score <= game.start_best,
		"season": String(game.season.id) if game.season else "", "season_fruits": game.season_fruits,
	}
	if game.is_challenge():
		summary["challenge"] = challenge
	if order_run:
		order_run.set_score(score)
		var order_res := Orders.finish(game.order_index, order_run)
		summary["order"] = order_res
		summary["coins"] = int(order_res.get("coins", 0))
	finalized.emit(summary)
	return summary


## « Doubler les pièces » : appelé UNIQUEMENT depuis le callback rewarded.
func grant_double_coins() -> int:
	var extra: int = int(summary.get("coins", 0)) * (Wallet.economy.double_multiplier - 1)
	summary["coins_doubled"] = true
	return Wallet.earn(extra, &"double")
