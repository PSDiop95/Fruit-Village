extends GutTest
## V2-6 : partage de l'image et du clip. Logique du clip, messages, service
## (Android, iPhone, PC), boutons et fenêtre, module Android embarqué.

const SAVE := "user://test_v26_save.json"

var mock: MockShare
var analytics: MemoryAnalytics
var opened: Array[String] = []


func before_each() -> void:
	SaveManager.erase_files(SAVE)
	SaveManager.use_path(SAVE)
	var ads := MockAds.new()
	ads.manual = true
	ads.interactive = false
	AdsManager.use_provider(ads)
	analytics = MemoryAnalytics.new()
	Analytics.use_backend(analytics)
	mock = MockShare.new()
	opened.clear()
	ShareService.fake_native = null
	ShareService.fake_os = ""
	ShareService.fake_open = func(url: String) -> int:
		opened.append(url)
		return OK


func after_each() -> void:
	ShareService.fake_native = null
	ShareService.fake_os = ""
	ShareService.fake_open = Callable()
	ShareService.fake_ios_outbox = ""
	get_tree().paused = false
	Engine.time_scale = 1.0
	Locale.set_language("fr")
	SaveManager.erase_files(SAVE)


func after_all() -> void:
	SaveManager.use_path(SaveManager.DEFAULT_SAVE_PATH)


func _cfg() -> ShareConfig:
	return load("res://data/share.tres")


func _image() -> Image:
	return Image.create(8, 8, false, Image.FORMAT_RGB8)


# ---------------------------------------------------------------- Clip

func _run_clip(c: ClipCore, from: float, to: float, step: float) -> int:
	var n := 0
	var t := from
	while t < to:
		var f := c.tick(t)
		if f:
			f.data = PackedByteArray([n % 250 + 1])
			n += 1
		t += step
	return n


func test_clip_keeps_a_short_memory_before_the_merge() -> void:
	var c := ClipCore.new(_cfg())
	_run_clip(c, 0.0, 60.0, 1.0 / 60.0)
	assert_lte(c.frames.size(), int(c.before * c.fps) + 2, "mémoire bornée après une longue attente")
	c.mark(60.0)
	_run_clip(c, 60.0, 70.0, 1.0 / 60.0)
	assert_true(c.is_done(70.0))
	var span := c.frames[-1].time - c.frames[0].time
	assert_almost_eq(span, c.seconds, 0.2, "durée totale")
	assert_almost_eq(60.0 - c.frames[0].time, c.before, 0.1, "début avant la fusion")
	assert_almost_eq(float(c.frames.size()), c.seconds * c.fps, 3.0)
	assert_null(c.tick(71.0), "terminé : plus d'image")


func test_clip_never_bursts_after_a_freeze() -> void:
	var c := ClipCore.new(_cfg())
	assert_not_null(c.tick(0.0))
	assert_not_null(c.tick(3.0), "après un blocage de 3 s")
	var n := _run_clip(c, 3.0, 3.5, 1.0 / 60.0)
	assert_lte(n, int(0.5 * c.fps) + 1)
	c.mark(4.0)
	c.mark(6.0)
	assert_eq(c.marked_at, 4.0, "une seule fusion par clip")


func test_clip_file_carries_real_times_and_skips_missing_frames() -> void:
	var c := ClipCore.new(_cfg())
	for t in [10.0, 10.1, 10.5]:
		c.tick(t)
	c.frames[0].data = PackedByteArray([1, 2, 3])
	c.frames[2].data = PackedByteArray([9])
	var bytes := ClipCore.pack(c.ready_frames())
	assert_eq(bytes, PackedByteArray([0, 0, 0, 0, 0, 0, 0, 3, 1, 2, 3, 0, 0, 1, 244, 0, 0, 0, 1, 9]))
	var none: Array[ClipCore.Frame] = []
	assert_eq(ClipCore.pack(none).size(), 0)


func test_clip_size_suits_video_encoders() -> void:
	for screen in [Vector2(1080, 1920), Vector2(1080, 2340), Vector2(1080, 2400), Vector2(1536, 2048), Vector2.ZERO]:
		var s := ClipCore.clip_size(screen, _cfg().clip_width)
		assert_eq(s % 16, Vector2i.ZERO, str(screen))
		assert_gt(s.x, 0)
		if screen.x > 0.0:
			assert_almost_eq(float(s.y) / s.x, screen.y / screen.x, 0.03, str(screen))


## Sans module, sans carte graphique (ici) : aucun coût, aucun clip.
func test_recorder_is_off_without_support() -> void:
	var g := await _game()
	assert_not_null(g.clip)
	assert_false(g.clip.is_supported())
	assert_false(g.clip.is_processing())
	g.top_merge.emit(Vector3.ZERO)
	assert_false(g.clip.has_clip())
	assert_eq(g.clip.path(), "")


# ---------------------------------------------------------------- Messages

func test_moment_picks_the_strongest_story() -> void:
	assert_eq(ShareText.moment(Game.MODE_CHALLENGE, 1, true), "BAOBAB")
	assert_eq(ShareText.moment(Game.MODE_CHALLENGE, 0, true), "CHALLENGE")
	assert_eq(ShareText.moment(Game.MODE_RUSH, 0, true), "RUSH")
	assert_eq(ShareText.moment(Game.MODE_CLASSIC, 0, true), "RECORD")
	assert_eq(ShareText.moment(Game.MODE_CLASSIC, 0, false), "SCORE")


func test_messages_exist_in_both_languages_with_score_and_link() -> void:
	for lang in ["fr", "en"]:
		Locale.set_language(lang)
		for m in ["BAOBAB", "CHALLENGE", "RUSH", "RECORD", "SCORE"]:
			assert_ne(Loc.t(ShareText.headline_key(m)), ShareText.headline_key(m), "%s %s" % [lang, m])
			var t := ShareText.message(m, 12480)
			assert_true(t.contains(MetaUi.format_int(12480)), t)
			assert_true(t.ends_with(Collection.lore.store_url), t)
			assert_false(t.contains("%"), t)


## App Store, règle 2.3.10 : pas de renvoi vers Google Play depuis l'iPhone.
func test_iphone_never_links_to_google_play() -> void:
	assert_false(ShareText.store_link("iOS").contains("google"))
	assert_true(ShareText.store_link("Android").contains("play.google.com"))


## Le lien envoyé aux amis ouvre bien la fiche de CETTE application.
func test_store_link_matches_the_exported_package() -> void:
	var presets := ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK)
	var checked := 0
	for s in presets.get_sections():
		var id := str(presets.get_value(s, "package/unique_name", ""))
		if id != "":
			checked += 1
			assert_true(ShareText.store_link("Android").ends_with("?id=" + id), id)
	assert_gt(checked, 0)


# ---------------------------------------------------------------- Service

func test_android_opens_the_share_sheet_with_the_picture() -> void:
	ShareService.fake_native = mock
	ShareService.fake_os = "Android"
	assert_true(ShareService.sends_files())
	assert_eq(ShareService.share_image(_image(), "Bonjour", "essai_v26", "game_score"), ShareService.SHEET)
	assert_eq(mock.shared[0]["mime"], "image/png")
	assert_eq(mock.shared[0]["text"], "Bonjour")
	assert_true(mock.shared[0]["exists"], "fichier écrit avant l'envoi")
	assert_true(String(mock.shared[0]["path"]).is_absolute_path())
	assert_eq(analytics.last(&"share")["item"], "game_score")
	mock.ok = false
	assert_eq(ShareService.share_image(_image(), "x", "essai_v26", "x"), ShareService.FAILED)
	assert_eq(ShareService.status_key(ShareService.FAILED), "SHARE_FAILED")
	DirAccess.remove_absolute("user://share/essai_v26.png")


## Module iOS présent : l'image part, WhatsApp ne s'ouvre pas tout seul.
func test_iphone_hands_the_picture_to_the_share_sheet() -> void:
	var outbox := ProjectSettings.globalize_path("user://essai_ios_outbox")
	DirAccess.make_dir_recursive_absolute(outbox)
	ShareService.fake_os = "iOS"
	ShareService.fake_ios_outbox = outbox
	assert_true(ShareService.sends_files())
	assert_eq(ShareService.share_image(_image(), "Été & 100 % ?", "essai_v26", "x"), ShareService.SHEET)
	var request := outbox.path_join("request.json")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(request))
	assert_eq(d["text"], "Été & 100 % ?")
	assert_true(String(d["path"]).is_absolute_path())
	assert_true(FileAccess.file_exists(d["path"]), "image écrite avant la demande")
	assert_false(FileAccess.file_exists(outbox.path_join("request.tmp")))
	assert_eq(opened.size(), 0)
	DirAccess.remove_absolute(request)
	DirAccess.remove_absolute(outbox)
	assert_eq(ShareService.share_image(_image(), "x", "essai_v26", "x"), ShareService.FAILED, "dossier disparu")
	DirAccess.remove_absolute("user://share/essai_v26.png")
	ShareService.fake_os = "Android"
	assert_false(ShareService.sends_files(), "réservé à l'iPhone")


func test_iphone_without_module_opens_whatsapp_with_encoded_text() -> void:
	ShareService.fake_os = "iOS"
	assert_false(ShareService.sends_files())
	assert_eq(ShareService.share_image(_image(), "Été & 100 % ?", "x", "x"), ShareService.TEXT)
	assert_eq(opened, ["https://wa.me/?text=" + "Été & 100 % ?".uri_encode()])
	assert_eq(opened[0].count("&"), 0, "texte encodé")
	assert_eq(ShareService.status_key(ShareService.TEXT), "")


func test_pc_keeps_the_picture() -> void:
	ShareService.fake_os = "Windows"
	assert_eq(ShareService.share_image(_image(), "x", "essai_v26", "x"), ShareService.SAVED)
	assert_true(FileAccess.file_exists("user://share/essai_v26.png"))
	assert_eq(opened.size(), 0)
	DirAccess.remove_absolute("user://share/essai_v26.png")


# ---------------------------------------------------------------- Écrans

func _game(mode: StringName = Game.MODE_CLASSIC) -> Game:
	SaveManager.games_played = 5
	var g := Game.new()
	g.mode = mode
	g.seed_value = 7
	g.juice_enabled = false
	add_child_autofree(g)
	await wait_physics_frames(2)
	return g


func test_game_over_share_button_opens_the_panel() -> void:
	ShareService.fake_native = mock
	var g := await _game()
	g.score = 640
	g.game_over.emit(640, 3, true)
	var o := g.hud()._over
	o.show_continue_offer(5.0)
	assert_false(o.share_button.visible, "pas pendant l'offre « Continuer »")
	o.show_rewards({}, false)
	assert_true(o.menu_button.visible)
	assert_true(o.share_button.visible)
	o.share_pressed.emit()
	var p := g.hud().share_panel
	assert_not_null(p)
	assert_eq(p.moment, "RECORD")
	assert_false(p.clip_button.visible, "aucun clip : bouton absent")
	await wait_process_frames(8)
	assert_not_null(p.image)
	p.image_button.pressed.emit()
	assert_eq(mock.shared.size(), 1)
	assert_true(String(mock.shared[0]["text"]).contains("640"))
	g.clip.state = ClipRecorder.State.ENCODING
	g.clip.changed.emit()
	assert_true(p.clip_button.visible and p.clip_button.disabled, "clip en préparation")
	g.clip.state = ClipRecorder.State.READY
	g.clip.changed.emit()
	assert_false(p.clip_button.disabled)
	p.clip_button.pressed.emit()
	assert_eq(mock.shared[1]["mime"], "video/mp4")
	p.close()
	await wait_process_frames(2)
	assert_null(g.hud().share_panel)


func test_no_share_for_an_empty_score_and_direct_text_on_iphone() -> void:
	var g := await _game()
	g.game_over.emit(0, 0, false)
	assert_false(g.hud()._over.share_button.visible)
	ShareService.fake_os = "iOS"
	g.score = 90
	g.hud().open_share()
	assert_null(g.hud().share_panel, "pas d'aperçu d'une image qui ne partirait pas")
	assert_eq(opened.size(), 1)


func test_top_merge_is_counted_for_the_story() -> void:
	var g := await _game()
	var top := g.catalog.max_rank()
	g.spawn_fruit(top, Vector3(-1.0, 2.0, 0))
	g.spawn_fruit(top, Vector3(1.0, 2.0, 0))
	await wait_physics_frames(200)
	assert_eq(g.top_merges, 1)


func test_challenge_result_offers_to_share() -> void:
	var p := ChallengeResultPanel.new({"score": 300, "challenge": {}})
	add_child_autofree(p)
	await wait_process_frames(2)
	watch_signals(p)
	assert_true(p.share_button.visible)
	p.share_button.pressed.emit()
	assert_signal_emitted(p, "share_requested")


func test_fruit_card_shares_its_picture() -> void:
	ShareService.fake_native = mock
	var c := FruitCard.new(6)
	add_child_autofree(c)
	await wait_process_frames(2)
	c.share_button.pressed.emit()
	c.share_button.pressed.emit()
	await wait_process_frames(8)
	assert_eq(mock.shared.size(), 1, "double appui : un seul envoi")
	assert_eq(c.last_share, ShareService.SHEET)
	assert_true(String(mock.shared[0]["text"]).contains(Loc.t(String(Loc.fruit_name_key(&"mangue")))), mock.shared[0]["text"])


func test_panel_fits_short_screens() -> void:
	ShareService.fake_native = mock
	var g := await _game()
	g.score = 10
	var vp := SubViewport.new()
	vp.size = Vector2i(1080, 1920)
	add_child_autofree(vp)
	for lang in ["fr", "en"]:
		Locale.set_language(lang)
		var p := SharePanel.new(g, "BAOBAB")
		vp.add_child(p)
		g.clip.state = ClipRecorder.State.READY
		p._refresh_clip()
		await wait_process_frames(8)
		assert_lt(p.card.size.y, 1840.0, lang)
		assert_lt(p.card.size.x, 1061.0, lang)
		p.close()


# ---------------------------------------------------------------- Module Android

func test_android_module_is_shipped_without_permission() -> void:
	var enabled: PackedStringArray = ProjectSettings.get_setting("editor_plugins/enabled")
	assert_true(enabled.has("res://addons/fruit_share/plugin.cfg"))
	assert_lt(enabled.find("res://addons/_fv_release/plugin.cfg"), enabled.find("res://addons/admob/plugin.cfg"))
	var zip := ZIPReader.new()
	assert_eq(zip.open("res://addons/fruit_share/bin/FruitShare.aar"), OK)
	var manifest := zip.read_file("AndroidManifest.xml").get_string_from_utf8()
	assert_true(manifest.contains("org.godotengine.plugin.v2.FruitShare"))
	assert_false(manifest.contains("uses-permission"))
	assert_true(zip.file_exists("classes.jar"))
	zip.close()
	assert_eq(manifest, FileAccess.get_file_as_string("res://addons/fruit_share/android/AndroidManifest.xml"),
		"AAR recompilé après la dernière modification du manifeste")
