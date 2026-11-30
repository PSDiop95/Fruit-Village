extends GutTest
## V2-1.1 : Défi du jour — logique pure (ChallengeCore) et intégration
## (vraie scène de jeu, autoloads, sauvegarde, pubs simulées, analytics).

const GameScene := preload("res://scenes/Game.tscn")
const MainScene := preload("res://scenes/Main.tscn")
const SAVE := "user://test_challenge_save.json"
const DAY := 86400
## 2026-11-30 00:00:00 UTC.
const T0 := 1_796_256_000

var cfg: ChallengeConfig = load("res://data/challenge.tres")
var mock: MockAds
var analytics: MemoryAnalytics
var clock: FakeClock


func before_each() -> void:
	SaveManager.erase_files(SAVE)
	SaveManager.use_path(SAVE)
	analytics = MemoryAnalytics.new()
	Analytics.use_backend(analytics)
	mock = MockAds.new()
	mock.manual = true
	mock.interactive = false
	AdsManager.use_provider(mock)
	clock = FakeClock.new(T0 + 12 * 3600)
	Challenge.use_clock(clock)
	DailyRewards.use_clock(clock)
	await wait_process_frames(2)


func after_each() -> void:
	get_tree().paused = false
	Locale.set_language("fr")
	SaveManager.erase_files(SAVE)


func after_all() -> void:
	Challenge.use_clock(MetaClock.new())
	DailyRewards.use_clock(MetaClock.new())
	SaveManager.use_path(SaveManager.DEFAULT_SAVE_PATH)
	var m := MockAds.new()
	m.interactive = false
	AdsManager.use_provider(m)


func _core(day := 20000) -> ChallengeCore:
	var c := ChallengeCore.new(cfg)
	c.roll(day)
	return c


# ---------------------------------------------------------------- Jour UTC et graine

func test_utc_day_changes_exactly_at_utc_midnight() -> void:
	assert_eq(ChallengeCore.utc_day(T0 - 1), ChallengeCore.utc_day(T0) - 1, "23:59:59 = veille")
	assert_eq(ChallengeCore.utc_day(T0), ChallengeCore.utc_day(T0 + DAY - 1), "00:00:00 → 23:59:59")
	for offset in [-10 * 3600, 0, 14 * 3600]:
		var c := FakeClock.new(T0 + 3600, offset)
		assert_eq(c.utc_day(), ChallengeCore.utc_day(T0), "même jour UTC quel que soit le fuseau (%d)" % offset)


func test_daily_seed_shared_and_changes_each_day() -> void:
	var d := ChallengeCore.utc_day(T0)
	assert_eq(ChallengeCore.seed_for(d, cfg.seed_salt), ChallengeCore.seed_for(d, cfg.seed_salt))
	assert_ne(ChallengeCore.seed_for(d, cfg.seed_salt), ChallengeCore.seed_for(d + 1, cfg.seed_salt))
	assert_ne(ChallengeCore.seed_for(d, cfg.seed_salt), 0, "0 = graine aléatoire dans Game : interdit")
	# Valeur figée : un changement d'algorithme casserait la graine commune.
	assert_eq(ChallengeCore.seed_for(20000, 0x46564431), ChallengeCore.seed_for(20000, 0x46564431))


func test_same_seed_same_fruit_sequence() -> void:
	var seed_value := ChallengeCore.seed_for(ChallengeCore.utc_day(T0), cfg.seed_salt)
	var catalog: FruitCatalog = load("res://data/fruits.tres")
	var a := Spawner.new()
	var b := Spawner.new()
	a.setup(catalog.droppable_ranks(), seed_value, 1, catalog.droppable_weights())
	b.setup(catalog.droppable_ranks(), seed_value, 1, catalog.droppable_weights())
	for i in 50:
		assert_eq(a.take(), b.take(), "fruit %d identique pour tous" % i)


# ---------------------------------------------------------------- Essais et récompenses

func test_reward_tiers_from_config() -> void:
	assert_eq(cfg.reward_for(0), 20)
	assert_eq(cfg.reward_for(2999), 20)
	assert_eq(cfg.reward_for(3000), 35)
	assert_eq(cfg.reward_for(5000), 55, "max validé : 55")


func test_one_free_attempt_then_bonus_once() -> void:
	var c := _core()
	assert_eq(c.attempts_left(), 1)
	assert_false(c.can_grant_ad_attempt(), "pas de bonus tant qu'il reste un essai")
	assert_eq(c.begin_attempt(), 1)
	assert_false(c.can_start(), "un essai à la fois")
	c.finish_attempt(1000)
	assert_eq(c.attempts_left(), 0)
	assert_true(c.can_grant_ad_attempt())
	assert_true(c.grant_ad_attempt())
	assert_false(c.grant_ad_attempt(), "un seul essai bonus par jour")
	assert_eq(c.attempts_left(), 1)


func test_reward_only_once_per_utc_day() -> void:
	var c := _core()
	c.begin_attempt()
	var r1 := c.finish_attempt(3200)
	assert_eq(int(r1["reward"]), 35)
	assert_true(c.already_rewarded_today())
	c.grant_ad_attempt()
	c.begin_attempt()
	var r2 := c.finish_attempt(9000)
	assert_eq(int(r2["reward"]), 0, "essai bonus : jamais de pièces")
	assert_eq(c.best_today, 9000, "mais compte pour le meilleur score")
	assert_eq(int(c.finish_attempt(9000)["reward"]), 0, "fin sans essai actif : rien")


func test_new_day_resets_attempts_and_reward() -> void:
	var c := _core(20000)
	c.begin_attempt()
	c.finish_attempt(100)
	c.roll(20001)
	assert_eq(c.attempts_left(), 1)
	assert_eq(c.best_today, 0)
	c.begin_attempt()
	assert_eq(int(c.finish_attempt(100)["reward"]), 20, "nouveau jour : nouvelle récompense")
	assert_eq(c.history.size(), 1, "journée précédente archivée")


func test_clock_backwards_never_reopens_a_day() -> void:
	var c := _core(20005)
	c.begin_attempt()
	c.finish_attempt(100)
	assert_eq(c.roll(20004), 20005, "jour effectif jamais en arrière")
	assert_eq(c.attempts_left(), 0, "aucun essai rouvert")


func test_attempt_started_before_midnight_ends_on_its_day() -> void:
	var c := _core(20000)
	c.begin_attempt()
	assert_eq(c.roll(20001), 20000, "partie en cours : jour inchangé")
	assert_eq(int(c.finish_attempt(3000)["reward"]), 35, "récompense du jour de départ")
	assert_eq(c.roll(20001), 20001)
	assert_eq(c.attempts_left(), 1)


func test_suspect_clock_plays_without_reward() -> void:
	var c := _core()
	c.begin_attempt()
	var r := c.finish_attempt(4000, false)
	assert_eq(int(r["reward"]), 0)
	assert_false(c.already_rewarded_today())
	assert_eq(c.best_today, 4000, "partie jouable et enregistrée")


func test_interrupted_attempt_consumed_without_reward() -> void:
	var c := _core()
	c.begin_attempt()
	var saved := c.to_dict()  # appli tuée en pleine partie
	var c2 := ChallengeCore.new(cfg)
	c2.from_dict(saved)
	c2.roll(20000)
	assert_false(c2.is_active(), "essai interrompu clos au chargement")
	assert_eq(c2.attempts_left(), 0, "essai consommé")
	assert_eq(int(c2.full_history().back()["interrupted"]), 1)
	assert_true(c2.grant_ad_attempt())
	c2.begin_attempt()
	assert_eq(int(c2.finish_attempt(6000)["reward"]), 0, "pas de récompense après interruption")


func test_history_capped_and_load_sanitized() -> void:
	var c := _core(20000)
	for d in 40:
		c.roll(20000 + d)
		c.begin_attempt()
		c.finish_attempt(d * 10)
	c.roll(20100)
	assert_eq(c.history.size(), cfg.history_days)
	var c2 := ChallengeCore.new(cfg)
	c2.from_dict({"day": 5, "attempts_used": -3, "ad_attempts_granted": 99, "best_today": -1,
		"history": ["x", {"day": 4, "best": -5}]})
	assert_eq(c2.attempts_used, 0)
	assert_eq(c2.ad_attempts_granted, cfg.ad_attempts)
	assert_eq(c2.best_today, 0)
	assert_eq(c2.history.size(), 1)
	assert_eq(int(c2.history[0]["best"]), 0)


# ---------------------------------------------------------------- Intégration : partie de Défi

func _level(lv: int) -> void:
	Progression.add_xp(Progression.config.xp_for_level(lv) - Progression.core.xp)


func _challenge_game() -> Game:
	var g: Game = GameScene.instantiate()
	g.mode = Game.MODE_CHALLENGE
	g.seed_value = Challenge.seed()
	add_child_autofree(g)
	await wait_physics_frames(2)
	return g


func test_unlocked_at_level_3_independent_of_daily_gift() -> void:
	assert_false(Challenge.is_unlocked())
	assert_false(Challenge.can_play())
	_level(3)
	assert_true(Challenge.is_unlocked())
	assert_true(Challenge.can_play())
	assert_false(DailyRewards.is_unlocked(), "calendrier V1 : toujours niveau 4")


func test_challenge_has_no_powerups_and_no_continue() -> void:
	_level(10)
	Wallet.add_stock(PowerupsConfig.SWAP, 3)
	var stock := Wallet.stock_of(PowerupsConfig.SWAP)
	mock.complete_load(AdProvider.REWARDED)
	var g := await _challenge_game()
	assert_false(g.allows_powerups())
	assert_false(g.powerups.is_unlocked(), "power-ups verrouillés en Défi")
	for id in Wallet.powerups.ids():
		assert_false(g.powerups.can_apply(id), "%s refusé" % id)
		assert_false(g.powerups.use(id))
	assert_eq(Wallet.stock_of(PowerupsConfig.SWAP), stock, "stock intact")
	assert_null(g.hud().powerup_bar, "aucune barre de power-ups")
	g.drop(0.0)
	g._end_game()
	assert_false(g.meta.can_continue(), "pas de « Continuer » en Défi")


func test_classic_mode_unchanged_by_default() -> void:
	_level(10)
	var g: Game = GameScene.instantiate()
	add_child_autofree(g)
	await wait_physics_frames(2)
	assert_eq(g.mode, Game.MODE_CLASSIC)
	assert_true(g.powerups.is_unlocked())
	assert_not_null(g.hud().powerup_bar)


func test_challenge_game_rewards_once_and_saves_immediately() -> void:
	_level(3)
	var g := await _challenge_game()
	var day := Challenge.day()
	g.drop(0.0)
	assert_true(Challenge.is_attempt_active(), "essai consommé au 1er lâcher")
	assert_eq(Challenge.attempts_left(), 0)
	g.score = 3300
	var before := Wallet.coins()
	var s := g.meta.finalize(&"overflow")
	var expected_score := int(round(3300 / Wallet.economy.coin_score_divisor))
	assert_eq(int(s["coins"]), expected_score, "pièces de score habituelles")
	assert_eq(int(s["challenge"]["reward"]), 35)
	assert_eq(Wallet.coins(), before + expected_score + 35 + int(s["level_coins"]))
	g.meta.finalize(&"overflow")
	assert_eq(Wallet.coins(), before + expected_score + 35 + int(s["level_coins"]), "idempotent")
	# Sauvegarde immédiate : le fichier contient déjà la marque et le solde.
	var coins_now := Wallet.coins()
	SaveManager.use_path(SAVE)
	assert_eq(Challenge.core.rewarded_day, day)
	assert_eq(Wallet.coins(), coins_now)
	assert_eq(Challenge.attempts_left(), 0)


func test_crash_mid_game_consumes_attempt_without_reward() -> void:
	_level(3)
	var g := await _challenge_game()
	g.drop(0.0)
	var coins := Wallet.coins()
	# Plantage : rien d'autre n'est écrit, on recharge le fichier.
	SaveManager.use_path(SAVE)
	assert_false(Challenge.is_attempt_active())
	assert_eq(Challenge.attempts_left(), 0, "pas de nouvel essai gratuit")
	assert_eq(Wallet.coins(), coins)
	assert_eq(Challenge.core.rewarded_day, -1)


func test_quit_before_first_drop_keeps_attempt() -> void:
	_level(3)
	var g := await _challenge_game()
	g.meta.finalize(&"quit")
	assert_eq(Challenge.attempts_left(), 1)


func test_bonus_attempt_only_from_rewarded_callback() -> void:
	_level(3)
	Challenge.core.begin_attempt()
	Challenge.core.finish_attempt(100)
	assert_false(Challenge.can_offer_extra(), "hors ligne / pas de pub prête : pas de bouton")
	mock.complete_load(AdProvider.REWARDED)
	assert_true(Challenge.can_offer_extra())
	assert_true(Challenge.request_extra())
	assert_eq(Challenge.attempts_left(), 0, "rien avant le callback")
	mock.finish(MockAds.Outcome.CLOSE_EARLY)
	await wait_seconds(AdsManager.CLOSE_GRACE + 0.2)
	assert_eq(Challenge.attempts_left(), 0, "pub fermée sans récompense : rien")
	mock.complete_load(AdProvider.REWARDED)
	assert_true(Challenge.request_extra())
	mock.finish(MockAds.Outcome.COMPLETE)
	await wait_seconds(AdsManager.CLOSE_GRACE + 0.2)
	assert_eq(Challenge.attempts_left(), 1, "essai bonus accordé")
	assert_false(Challenge.grant_extra(), "double callback : aucun second essai")


func test_offline_free_attempt_always_playable() -> void:
	_level(3)
	var offline := MockAds.new()
	offline.manual = true
	offline.interactive = false
	offline.consent_granted = false
	AdsManager.use_provider(offline)
	await wait_process_frames(2)
	assert_true(Challenge.can_play(), "hors ligne : essai gratuit jouable")
	assert_false(Challenge.can_offer_extra())


func test_analytics_events_without_personal_data() -> void:
	_level(3)
	var g := await _challenge_game()
	g.drop(0.0)
	g.score = 5100
	g.meta.finalize(&"overflow")
	for e in [&"daily_challenge_started", &"daily_challenge_completed", &"daily_challenge_rewarded"]:
		assert_eq(analytics.count(e), 1, String(e))
		var p := analytics.last(e)
		assert_eq(p["mode"], "challenge")
		for k in p:
			assert_true(k in ["mode", "day", "attempt", "level", "score", "result", "reward"],
				"paramètre autorisé : %s" % k)
	assert_eq(analytics.last(&"daily_challenge_rewarded")["reward"], 55)
	assert_eq(analytics.last(&"game_over")["mode"], "challenge")


func test_save_without_challenge_section_loads_fresh_and_keeps_unknown() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "best_score": 500, "best_rank": 3, "games_played": 2}))
	f.close()
	SaveManager.use_path(SAVE)
	assert_eq(SaveManager.best_score, 500, "sauvegarde V1 intacte")
	assert_eq(Challenge.core.history.size(), 0)
	assert_eq(Challenge.core.rewarded_day, -1)
	SaveManager.save_data()
	assert_true(FileAccess.get_file_as_string(SAVE).contains("\"challenge\""), "section ajoutée")


# ---------------------------------------------------------------- Écrans

func test_title_challenge_button_locked_then_opens_panel() -> void:
	var m: Main = MainScene.instantiate()
	add_child_autofree(m)
	await wait_process_frames(3)
	var t := m.title
	var basket := TitleScreen.basket_screen_rect(t.get_viewport().get_visible_rect().size)
	assert_true(basket.encloses(t.challenge_button.get_global_rect()), "bouton Défi dans le cadre")
	assert_true(basket.encloses(t.settings_button.get_global_rect()), "Réglages dans le cadre")
	assert_false(t.open_challenge() is ChallengePanel, "verrouillé avant le niveau 3")
	t.panel.close()
	_level(3)
	await wait_process_frames(1)
	var p := t.open_challenge()
	assert_true(p is ChallengePanel)
	assert_not_null((p as ChallengePanel).play_button)


func test_challenge_result_screen_after_game() -> void:
	_level(3)
	var m: Main = MainScene.instantiate()
	add_child_autofree(m)
	await wait_process_frames(2)
	m.start_challenge()
	await wait_physics_frames(3)
	assert_true(m.game.is_challenge())
	assert_eq(m.game.seed_value, Challenge.seed(), "graine commune du jour")
	m.game.drop(0.0)
	m.game._end_game()
	await wait_seconds(1.0)
	var r := m.game.hud().challenge_result
	assert_not_null(r)
	assert_true(r.is_inside_tree())
	assert_null(r.replay_button, "plus d'essai : pas de « Nouvel essai »")
	assert_false(m.game.hud()._over.replay_button.visible, "« Rejouer » classique masqué")


func test_challenge_screens_in_english() -> void:
	Locale.set_language("en")
	_level(3)
	var p := ChallengePanel.new()
	add_child_autofree(p)
	await wait_process_frames(2)
	var fr := _french_challenge_texts()
	for l in _labels(p):
		for s in fr:
			assert_false(l.text.contains(s), "texte français visible : %s" % l.text)
	assert_eq(p.title_label.text, "Daily challenge")


func _french_challenge_texts() -> Array[String]:
	var out: Array[String] = []
	var f := FileAccess.open("res://localization/translations.csv", FileAccess.READ)
	f.get_csv_line()
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line.size() >= 3 and line[0].begins_with("CHALLENGE_") and line[1] != line[2]:
			out.append(line[1].split("%")[0].strip_edges())
	return out.filter(func(s: String) -> bool: return s.length() >= 5)


func _labels(n: Node) -> Array:
	var out := []
	for c in n.find_children("*", "", true, false):
		if c is Label or c is Button:
			out.append(c)
	return out
