extends GutTest
## V2-1.4 / 1.5 : Album étendu (Baobab, tampons), cohérence de la
## progression, analytics des 8 événements V2-1, hors ligne.

const GameScene := preload("res://scenes/Game.tscn")
const SAVE := "user://test_v21_save.json"
const V21_EVENTS: Array[StringName] = [&"daily_challenge_started", &"daily_challenge_completed",
	&"daily_challenge_rewarded", &"market_order_started", &"market_order_completed", &"market_order_failed",
	&"achievement_unlocked", &"collection_item_unlocked"]
const ALLOWED_PARAMS := ["mode", "day", "attempt", "level", "score", "result", "reward", "order_id", "tier",
	"stars", "achievement_id", "category", "family", "item_id"]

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
	var m := MockAds.new()
	m.interactive = false
	AdsManager.use_provider(m)


func _level(lv: int) -> void:
	Progression.add_xp(Progression.config.xp_for_level(lv) - Progression.core.xp)


func _game() -> Game:
	var g: Game = GameScene.instantiate()
	g.seed_value = 5
	add_child_autofree(g)
	await wait_physics_frames(2)
	return g


# ---------------------------------------------------------------- Album

func test_baobab_special_entry_unlocked_by_merge_outside_v1_completion() -> void:
	assert_false(Collection.has_special(Collection.BAOBAB))
	var g := await _game()
	g.merged.emit(-1, Vector3.ZERO, 500, 1)
	assert_true(Collection.has_special(Collection.BAOBAB))
	assert_eq(Collection.count(), 0, "les 11 fruits (complétion V1) ne changent pas")
	var p := analytics.last(&"collection_item_unlocked")
	assert_eq(p["family"], "specials")
	assert_eq(p["item_id"], "baobab")
	SaveManager.save_data()
	SaveManager.use_path(SAVE)
	assert_true(Collection.has_special(Collection.BAOBAB), "sauvegardé")


func test_v1_collection_section_without_specials_loads() -> void:
	var c := CollectionCore.new(11)
	c.from_dict({"found": [0, 1, 2], "completion_claimed": false})
	assert_eq(c.count(), 3)
	assert_true(c.specials.is_empty())
	assert_false(c.to_dict().has("specials"), "format V1 inchangé tant qu'aucune entrée spéciale")


func test_fruit_discovery_logs_collection_event() -> void:
	Collection.discover(3)
	var p := analytics.last(&"collection_item_unlocked")
	assert_eq(p["family"], "fruits")
	assert_eq(p["item_id"], String(Collection.catalog.get_def(3).id))
	assert_eq(analytics.count(&"new_fruit_discovered"), 1, "événement V1 conservé")


func test_order_delivery_unlocks_stamp_once() -> void:
	_level(5)
	var run := OrderRun.new(Orders.get_def(0))
	run.on_event(MissionDef.Kind.CREATE_RANK, 2, 5)
	run.set_score(1300)
	Orders.finish(0, run)
	Orders.finish(0, run)
	assert_eq(Collection.stamp_count(), 1)
	var stamps := analytics.events.filter(func(e: Dictionary) -> bool:
		return e["name"] == &"collection_item_unlocked" and e["params"]["family"] == "stamps")
	assert_eq(stamps.size(), 1, "tampon débloqué une seule fois")


func test_album_panel_shows_baobab_and_stamps() -> void:
	_level(5)
	var p := AlbumPanel.new()
	add_child_autofree(p)
	await wait_process_frames(2)
	assert_true(p.baobab_card.disabled, "inconnu : carte grisée")
	assert_null(p.open_baobab())
	assert_eq(p.stamps.size(), 20)
	Collection.discover_special(Collection.BAOBAB)
	var p2 := AlbumPanel.new()
	add_child_autofree(p2)
	await wait_process_frames(2)
	assert_false(p2.baobab_card.disabled)
	assert_not_null(p2.open_baobab())


func test_album_new_texts_in_english() -> void:
	Locale.set_language("en")
	Collection.discover_special(Collection.BAOBAB)
	var p := AlbumPanel.new()
	add_child_autofree(p)
	await wait_process_frames(2)
	var d := p.open_baobab()
	await wait_process_frames(1)
	var texts := []
	for n in p.find_children("*", "Label", true, false):
		texts.append((n as Label).text)
	assert_true("Market stamps: 0 / 20" in texts)
	assert_true(texts.any(func(t: String) -> bool: return t.begins_with("Two Monkey breads")))
	assert_false(texts.any(func(t: String) -> bool: return t.contains("Tampons") or t.contains("arbre")))
	assert_not_null(d)


# ---------------------------------------------------------------- Progression

func test_unlock_order_coherent_and_announced() -> void:
	var c := ProgressionCore.new(Progression.config)
	assert_eq(c.unlocks_at(2), [ProgressionCore.MISSIONS, ProgressionCore.ORDERS] as Array[StringName])
	assert_eq(c.unlocks_at(3), [ProgressionCore.POWERUPS, ProgressionCore.CHALLENGE] as Array[StringName])
	assert_eq(c.unlocks_at(4), [ProgressionCore.DAILY, ProgressionCore.RUSH] as Array[StringName],
		"calendrier V1 + Rush (V2-2)")
	assert_eq(c.unlocks_at(5), [ProgressionCore.ALBUM] as Array[StringName])
	assert_eq(c.unlock_level(ProgressionCore.ACHIEVEMENTS), 1, "succès toujours visibles")
	Locale.set_language("en")
	var popup := LevelUpPopup.new(3, 30, c.unlocks_at(3))
	add_child_autofree(popup)
	await wait_process_frames(1)
	var texts := []
	for n in popup.find_children("*", "Label", true, false):
		texts.append((n as Label).text)
	assert_true(texts.any(func(t: String) -> bool: return t.contains("Daily challenge")), str(texts))


func test_v1_progress_preserved_with_new_systems() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "best_score": 4200, "best_rank": 7, "games_played": 30,
		"settings": {"music_on": false}}))
	f.close()
	SaveManager.use_path(SAVE)
	var xp := Progression.core.xp
	var coins := Wallet.coins()
	SaveManager.save_data()
	SaveManager.use_path(SAVE)
	assert_eq(SaveManager.best_score, 4200)
	assert_eq(SaveManager.games_played, 30)
	assert_eq(Progression.core.xp, xp, "aucune réinitialisation de progression")
	assert_eq(Wallet.coins(), coins)
	assert_eq(SaveManager.get_setting(&"music_on"), false)
	for k in ["challenge", "orders", Achievements.SAVE_KEY]:
		assert_true(FileAccess.get_file_as_string(SAVE).contains("\"%s\"" % k), "section %s" % k)


# ---------------------------------------------------------------- Analytics

func test_all_v21_events_emitted_with_allowed_params() -> void:
	_level(5)
	# Défi
	Challenge.core.roll(Challenge.clock.utc_day())
	Challenge.begin_attempt()
	Challenge.finish_attempt(3500)
	# Commandes : une réussite, un échec
	var run := OrderRun.new(Orders.get_def(0))
	Orders.on_started(0)
	run.on_event(MissionDef.Kind.CREATE_RANK, 2, 5)
	run.set_score(1300)
	Orders.finish(0, run)
	Orders.on_started(1)
	Orders.finish(1, OrderRun.new(Orders.get_def(1)))
	# Collection
	Collection.discover(0)
	for e in V21_EVENTS:
		assert_gt(analytics.count(e), 0, "événement %s" % e)
	for ev in analytics.events:
		if ev["name"] in V21_EVENTS:
			for k in ev["params"]:
				assert_true(k in ALLOWED_PARAMS, "%s : paramètre %s autorisé" % [ev["name"], k])


func test_airplane_mode_no_events_but_rewards_and_play_work() -> void:
	Analytics.set_consent(false)  # hors ligne / pas de consentement : rien n'est envoyé
	_level(5)
	Challenge.core.roll(Challenge.clock.utc_day())
	assert_true(Challenge.can_play(), "Défi jouable hors ligne")
	assert_true(Orders.can_play(0), "Commandes jouables hors ligne")
	var before := Wallet.coins()
	Challenge.begin_attempt()
	var r := Challenge.finish_attempt(3100)
	assert_eq(int(r["reward"]), 35)
	assert_eq(Wallet.coins(), before + 35, "récompense versée sans réseau")
	for e in analytics.events:
		assert_false(e["name"] in V21_EVENTS, "aucun envoi sans consentement")
	Analytics.set_consent(true)


func test_event_names_present_in_source() -> void:
	var src := ""
	for p in ["res://autoload/Challenge.gd", "res://autoload/Orders.gd", "res://autoload/Achievements.gd",
			"res://autoload/Collection.gd"]:
		src += FileAccess.get_file_as_string(p)
	for e in V21_EVENTS:
		assert_true(src.contains("&\"%s\"" % e), "%s émis par le code" % e)
