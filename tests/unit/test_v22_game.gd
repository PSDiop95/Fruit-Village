extends GutTest
## V2-2 en vraie partie : Fièvre, fruits magiques, Rush, bonus du village,
## écran Mon Village, menu, rappels.

const MainScene := preload("res://scenes/Main.tscn")
const SAVE := "user://test_v22_game_save.json"


func before_each() -> void:
	SaveManager.erase_files(SAVE)
	SaveManager.use_path(SAVE)
	var m := MockAds.new()
	m.manual = true
	m.interactive = false
	AdsManager.use_provider(m)


func after_each() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	SaveManager.erase_files(SAVE)


func after_all() -> void:
	SaveManager.use_path(SaveManager.DEFAULT_SAVE_PATH)


func _game(mode: StringName = Game.MODE_CLASSIC, games: int = 5) -> Game:
	SaveManager.games_played = games
	var g := Game.new()
	g.mode = mode
	g.seed_value = 7
	g.juice_enabled = false
	add_child_autofree(g)
	await wait_physics_frames(2)
	return g


func _merge_pair(g: Game, rank: int, x: float = 0.0) -> Array[Fruit]:
	var r := g.catalog.get_def(rank).radius
	var a := g.spawn_fruit(rank, Vector3(x - r * 0.6, 2.0, 0))
	var b := g.spawn_fruit(rank, Vector3(x + r * 0.6, 2.0, 0))
	return [a, b]


# ---------------------------------------------------------------- Fièvre

func test_fever_starts_from_merges_and_doubles_points() -> void:
	var g := await _game()
	watch_signals(g)
	g.fever.charge = g.fever.goal() - 0.5
	_merge_pair(g, 2)
	await wait_physics_frames(20)
	assert_signal_emit_count(g, "fever_started", 1)
	assert_eq(g.score, g.catalog.merge_points(2), "la fusion qui déclenche n'est pas doublée")
	assert_true(g.fever.is_active())
	var before := g.score
	g.combo.reset()
	_merge_pair(g, 1, 2.0)
	await wait_physics_frames(20)
	assert_eq(g.score - before, g.catalog.merge_points(1) * 2, "points doublés pendant la Fièvre")
	g.fever.time_left = 0.05
	await wait_physics_frames(10)
	assert_signal_emit_count(g, "fever_ended", 1)
	assert_false(g.fever.is_active())


func test_fever_shortens_cooldown_and_keeps_combo() -> void:
	var g := await _game()
	g.fever.time_left = 5.0
	g.combo.register(g._time)
	var n := g.combo.register(g._time)
	assert_eq(n, 2)
	g.drop(0.0)
	assert_almost_eq(g._cooldown, g.fever_config.drop_cooldown, 0.001)
	assert_eq(g.combo.register(g._time), 3, "le lâcher ne casse pas le combo")
	assert_eq(g.fever.combo(8), g.fever_config.combo_cap, "combo plafonné pendant la Fièvre")
	g.fever.stop()
	assert_eq(g.fever.combo(8), 8)


# ---------------------------------------------------------------- Fruits magiques

func test_first_game_has_no_specials() -> void:
	var g := await _game(Game.MODE_CLASSIC, 0)
	assert_false(g.specials.enabled)
	assert_not_null(g.hud().tutorial, "tutoriel de la première partie")


func test_joker_merges_with_any_fruit_and_keeps_queue() -> void:
	var g := await _game()
	var announced := g.spawner.current()
	g.specials.piece = SpecialsCore.JOKER
	g._refresh_preview()
	var target := g.spawn_fruit(4, Vector3(0, g.catalog.get_def(4).radius, 0))
	await wait_physics_frames(5)
	var j := g.drop(0.0)
	assert_eq(j.kind, SpecialsCore.JOKER)
	assert_eq(g.spawner.current(), announced, "la file des fruits n'a pas bougé")
	assert_eq(g.max_rank_reached, 0)
	await wait_seconds(1.6)
	assert_false(is_instance_valid(target))
	assert_eq(g.fruits().size(), 1)
	assert_eq(g.fruits()[0].rank, 5, "carambole + rang 4 = rang 5")


func test_two_jokers_never_merge_and_bomb_never_merges() -> void:
	var g := await _game()
	var a := g.spawn_fruit(0, Vector3(-2, 1, 0), SpecialsCore.JOKER)
	var b := g.spawn_fruit(0, Vector3(2, 1, 0), SpecialsCore.JOKER)
	var c := g.spawn_fruit(0, Vector3(0, 3, 0), SpecialsCore.BOMB)
	var n := g.spawn_fruit(0, Vector3(0, 5, 0))
	assert_false(a.can_merge_with(b))
	assert_false(c.can_merge_with(n))
	assert_false(n.can_merge_with(c))
	assert_false(a.can_merge_with(c))
	assert_true(a.can_merge_with(n))
	assert_true(n.can_merge_with(a))


func test_bomb_removes_small_fruits_and_spares_big_ones() -> void:
	var g := await _game()
	watch_signals(g)
	var small := g.spawn_fruit(1, Vector3(-0.9, 0.5, 0))
	var big := g.spawn_fruit(7, Vector3(1.6, g.catalog.get_def(7).radius, 0))
	var far := g.spawn_fruit(1, Vector3(-3.0, 0.5, 0)) if g.config.basket_inner_width > 6.6 else null
	g.spawn_fruit(0, Vector3(0, 0.6, 0), SpecialsCore.BOMB)
	await wait_seconds(1.2)
	assert_signal_emit_count(g, "exploded", 1)
	assert_false(is_instance_valid(small), "petit fruit soufflé")
	assert_true(is_instance_valid(big), "gros fruit épargné")
	if far:
		assert_true(is_instance_valid(far), "hors de portée")
	assert_eq(g.score, g.catalog.merge_points(1), "points du fruit soufflé")


func test_gold_fruit_pays_on_merge() -> void:
	var g := await _game()
	var before := Wallet.coins()
	var pair := _merge_pair(g, 2)
	pair[0].set_gold(true)
	await wait_physics_frames(20)
	var expected := g.specials.gold_coins(3, 1)
	assert_gt(expected, 0)
	assert_eq(Wallet.coins() - before, expected)
	assert_eq(g.gold_coins, expected)


func test_powerups_blocked_while_holding_special() -> void:
	var g := await _game()
	g.specials.piece = SpecialsCore.JOKER
	var cur := g.spawner.current()
	g.swap_current()
	assert_eq(g.spawner.current(), cur)
	assert_false(g.grow_current(5))


# ---------------------------------------------------------------- Modes

func test_challenge_and_orders_stay_unchanged() -> void:
	Village.core.levels = {&"marche": 5, &"sabar": 5, &"verger": 5}
	var g := await _game(Game.MODE_CHALLENGE)
	assert_false(g.specials.enabled)
	assert_eq(g.perks.gold_chance, 0.0)
	g.fever.charge = g.fever.goal() - 0.1
	_merge_pair(g, 2)
	await wait_physics_frames(20)
	assert_false(g.fever.is_active(), "pas de Fièvre dans le Défi")
	assert_null(g.hud().fever_gauge)


func test_rush_clock_ends_game_and_keeps_classic_record() -> void:
	SaveManager.best_score = 5000
	var g := await _game(Game.MODE_RUSH)
	watch_signals(g)
	assert_false(g.allows_powerups())
	assert_false(g.allows_continue())
	var full := g.rush.time_left
	await wait_physics_frames(10)
	assert_eq(g.rush.time_left, full, "le chrono attend le premier lâcher")
	g.drop(0.0)
	g.score = 640
	g.rush.time_left = 0.05
	await wait_physics_frames(10)
	assert_true(g.is_over)
	assert_signal_emit_count(g, "game_over", 1)
	assert_eq(Rush.best, 640)
	assert_eq(SaveManager.best_score, 5000, "record classique intact")
	assert_eq(g.meta.summary.get("mode"), Game.MODE_RUSH)


func test_village_coin_bonus_is_paid_at_the_end() -> void:
	Village.core.levels = {&"marche": 5}
	var g := await _game()
	g.drop(0.0)
	g.score = 3000
	var s := g.meta.finalize(&"quit")
	var base := Wallet.economy.coins_for_score(3000)
	assert_eq(int(s["market_bonus"]), roundi(base * 0.3))
	assert_eq(int(s["coins"]), base + roundi(base * 0.3))


# ---------------------------------------------------------------- Écrans

func test_village_screen_build_flow() -> void:
	var m: Main = MainScene.instantiate()
	add_child_autofree(m)
	await wait_process_frames(3)
	Wallet.earn(100, &"test")
	assert_true(m.title._badges[ProgressionCore.VILLAGE].visible, "pastille : on peut construire")
	m.show_village()
	await wait_process_frames(3)
	assert_null(m.title)
	var v := m.village
	assert_true(v.scene.buildings[&"marche"].visible)
	assert_false(v.scene.buildings[&"sabar"].visible, "parcelle encore fermée")
	v.select(&"marche")
	v.build_button.pressed.emit()
	assert_eq(Village.core.level(&"marche"), 1)
	assert_eq(Wallet.coins(), 80)
	assert_eq(v.scene.buildings[&"marche"].mesh, VillageModels.mesh("marche_1"))
	v.back_button.pressed.emit()
	assert_eq(v.selected, &"", "retour : ferme d'abord la fiche")
	v.back_button.pressed.emit()
	await wait_seconds(0.5)
	assert_not_null(m.title, "retour au menu")
	assert_null(m.village)


func test_village_screen_collects_chest() -> void:
	Village.core.levels = {&"marche": 2}
	Village.core.chest = 12.0
	var v := VillageScreen.new()
	add_child_autofree(v)
	await wait_process_frames(2)
	var before := Wallet.coins()
	v.collect_button.pressed.emit()
	assert_eq(Wallet.coins() - before, 12)
	assert_true(v.collect_button.disabled)


func test_every_village_model_exists() -> void:
	for b in Village.config.buildings:
		for lv in range(1, b.max_level() + 1):
			assert_not_null(VillageModels.mesh(VillageModels.building_id(b.id, lv)), "%s %d" % [b.id, lv])
	for s in Village.config.baobab_stages.size() + 1:
		assert_not_null(VillageModels.mesh("baobab_%d_trunk" % s))
		assert_not_null(VillageModels.mesh("baobab_%d_crown" % s))
	for id in [&"carambole", &"piment"]:
		assert_not_null(FruitModels.get_model(id))


func test_rush_button_locked_then_opens_panel() -> void:
	var m: Main = MainScene.instantiate()
	add_child_autofree(m)
	await wait_process_frames(3)
	m._on_rush_pressed()
	assert_null(m.game, "verrouillé : rien ne démarre")
	Progression.add_xp(Progression.config.xp_for_level(4))
	m.title.open_entry(ProgressionCore.RUSH)
	assert_true(m.title.panel is RushPanel)
	m.start_rush()
	await wait_process_frames(2)
	assert_true(m.game.is_rush())
	assert_not_null(m.game.hud().rush_timer)


# ---------------------------------------------------------------- Rappels

class ChestClock extends MetaClock:
	var t: int = 0
	func now() -> int: return t
	func utc_offset() -> int: return 0


func test_chest_reminder_respects_quiet_hours_and_daily_cap() -> void:
	var c := ChestClock.new()
	c.t = 20000 * 86400 + 10 * 3600  # 10 h
	var none: Array[Dictionary] = []
	assert_true(NotificationPlanner.plan_chest(c, Village.config, -1, none, 2).is_empty())
	assert_eq(NotificationPlanner.plan_chest(c, Village.config, 60, none, 2)["delay"], 2 * 3600, "au plus tôt dans 2 h")
	assert_eq(NotificationPlanner.plan_chest(c, Village.config, 5 * 3600, none, 2)["delay"], 5 * 3600)
	c.t = 20000 * 86400 + 21 * 3600  # 21 h : plein à 1 h du matin
	assert_eq(NotificationPlanner.plan_chest(c, Village.config, 4 * 3600, none, 2)["delay"], 12 * 3600, "9 h le lendemain")
	c.t = 20000 * 86400 + 10 * 3600
	var busy: Array[Dictionary] = [{"id": 1, "delay": 3600}, {"id": 2, "delay": 7200}]
	assert_eq(NotificationPlanner.plan_chest(c, Village.config, 3 * 3600, busy, 2)["delay"], 23 * 3600,
		"jour déjà plein : lendemain 9 h")


## Double appui sur « Retour » : un seul menu, l'ancien décor 3D est libéré
## (sinon il restait en mémoire jusqu'à la fermeture du jeu).
func test_double_return_never_leaves_a_second_title() -> void:
	var m: Main = MainScene.instantiate()
	add_child_autofree(m)
	await wait_physics_frames(3)
	m.show_village()
	m._leave_village(m.show_title)
	m._leave_village(m.show_title)
	assert_true(m.curtain.blocks_input(), "aucun appui pendant que le rideau se ferme")
	await wait_seconds(0.5)
	await wait_physics_frames(3)
	var titles := m.get_children().filter(func(c: Node) -> bool: return c is TitleScreen)
	var stages := m.get_children().filter(func(c: Node) -> bool: return c is TitleStage)
	assert_eq([titles.size(), stages.size()], [1, 1])
	assert_false(m.curtain.blocks_input(), "menu de nouveau utilisable")
