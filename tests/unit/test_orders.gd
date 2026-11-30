extends GutTest
## V2-1.2 : Commandes du marché — logique pure (OrderRun, OrdersCore,
## catalogue) et intégration (vraie scène, autoloads, sauvegarde, analytics).

const GameScene := preload("res://scenes/Game.tscn")
const MainScene := preload("res://scenes/Main.tscn")
const SAVE := "user://test_orders_save.json"
const K := MissionDef.Kind

var cfg: OrdersConfig = load("res://data/orders.tres")
var analytics: MemoryAnalytics


func before_each() -> void:
	SaveManager.erase_files(SAVE)
	SaveManager.use_path(SAVE)
	analytics = MemoryAnalytics.new()
	Analytics.use_backend(analytics)
	var m := MockAds.new()
	m.manual = true
	m.interactive = false
	AdsManager.use_provider(m)
	await wait_process_frames(2)


func after_each() -> void:
	get_tree().paused = false
	Locale.set_language("fr")
	SaveManager.erase_files(SAVE)


func after_all() -> void:
	SaveManager.use_path(SaveManager.DEFAULT_SAVE_PATH)


func _order(kinds: Array, targets: Array, ranks: Array, drops := 10) -> OrderDef:
	var o := OrderDef.new()
	o.id = &"t"
	o.max_drops = drops
	o.objective_kinds = PackedInt32Array(kinds)
	o.objective_targets = PackedInt32Array(targets)
	o.objective_ranks = PackedInt32Array(ranks)
	o.star2_score = 1000
	o.star3_score = 2000
	return o


# ---------------------------------------------------------------- Catalogue

func test_catalog_has_20_stable_unique_orders_with_progressive_tiers() -> void:
	assert_eq(cfg.orders.size(), 20)
	var ids := {}
	var prev_tier := 1
	for o in cfg.orders:
		assert_false(ids.has(o.id), "id unique %s" % o.id)
		ids[o.id] = true
		assert_gt(o.objective_count(), 0, "%s : au moins un objectif" % o.id)
		assert_eq(o.objective_ranks.size(), o.objective_kinds.size(), "%s : listes alignées" % o.id)
		assert_gt(o.max_drops, 0, "%s : partie bornée" % o.id)
		assert_lt(o.star2_score, o.star3_score, "%s : seuils croissants" % o.id)
		assert_true(o.tier >= prev_tier, "difficulté progressive")
		prev_tier = o.tier
		for i in o.objective_count():
			if o.objective_kinds[i] == K.CREATE_RANK:
				assert_between(o.rank_of(i), 5, 10, "%s : fruit non lâchable" % o.id)


func test_validated_star_coins_total_1050() -> void:
	var total := 0
	for o in cfg.orders:
		total += 3 * cfg.coins_per_star(o.tier)
	assert_eq(total, 1050, "barème validé (05 §3)")


# ---------------------------------------------------------------- OrderRun : objectifs, étoiles

func test_run_counts_objectives_from_game_events() -> void:
	var run := OrderRun.new(_order([K.CREATE_RANK, K.COMBOS], [2, 1], [5, -1]))
	run.on_event(K.CREATE_RANK, 1, 4)
	run.on_event(K.CREATE_RANK, 1, 5)
	assert_false(run.objectives_met(), "mauvais rang ignoré")
	run.on_event(K.CREATE_RANK, 1, 5)
	assert_false(run.objectives_met())
	run.on_event(K.COMBOS)
	assert_true(run.objectives_met())


func test_stars_from_objectives_and_score() -> void:
	var run := OrderRun.new(_order([K.MERGES], [3], [-1]))
	run.set_score(5000)
	assert_eq(run.stars(), 0, "objectifs non remplis : échec, même avec un gros score")
	for i in 3:
		run.on_event(K.MERGES)
	run.set_score(500)
	assert_eq(run.stars(), 1)
	run.set_score(1000)
	assert_eq(run.stars(), 2)
	run.set_score(2000)
	assert_eq(run.stars(), 3)


func test_score_objective_and_danger_constraint() -> void:
	var o := _order([K.SCORE_SINGLE], [1500], [-1])
	o.no_danger = true
	var run := OrderRun.new(o)
	run.set_score(1600)
	assert_true(run.objectives_met())
	run.on_danger()
	assert_true(run.failed_constraint())
	assert_eq(run.stars(), 0, "alerte de ligne interdite : échec")


func test_drop_limit() -> void:
	var run := OrderRun.new(_order([K.MERGES], [1], [-1], 2))
	assert_true(run.can_drop())
	run.on_drop()
	run.on_drop()
	assert_false(run.can_drop())
	assert_eq(run.drops_left(), 0)


# ---------------------------------------------------------------- OrdersCore : déblocage, récompenses

func test_sequential_unlock() -> void:
	var c := OrdersCore.new(cfg)
	assert_true(c.is_unlocked(0))
	assert_false(c.is_unlocked(1))
	assert_eq(int(c.record(1, 3, 9999)["coins"]), 0, "commande verrouillée : rien")
	c.record(0, 0, 100)
	assert_false(c.is_unlocked(1), "échec : pas de déblocage")
	c.record(0, 1, 100)
	assert_true(c.is_unlocked(1))
	assert_eq(c.next_index(), 1)


func test_rewards_only_for_new_stars() -> void:
	var c := OrdersCore.new(cfg)
	var r1 := c.record(0, 2, 1500)
	assert_eq(int(r1["coins"]), 20, "palier 1 : 10 / étoile")
	assert_true(r1["first_clear"])
	assert_eq(int(c.record(0, 2, 1600)["coins"]), 0, "mêmes étoiles : rien")
	assert_eq(int(c.record(0, 1, 100)["coins"]), 0, "moins bien : rien, étoiles gardées")
	assert_eq(c.stars_of(&"c01"), 2)
	assert_eq(int(c.record(0, 3, 2000)["coins"]), 10, "1 étoile nouvelle")
	assert_eq(c.total_stars(), 3)


func test_core_save_roundtrip_keeps_unknown_ids() -> void:
	var c := OrdersCore.new(cfg)
	c.record(0, 3, 2000)
	var d := c.to_dict()
	d["stars"]["retired_order"] = 2
	d["stars"]["c02"] = 99
	var c2 := OrdersCore.new(cfg)
	c2.from_dict(d)
	assert_eq(c2.stars_of(&"c01"), 3)
	assert_eq(c2.stars_of(&"c02"), 3, "valeur bornée")
	assert_eq(c2.to_dict()["stars"]["retired_order"], 2, "id inconnu conservé")


# ---------------------------------------------------------------- Intégration

func _level(lv: int) -> void:
	Progression.add_xp(Progression.config.xp_for_level(lv) - Progression.core.xp)


func _order_game(index: int) -> Game:
	var g: Game = GameScene.instantiate()
	g.mode = Game.MODE_ORDER
	g.order = Orders.get_def(index)
	g.order_index = index
	g.seed_value = 777
	add_child_autofree(g)
	await wait_physics_frames(2)
	return g


func test_unlocked_at_level_2() -> void:
	assert_false(Orders.is_unlocked())
	_level(2)
	assert_true(Orders.is_unlocked())
	assert_true(Orders.can_play(0))
	assert_false(Orders.can_play(1))


func test_order_game_respects_drop_limit_and_constraints() -> void:
	_level(5)
	var g := await _order_game(7)  # c08 : sans power-up
	assert_true(g.order.no_powerups)
	assert_false(g.powerups.is_unlocked())
	assert_null(g.hud().powerup_bar)
	assert_false(g.allows_continue())
	for i in g.order.max_drops:
		g._cooldown = 0.0
		assert_not_null(g.drop(0.0), "lâcher %d" % i)
	g._cooldown = 0.0
	assert_null(g.drop(0.0), "limite de lâchers")


func test_order_ends_after_last_drop_and_rewards_stars_once() -> void:
	_level(5)
	var g := await _order_game(0)  # c01 : 2 Goyaves
	g.drop(0.0)
	g.meta.order_run.on_event(K.CREATE_RANK, 2, 5)
	g.score = 1900
	g.meta.order_run.drops = g.order.max_drops
	var before := Wallet.coins()
	await wait_seconds(Orders.config.settle_seconds + 0.5)
	assert_true(g.is_over, "fin automatique après le dernier lâcher")
	var s := g.meta.summary
	assert_eq(int(s["order"]["stars"]), 3)
	assert_eq(int(s["order"]["coins"]), 30)
	assert_eq(Wallet.coins(), before + 30 + int(s["level_coins"]), "aucune pièce de score")
	g.meta.finalize(&"overflow")
	assert_eq(Wallet.coins(), before + 30 + int(s["level_coins"]), "clôture idempotente")
	assert_not_null(g.hud().order_result)
	assert_not_null(g.hud().order_result.next_button, "commande suivante débloquée")
	SaveManager.use_path(SAVE)
	assert_eq(Orders.core.stars_of(&"c01"), 3, "sauvegardé immédiatement")
	assert_true(Orders.can_play(1))


func test_failed_order_and_analytics() -> void:
	_level(5)
	var g := await _order_game(0)
	g.drop(0.0)
	g._end_game()
	await wait_process_frames(2)
	assert_eq(int(g.meta.summary["order"]["stars"]), 0)
	assert_eq(analytics.count(&"market_order_started"), 1)
	assert_eq(analytics.count(&"market_order_failed"), 1)
	assert_eq(analytics.count(&"market_order_completed"), 0)
	var p := analytics.last(&"market_order_failed")
	assert_eq(p["mode"], "order")
	assert_eq(p["order_id"], "c01")
	assert_eq(p["result"], "objectives")
	assert_false(Orders.can_play(1))


func test_classic_mode_has_no_drop_limit() -> void:
	var g: Game = GameScene.instantiate()
	add_child_autofree(g)
	await wait_physics_frames(2)
	assert_null(g.meta.order_run)
	assert_true(g.meta.can_drop())
	assert_true(g.allows_continue(), "« Continuer » du jeu classique intact")


func test_title_orders_button_and_panel() -> void:
	var m: Main = MainScene.instantiate()
	add_child_autofree(m)
	await wait_process_frames(3)
	var t := m.title
	var basket := TitleScreen.basket_screen_rect(t.get_viewport().get_visible_rect().size)
	for b in [t.orders_button, t.challenge_button, t.settings_button]:
		assert_true(basket.encloses(b.get_global_rect()), "%s dans le cadre" % b.text)
	assert_false(t.open_orders() is OrdersPanel, "verrouillé avant le niveau 2")
	t.panel.close()
	_level(2)
	var p := t.open_orders() as OrdersPanel
	assert_not_null(p)
	await wait_process_frames(1)
	assert_eq(p.rows.size(), 20)
	assert_false(p.rows[0].disabled)
	assert_true(p.rows[1].disabled)


func test_orders_screens_in_english() -> void:
	Locale.set_language("en")
	_level(2)
	var p := OrdersPanel.new()
	add_child_autofree(p)
	await wait_process_frames(2)
	assert_eq(p.title_label.text, "Market orders")
	assert_true(p.rows[0].text.begins_with("Order 1"))
	assert_true(p.rows[0].text.contains("Make 2"), p.rows[0].text)
	assert_false(p.rows[0].text.contains("lâchers"))
	assert_false(p.rows[0].text.contains("Atteins"))
