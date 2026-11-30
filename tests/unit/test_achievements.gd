extends GutTest
## V2-1.3 : Succès — catalogue, logique pure (AchievementsCore) et
## intégration (statistiques des systèmes existants, rétroactif V1,
## réclamation unique, sauvegarde, analytics, écrans FR/EN).

const GameScene := preload("res://scenes/Game.tscn")
const MainScene := preload("res://scenes/Main.tscn")
const SAVE := "user://test_achievements_save.json"
const CSV := "res://localization/translations.csv"

var cfg: AchievementsConfig = load("res://data/achievements.tres")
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


# ---------------------------------------------------------------- Catalogue

func test_catalog_30_achievements_7_categories_validated_rewards() -> void:
	assert_eq(cfg.achievements.size(), 30)
	var ids := {}
	var cats := {}
	var total := 0
	var known: Array[StringName] = [&"merges", &"total_score", &"best_combo", &"baobabs", &"best_streak",
		&"best_score", &"best_rank", &"games", &"level", &"album", &"challenges", &"challenge_best",
		&"orders_done", &"stars", &"stamps"]
	for a in cfg.achievements:
		assert_false(ids.has(a.id), "id unique %s" % a.id)
		ids[a.id] = true
		cats[a.category] = true
		total += a.reward
		assert_true(a.category in AchievementsConfig.CATEGORIES, "%s : catégorie connue" % a.id)
		assert_true(a.stat in known, "%s : statistique suivie" % a.id)
		assert_gt(a.target, 0)
	assert_eq(cats.size(), 7, "7 catégories couvertes")
	assert_eq(total, 1860, "barème validé (05 §4)")


func test_every_achievement_has_fr_en_texts() -> void:
	var rows := {}
	var f := FileAccess.open(CSV, FileAccess.READ)
	f.get_csv_line()
	while not f.eof_reached():
		var l := f.get_csv_line()
		if l.size() >= 3:
			rows[l[0]] = l
	for a in cfg.achievements:
		for k in [a.name_key(), a.desc_key()]:
			assert_true(rows.has(k), "clé %s" % k)
			if rows.has(k):
				assert_ne(rows[k][1], "", "%s FR" % k)
				assert_ne(rows[k][2], "", "%s EN" % k)
				assert_eq(rows[k][1].count("%d"), rows[k][2].count("%d"), "%s : formats identiques" % k)
	for c in AchievementsConfig.CATEGORIES:
		assert_true(rows.has("ACH_CAT_%s" % String(c).to_upper()))


# ---------------------------------------------------------------- Logique pure

func test_unlock_with_date_and_single_claim() -> void:
	var c := AchievementsCore.new(cfg)
	assert_eq(c.evaluate({}, 1000).size(), 0)
	c.add(&"merges", 1)
	var fresh := c.evaluate({}, 1234)
	assert_eq(fresh.size(), 1)
	assert_eq(fresh[0].id, &"merge_1")
	assert_eq(int(c.unlocked["merge_1"]), 1234, "date de déblocage")
	assert_eq(c.evaluate({}, 2000).size(), 0, "jamais débloqué deux fois")
	assert_eq(c.claim(&"merge_1"), 20)
	assert_eq(c.claim(&"merge_1"), 0, "récompense versée une seule fois")
	assert_eq(c.claim(&"merge_1000"), 0, "non débloqué : rien")


func test_progress_and_external_stats() -> void:
	var c := AchievementsCore.new(cfg)
	var a := cfg.get_def(&"score_5000")
	assert_eq(c.progress(a, {&"best_score": 3100}), 3100)
	assert_eq(c.progress(a, {&"best_score": 9000}), 5000, "plafonné à l'objectif")
	c.raise_to(&"best_combo", 5)
	c.raise_to(&"best_combo", 3)
	assert_eq(c.value_of(&"best_combo", {}), 5, "maximum conservé")


func test_save_roundtrip_sanitized_and_unknown_kept() -> void:
	var c := AchievementsCore.new(cfg)
	c.add(&"merges", 1)
	c.evaluate({}, 10)
	c.claim(&"merge_1")
	var d := c.to_dict()
	d["unlocked"]["future_achievement"] = 99
	d["counters"]["merges"] = -5
	d["claimed"].append("never_unlocked")
	var c2 := AchievementsCore.new(cfg)
	c2.from_dict(d)
	assert_true(c2.is_claimed(&"merge_1"))
	assert_eq(c2.claim(&"merge_1"), 0, "réclamation conservée après rechargement")
	assert_true(c2.unlocked.has("future_achievement"), "id inconnu conservé")
	assert_false(c2.is_claimed(&"never_unlocked"), "réclamé sans déblocage : ignoré")
	assert_eq(int(c2.counters["merges"]), 0)


# ---------------------------------------------------------------- Intégration

func test_retroactive_unlock_from_v1_save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "best_score": 5200, "best_rank": 8, "games_played": 60}))
	f.close()
	SaveManager.use_path(SAVE)
	await wait_process_frames(2)
	for id in [&"score_2500", &"score_5000", &"reach_mango", &"reach_pineapple", &"games_50", &"album_6"]:
		assert_true(Achievements.core.is_unlocked(id), "rétroactif : %s" % id)
	assert_false(Achievements.core.is_unlocked(&"score_8000"))
	assert_false(Achievements.core.is_unlocked(&"reach_coconut"))
	assert_eq(SaveManager.best_score, 5200, "données V1 intactes")
	assert_gt(analytics.count(&"achievement_unlocked"), 0)
	assert_eq(analytics.last(&"achievement_unlocked").keys().size(), 3, "achievement_id, category, reward")


func test_game_events_feed_counters_and_claim_saves_immediately() -> void:
	var g: Game = GameScene.instantiate()
	g.seed_value = 99
	add_child_autofree(g)
	await wait_physics_frames(2)
	g.merged.emit(1, Vector3.ZERO, 3, 4)
	g.merged.emit(-1, Vector3.ZERO, 500, 1)
	g.drop(0.0)
	g.score = 1500
	g.meta.finalize(&"overflow")
	assert_eq(int(Achievements.core.counters["merges"]), 2)
	assert_eq(int(Achievements.core.counters["best_combo"]), 4)
	assert_eq(int(Achievements.core.counters["baobabs"]), 1)
	assert_true(Achievements.core.is_unlocked(&"baobab_1"))
	assert_true(Achievements.core.is_unlocked(&"combo_4"))
	var before := Wallet.coins()
	assert_eq(Achievements.claim(&"baobab_1"), 150)
	assert_eq(Achievements.claim(&"baobab_1"), 0)
	assert_eq(Wallet.coins(), before + 150)
	SaveManager.use_path(SAVE)  # rechargement du fichier écrit à la réclamation
	assert_true(Achievements.core.is_claimed(&"baobab_1"))
	assert_eq(Wallet.coins(), before + 150, "solde et registre écrits ensemble")
	assert_eq(Achievements.claim(&"baobab_1"), 0, "aucun doublon après rechargement")


func test_orders_and_challenge_feed_achievements() -> void:
	Progression.add_xp(Progression.config.xp_for_level(3))
	Orders.core.record(0, 3, 2000)
	Orders.changed.emit()
	assert_true(Achievements.core.is_unlocked(&"order_1"))
	Challenge.core.roll(Challenge.clock.utc_day())
	Challenge.core.begin_attempt()
	Challenge.core.finish_attempt(5100)
	Challenge.changed.emit()
	assert_true(Achievements.core.is_unlocked(&"challenge_1"))
	assert_true(Achievements.core.is_unlocked(&"challenge_5000"))


func test_title_button_badge_and_panel() -> void:
	var m: Main = MainScene.instantiate()
	add_child_autofree(m)
	await wait_process_frames(3)
	var t := m.title
	var basket := TitleScreen.basket_screen_rect(t.get_viewport().get_visible_rect().size)
	for f in t.feature_buttons:
		assert_true(basket.encloses(t.feature_buttons[f].get_global_rect()), "%s dans le cadre" % f)
	Achievements.core.add(&"merges", 1)
	Achievements.check()
	await wait_process_frames(1)
	assert_true(t._badges[ProgressionCore.ACHIEVEMENTS].visible, "pastille : succès à réclamer")
	var p := t.open_feature(ProgressionCore.ACHIEVEMENTS) as AchievementsPanel
	assert_not_null(p)
	await wait_process_frames(1)
	assert_true(p.claim_buttons.has(&"merge_1"))
	p.claim_buttons[&"merge_1"].pressed.emit()
	await wait_process_frames(1)
	assert_true(Achievements.core.is_claimed(&"merge_1"))
	assert_false(t._badges[ProgressionCore.ACHIEVEMENTS].visible)


func test_achievements_panel_in_english() -> void:
	Locale.set_language("en")
	var p := AchievementsPanel.new()
	add_child_autofree(p)
	await wait_process_frames(2)
	assert_eq(p.title_label.text, "Achievements")
	var texts := []
	for n in p.find_children("*", "Label", true, false):
		texts.append((n as Label).text)
	assert_true("First merge" in texts)
	assert_true("Make 1 merge." in texts)
	for s in texts:
		assert_false(s.contains("Fais ") or s.contains("Marque ") or s.contains("Atteins"), "FR visible : %s" % s)


## Régression (suite complète) : la section « achievements » d'un autre format
## (fixtures V2-0) n'est jamais réinterprétée ni écrasée par les succès V2-1.
func test_foreign_achievements_section_untouched() -> void:
	var src := FileAccess.get_file_as_string("res://tests/fixtures/saves/large_progression.sav")
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(src)
	f.close()
	SaveManager.use_path(SAVE)
	await wait_process_frames(2)
	SaveManager.save_data()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE).split("\n", true, 1)[1])
	assert_eq(data["systems"]["achievements"]["unlocked"], ["first_baobab", "combo_6"], "section étrangère intacte")
	assert_true(data["systems"].has(Achievements.SAVE_KEY), "succès V2-1 dans leur propre section")
	assert_true(Achievements.core.is_unlocked(&"score_12000"), "rétroactif depuis le record (98 765)")
