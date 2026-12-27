extends GutTest
## V2-4 : compte, classement et sauvegarde en ligne de bout en bout (service
## simulé), adaptateurs Play Games et Apple face à de faux plugins, fenêtres.

const MainScene := preload("res://scenes/Main.tscn")
const SAVE_A := "user://test_v24_a.json"
const SAVE_B := "user://test_v24_b.json"

var m: MockSocial
var _timeout: float


class FakePlay extends Object:
	signal userAuthenticated(ok: bool)
	signal scoreSubmitted(ok: bool, id: String)
	signal scoreLoaded(id: String, json: String)
	signal topScoresLoaded(id: String, json: String)
	signal gameLoaded(json: String)
	signal gameSaved(ok: bool, name: String, desc: String)
	signal conflictEmitted(json: String)
	var log: Array[String] = []
	var signed := true
	var slot := PackedByteArray()
	var silent := false

	func initialize() -> void: log.append("initialize")
	func isAuthenticated() -> void: userAuthenticated.emit(signed)
	func signIn() -> void:
		log.append("signIn")
		userAuthenticated.emit(signed)
	func submitScore(id: String, score: int) -> void:
		log.append("submit:%s:%d" % [id, score])
		scoreSubmitted.emit(true, id)
	func loadPlayerScore(id: String, span: int, coll: int) -> void:
		log.append("me:%d:%d" % [span, coll])
		scoreLoaded.emit(id, '{"rank":42,"rawScore":310,"scoreHolderDisplayName":"Moi"}')
	func loadTopScores(id: String, _s: int, _c: int, _n: int, _f: bool) -> void:
		topScoresLoaded.emit(id, '{"scores":[{"rank":1,"rawScore":900,"scoreHolderDisplayName":"Awa"},{"rank":2,"rawScore":800,"scoreHolderDisplayName":"Moi"}]}')
	func showLeaderboardForTimeSpan(id: String, span: int) -> void: log.append("show:%s:%d" % [id, span])
	func loadGame(_name: String, create: bool) -> void:
		log.append("load:%s" % create)
		if silent:
			return
		if slot.is_empty():
			gameLoaded.emit("null")
			return
		var l := []
		for b in slot:
			l.append(b if b < 128 else b - 256)  # octets signés, comme Gson
		gameLoaded.emit(JSON.stringify({"content": l, "metadata": {}}))
	func saveGame(name: String, desc: String, data: PackedByteArray, _t: int, _p: int) -> void:
		slot = data
		gameSaved.emit(true, name, desc)


class FakeGameCenter extends Object:
	var events: Array = []
	var log: Array = []
	func authenticate() -> int:
		events.append({"type": "authentication", "result": "ok"})
		return OK
	func post_score(d: Dictionary) -> int:
		log.append(d)
		events.append({"type": "post_score", "result": "ok"})
		return OK
	func show_game_center(d: Dictionary) -> int:
		log.append(d)
		return OK
	func get_pending_event_count() -> int: return events.size()
	func pop_pending_event() -> Variant: return events.pop_front()


class FakeICloud extends Object:
	var events: Array = []
	var values: Dictionary = {}
	func synchronize_key_values() -> int: return OK
	func get_key_value(k: String) -> Variant: return values.get(k)
	func set_key_values(d: Dictionary) -> Array:
		values.merge(d, true)
		return []
	func get_pending_event_count() -> int: return events.size()
	func pop_pending_event() -> Variant: return events.pop_front()


func before_each() -> void:
	for p in [SAVE_A, SAVE_B]:
		SaveManager.erase_files(p)
	SaveManager.use_path(SAVE_A)
	var ads := MockAds.new()
	ads.manual = true
	ads.interactive = false
	AdsManager.use_provider(ads)
	m = MockSocial.new()
	Social.use_provider(m)
	CloudSave.at_title = true
	_timeout = Social.config.request_timeout
	await wait_process_frames(2)


func after_each() -> void:
	get_tree().paused = false
	Social.config.request_timeout = _timeout
	Social.config.play_games_board = ""
	Social.config.game_center_board = ""
	Social.use_provider(MockSocial.new())
	CloudSave.at_title = false
	Leaderboards.use_clock(MetaClock.new())
	DailyRewards.use_clock(MetaClock.new())
	for n in [PlayGamesSocial.SINGLETON, AppleSocial.GAME_CENTER, AppleSocial.ICLOUD]:
		if Engine.has_singleton(n):
			var o := Engine.get_singleton(n)
			Engine.unregister_singleton(n)
			o.free()
	for p in [SAVE_A, SAVE_B]:
		SaveManager.erase_files(p)


func after_all() -> void:
	SaveManager.use_path(SaveManager.DEFAULT_SAVE_PATH)


func _link() -> void:
	Social.sign_in()
	await wait_process_frames(6)


func _play(coins: int, score: int = 100) -> void:
	Wallet.earn(coins, &"game")
	SaveManager.record_game(score, 1)


## Passe sur un autre téléphone (même compte, même service en ligne).
func _device(path: String) -> void:
	Social.sign_out()
	SaveManager.save_data()
	SaveManager.use_path(path)


func _sync() -> void:
	CloudSave.sync()
	await wait_process_frames(5)


# ---------------------------------------------------------------- Compte

func test_nothing_happens_without_the_player_asking() -> void:
	_play(50)
	Social.begin()
	Leaderboards.record(700)
	assert_false(CloudSave.sync())
	await wait_process_frames(4)
	assert_eq([m.sent.size(), m.writes], [0, 0])
	assert_eq(CloudSave.state, CloudSave.State.OFF)
	assert_eq(Leaderboards.core.best, 700, "la semaine personnelle marche hors ligne")


func test_refused_sign_in_is_not_retried() -> void:
	m.accept_sign_in = false
	await _link()
	assert_false(Social.linked)
	assert_false(Social.connecting)


func test_sign_out_stops_everything_and_keeps_the_game() -> void:
	_play(50)
	await _link()
	Social.sign_out()
	assert_eq(CloudSave.state, CloudSave.State.OFF)
	assert_false(CloudSave.sync())
	assert_eq(SaveManager.games_played, 1)


func test_base_provider_hides_everything() -> void:
	Social.use_provider(SocialProvider.new())
	assert_false(Social.is_available())
	var p := RankingPanel.new()
	add_child_autofree(p)
	assert_null(p.link_button)
	assert_null(p.cloud_button)


# ---------------------------------------------------------------- Classement

func test_offline_score_is_sent_later_once() -> void:
	await _link()
	m.online = false
	Leaderboards.record(700)
	await wait_process_frames(3)
	assert_eq(m.sent.size(), 0)
	m.online = true
	Leaderboards.record(200)
	await wait_process_frames(3)
	assert_eq(m.sent, [700] as Array[int], "le meilleur score, une seule fois")
	Leaderboards.record(100)
	await wait_process_frames(3)
	assert_eq(m.sent.size(), 1)


func test_queue_survives_restart_and_expires_with_the_week() -> void:
	var clock := FakeClock.new(1_900_000_000)
	DailyRewards.use_clock(clock)
	Leaderboards.use_clock(clock)
	Leaderboards.record(700)
	SaveManager.save_data()
	SaveManager.use_path(SAVE_A)
	assert_eq(Leaderboards.core.pending(clock.now()), 700)
	clock.advance(8 * 86400)
	await _link()
	assert_eq(m.sent.size(), 0, "semaine finie : le score ne part pas")
	Leaderboards.refresh_week()
	assert_eq(Leaderboards.core.history.size(), 1)


func test_clock_cheat_does_not_touch_the_week() -> void:
	var clock := FakeClock.new(1_900_000_000)
	DailyRewards.use_clock(clock)
	Leaderboards.use_clock(clock)
	Leaderboards.record(700)
	clock.set_wall(clock.now() + 30 * 86400)
	assert_false(Leaderboards.record(900))
	assert_eq(Leaderboards.core.best, 700)


func test_only_classic_games_count() -> void:
	var main: Main = MainScene.instantiate()
	add_child_autofree(main)
	await wait_process_frames(3)
	main.start_game(Game.MODE_RUSH)
	await wait_process_frames(2)
	main.game.meta.drops = 1
	main.game.score = 900
	main.game.meta.finalize(&"quit")
	assert_eq(Leaderboards.core.best, 0)
	main.start_game()
	await wait_process_frames(2)
	main.game.meta.drops = 1
	main.game.score = 400
	main.game.meta.finalize(&"quit")
	assert_eq(Leaderboards.core.best, 400)
	assert_false(CloudSave.at_title, "jamais de remplacement en pleine partie")


func test_ranking_panel_offline_then_online() -> void:
	Leaderboards.record(2500)
	var p := RankingPanel.new()
	add_child_autofree(p)
	assert_not_null(p.link_button)
	p.link_button.pressed.emit()
	await wait_process_frames(6)
	Leaderboards.reload()
	await wait_process_frames(6)
	assert_null(p.link_button)
	assert_eq(p.rows.size(), 10)
	p.native_button.pressed.emit()
	assert_eq(m.shown, 1)
	m.online = false
	Leaderboards.reload()
	await wait_process_frames(3)
	assert_true(Leaderboards.failed)
	assert_eq(p.rows.size(), 10, "l'ancienne liste reste affichée")


# ---------------------------------------------------------------- Sauvegarde en ligne

func test_first_link_uploads_then_reinstall_restores() -> void:
	_play(500, 1234)
	Village.core.levels[&"stall"] = 1
	SaveManager.set_setting(&"language", "en")
	await _link()
	assert_eq(m.writes, 1)
	assert_eq(CloudSave.state, CloudSave.State.IDLE)
	_device(SAVE_B)  # téléphone neuf
	assert_eq(SaveManager.games_played, 0)
	watch_signals(CloudSave)
	await _link()
	assert_signal_emitted(CloudSave, "restored")
	assert_eq(SaveManager.best_score, 1234)
	assert_eq(Wallet.core.earned_total, 500)
	assert_true(Social.linked, "toujours connecté")
	assert_true(FileAccess.file_exists(SAVE_B + ".before-cloud"), "copie avant remplacement")
	SaveManager.use_path(SAVE_B)
	assert_eq(SaveManager.best_score, 1234, "écrit sur le disque")
	assert_eq(m.writes, 1, "rien à renvoyer")


func test_blank_game_never_overwrites_and_errors_never_write() -> void:
	await _link()
	assert_eq(m.writes, 0, "partie vide : rien envoyé")
	_play(10)
	m.online = false
	await _sync()
	assert_eq(CloudSave.state, CloudSave.State.FAILED)
	assert_eq(m.writes, 0)


func test_two_devices_follow_each_other_then_conflict() -> void:
	_play(100, 100)
	await _link()
	_device(SAVE_B)
	await _link()
	_play(200, 200)  # joué sur B
	await _sync()
	assert_eq(m.writes, 2)
	_device(SAVE_A)
	await _link()
	assert_eq(SaveManager.best_score, 200, "A suit B sans question")
	var coins := Wallet.coins()
	_play(1000, 50)  # A joue de son côté…
	_device(SAVE_B)
	await _link()
	_play(5, 900)  # … et B aussi
	await _sync()  # B envoie
	_device(SAVE_A)
	await _link()
	assert_eq(CloudSave.state, CloudSave.State.CONFLICT)
	assert_false(CloudSave.sync(), "on attend le joueur")
	var writes := m.writes
	CloudSave.at_title = false
	CloudSave.resolve(true)
	assert_eq(CloudSave.state, CloudSave.State.CONFLICT, "pas pendant une partie")
	CloudSave.at_title = true
	CloudSave.resolve(true)
	await wait_process_frames(6)
	assert_eq(Wallet.coins(), coins + 1000, "pièces de cet appareil, sans addition")
	assert_eq(SaveManager.best_score, 900, "record de l'autre conservé")
	assert_eq(m.writes, writes + 1, "la réunion est renvoyée")
	assert_eq(CloudSave.state, CloudSave.State.IDLE)


func test_remote_change_waits_for_the_title_screen() -> void:
	_play(100)
	await _link()
	_device(SAVE_B)
	await _link()
	_play(300, 999)
	await _sync()
	CloudSave.at_title = false
	_device(SAVE_A)
	await _link()
	assert_eq(SaveManager.best_score, 100, "rien ne change en partie")
	CloudSave.at_title = true
	CloudSave.autosync()
	await wait_process_frames(5)
	assert_eq(SaveManager.best_score, 999)


func test_newer_and_damaged_online_saves_are_protected() -> void:
	_play(100)
	m.cloud_text = 'FV3 abc\n{"version":3,"core":{},"systems":{}}'
	await _link()
	assert_eq(CloudSave.state, CloudSave.State.NEWER)
	assert_eq(m.writes, 0)
	m.cloud_text = 'FV2 000000\n{"version":2,"core":{"best_score":99999},"systems":{}}'
	await _sync()
	assert_eq(CloudSave.state, CloudSave.State.DAMAGED)
	assert_eq([m.writes, SaveManager.best_score], [0, 100])
	CloudSave.overwrite_damaged()
	await wait_process_frames(5)
	assert_eq([m.writes, CloudSave.state], [1, CloudSave.State.IDLE], "remplacée à la demande du joueur")


func test_v1_format_online_is_readable() -> void:
	m.cloud_text = '{"version":1,"best_score":777,"best_rank":3,"games_played":4,"settings":{}}'
	await _link()
	assert_eq([SaveManager.best_score, SaveManager.games_played], [777, 4])


func test_silence_ends_in_failure_and_late_answers_are_ignored() -> void:
	_play(100)
	Social.config.request_timeout = 0.4
	m.manual = true
	await _link()
	assert_eq(CloudSave.state, CloudSave.State.WORKING)
	await wait_seconds(0.55)
	assert_eq(CloudSave.state, CloudSave.State.FAILED)
	m.answer_read()
	assert_eq(m.writes, 0, "réponse tardive ignorée")
	# Écriture sans réponse, mais arrivée en ligne : reconnue ensuite.
	CloudSave.sync()
	m.answer_read()
	m.cloud_text = m._to_write
	await wait_seconds(0.55)
	assert_eq(CloudSave.state, CloudSave.State.FAILED)
	_play(5)
	m.manual = false
	await _sync()
	assert_eq(CloudSave.state, CloudSave.State.IDLE, "pas de faux conflit")
	assert_eq(m.writes, 1)


func test_replacement_refused_without_safety_copy() -> void:
	_play(100)
	SaveManager.writes_blocked = true
	assert_false(SaveManager.replace_data({"core": {}, "systems": {}}))
	assert_eq(SaveManager.games_played, 1)
	SaveManager.writes_blocked = false


# ---------------------------------------------------------------- Fenêtres

func test_conflict_opens_by_itself_and_restore_rebuilds_title() -> void:
	_play(100)
	await _link()
	var other := _other_save(2000, 9)
	var main: Main = MainScene.instantiate()
	add_child_autofree(main)
	await wait_process_frames(3)
	m.cloud_text = other
	await _sync()
	assert_true(main.title.panel is AccountPanel, "la question s'ouvre")
	assert_true(main.title._badges[TitleScreen.SETTINGS].visible)
	var ap := main.title.panel as AccountPanel
	var old := main.title
	ap.online_button.pressed.emit()
	await wait_process_frames(8)
	assert_ne(main.title, old, "titre reconstruit")
	assert_true(main.title.panel is AccountPanel)
	assert_eq(Wallet.coins(), 2000)
	main.title.panel.close()
	await wait_process_frames(1)
	main.title.open_entry(MenuHubPanel.RANKING)
	assert_true(main.title.panel is RankingPanel)
	(main.title.panel as RankingPanel).cloud_button.pressed.emit()
	assert_true(main.title.panel is AccountPanel)
	assert_not_null((main.title.panel as AccountPanel).sync_button)


func _other_save(coins: int, games: int) -> String:
	return SaveCodec.encode({"core": {"best_score": 10, "best_rank": 1, "games_played": games, "settings": {}},
		"systems": {"wallet": {"coins": coins, "earned": coins, "spent": 0}, "cloud": {"rev": "zz", "seen": ["zz"], "time": 1_766_400_000}}})


func test_panels_fit_the_shortest_screen() -> void:
	_play(100)
	for i in 6:
		Leaderboards.core.history.append({"w": 2900 + i, "s": 1000 * i})
	Leaderboards.core.best = 123456
	for lang in ["fr", "en"]:
		Locale.set_language(lang)
		for online in [false, true]:
			if online:
				m.my_score = 123
				await _link()
			for p: MetaModal in [RankingPanel.new(), AccountPanel.new()]:
				add_child_autofree(p)
				await wait_process_frames(8)
				assert_lt(p.card.size.y, 1840.0, "%s %s" % [lang, p.get_script().get_global_name()])
				assert_lt(p.card.size.x, 1061.0)
		CloudSave.remote = SaveCodec.decode(_other_save(123456, 99))["data"]
		CloudSave.state = CloudSave.State.CONFLICT
		var c := AccountPanel.new()
		add_child_autofree(c)
		await wait_process_frames(3)
		assert_lt(c.card.size.x, 1061.0, "choix %s" % lang)
		CloudSave.state = CloudSave.State.IDLE
		Social.sign_out()
	Locale.set_language("fr")


func test_settings_card_keeps_its_size_with_the_backup_button() -> void:
	for lang in ["fr", "en"]:
		Locale.set_language(lang)
		var s := SettingsPanel.new()
		s.show_account = true
		add_child_autofree(SettingsPanel.centered(s))
		await wait_process_frames(3)
		assert_not_null(s.account_button)
		assert_lt(s.size.x, 1030.0, "largeur %s" % lang)
		assert_lt(s.size.y, 1900.0, "hauteur %s" % lang)
	Locale.set_language("fr")


# ---------------------------------------------------------------- Adaptateurs

func test_play_games_reconnects_silently_after_restart() -> void:
	var f := FakePlay.new()
	Engine.register_singleton(PlayGamesSocial.SINGLETON, f)
	Social.use_provider(PlayGamesSocial.new())
	var delay := Social.config.start_delay
	Social.config.start_delay = 0.05
	Social.linked = true
	Social.begin()
	Social.begin()
	await wait_seconds(0.15)
	Social.config.start_delay = delay
	assert_eq(f.log.count("initialize"), 1)
	assert_false(f.log.has("signIn"), "aucune fenêtre au démarrage")
	assert_true(Social.cloud_ready())

func test_play_games_adapter_end_to_end() -> void:
	var f := FakePlay.new()
	Engine.register_singleton(PlayGamesSocial.SINGLETON, f)
	Social.use_provider(PlayGamesSocial.new())
	assert_false(Social.has_board(), "sans identifiant : classement en ligne masqué")
	Social.config.play_games_board = "board"
	assert_eq(f.log.size(), 0, "aucune connexion sans demande")
	_play(77, 310)
	Leaderboards.record(310)
	Social.sign_in()
	await wait_process_frames(4)
	assert_true(f.log.has("submit:board:310"))
	assert_true(f.log.has("load:false"), "jamais de création à la lecture")
	assert_gt(f.slot.size(), 0)
	Leaderboards.reload()
	assert_true(f.log.has("me:1:0"), "semaine, public")
	assert_eq(Leaderboards.entries.size(), 3)
	assert_eq(Leaderboards.entries[2], {"rank": 42, "name": "Moi", "score": 310, "me": true})
	assert_false(Leaderboards.entries[1]["me"], "homonyme à une autre place")
	Social.provider.show_board()
	assert_true(f.log.has("show:board:1"))
	_device(SAVE_B)
	Social.sign_in()
	await wait_process_frames(4)
	assert_eq([SaveManager.best_score, Wallet.core.earned_total], [310, 77], "octets signés relus")
	assert_eq(CloudSave.state, CloudSave.State.IDLE)
	Social.config.request_timeout = 0.05
	f.silent = true
	_play(1)
	var before := f.slot
	CloudSave.sync()
	await wait_seconds(0.15)
	assert_eq(CloudSave.state, CloudSave.State.FAILED, "silence du plugin = échec")
	assert_eq(f.slot, before)


func test_play_games_parses_accents_and_garbage() -> void:
	var l := []
	for b in "é ñ".to_utf8_buffer():
		l.append(b if b < 128 else b - 256)
	assert_eq(PlayGamesSocial.parse_content({"content": l}), "é ñ")
	assert_eq(PlayGamesSocial.parse_content({"content": null}), "")
	assert_eq(PlayGamesSocial.parse_board({}, {}).size(), 0)
	assert_eq(PlayGamesSocial.parse_board({"scores": null}, {"rank": 0}).size(), 0)


func test_apple_adapter_end_to_end() -> void:
	var gc := FakeGameCenter.new()
	var ic := FakeICloud.new()
	Engine.register_singleton(AppleSocial.GAME_CENTER, gc)
	Engine.register_singleton(AppleSocial.ICLOUD, ic)
	Social.config.game_center_board = "week"
	var wait := Social.config.icloud_first_wait
	Social.config.icloud_first_wait = 0.5
	Social.use_provider(AppleSocial.new())
	_play(60, 410)
	Leaderboards.record(410)
	Social.sign_in()
	await wait_process_frames(3)
	assert_true(Social.board_ready())
	assert_eq(gc.log[0], {"score": 410, "category": "week"})
	assert_eq(ic.values.size(), 0, "on laisse à iCloud le temps de se copier")
	await wait_seconds(0.7)
	assert_eq(ic.values.size(), 1)
	# Un autre appareil a joué : iCloud prévient, on suit.
	var d: Dictionary = SaveCodec.decode(ic.values["fruit_village"])["data"]
	var rev: String = d["systems"]["cloud"]["rev"]
	d["core"]["best_score"] = 5000
	d["systems"]["cloud"] = {"rev": "autre", "seen": [rev, "autre"], "time": 1}
	ic.values["fruit_village"] = SaveCodec.encode(d)
	ic.events.append({"type": "key_value_changed", "reason": "server", "changed_values": {"fruit_village": "x"}})
	await wait_process_frames(5)
	assert_eq(SaveManager.best_score, 5000)
	Social.config.icloud_first_wait = wait
	var p := RankingPanel.new()
	add_child_autofree(p)
	p.native_button.pressed.emit()
	assert_eq(gc.log.back(), {"view": "leaderboards", "leaderboard_name": "week"})
