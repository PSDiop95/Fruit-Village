extends GutTest
## Menu principal premium (mascotte, bulle, onglets) + listes défilantes au doigt (Succès, Commandes).

const MainScene := preload("res://scenes/Main.tscn")
const SAVE := "user://test_title_menu_save.json"

var selected: Array[int] = []


func before_each() -> void:
	SaveManager.erase_files(SAVE)
	SaveManager.use_path(SAVE)
	selected.clear()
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


func _level(lv: int) -> void:
	Progression.add_xp(Progression.config.xp_for_level(lv) - Progression.core.xp)


func _mouse(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = _win(pos)
	e.global_position = e.position
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	get_viewport().push_input(e)
	await wait_process_frames(1)


## Le test tourne dans une fenêtre réduite : coordonnées du canevas -> fenêtre.
func _win(canvas_pos: Vector2) -> Vector2:
	return get_window().get_final_transform() * canvas_pos


func _drag(from: Vector2, to: Vector2) -> void:
	await _mouse(from, true)
	var steps := 10
	var prev := from
	for i in steps:
		var p := from.lerp(to, float(i + 1) / steps)
		var e := InputEventMouseMotion.new()
		e.position = _win(p)
		e.global_position = e.position
		e.relative = _win(p) - _win(prev)
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		prev = p
		get_viewport().push_input(e)
		await wait_process_frames(1)
	await _mouse(to, false)


## Au-dessus de l'interface de GUT (qui capte sinon les clics simulés).
func _on_top(c: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 200
	add_child_autofree(layer)
	layer.add_child(c)


func _screen_pos(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


# ---------------------------------------------------------------- Défilement

func test_orders_list_scrolls_by_drag_without_selecting() -> void:
	_level(5)
	var p := OrdersPanel.new()
	p.order_selected.connect(func(i: int) -> void: selected.append(i))
	_on_top(p)
	await wait_process_frames(3)
	var sc := p.find_children("*", "TouchScroll", true, false)[0] as TouchScroll
	var c := sc.get_global_transform_with_canvas() * (sc.size * 0.5)
	await _drag(c + Vector2(0, 300), c - Vector2(0, 300))
	assert_gt(sc.scroll_vertical, 400, "la liste suit le doigt")
	assert_eq(selected.size(), 0, "un glisser ne lance aucune commande")
	assert_false(p.rows[0].button_pressed)


func test_orders_row_tap_still_selects() -> void:
	_level(5)
	var p := OrdersPanel.new()
	p.order_selected.connect(func(i: int) -> void: selected.append(i))
	_on_top(p)
	await wait_process_frames(3)
	var at := _screen_pos(p.rows[0])
	await _mouse(at, true)
	await _mouse(at, false)
	assert_eq(selected, [0] as Array[int], "un tap choisit la commande")


func test_achievements_list_scrolls_by_drag() -> void:
	var p := AchievementsPanel.new()
	_on_top(p)
	await wait_process_frames(3)
	var sc := p.find_children("*", "TouchScroll", true, false)[0] as TouchScroll
	var c := sc.get_global_transform_with_canvas() * (sc.size * 0.5)
	await _drag(c + Vector2(0, 300), c - Vector2(0, 300))
	assert_gt(sc.scroll_vertical, 400, "la liste des succès défile")


# ---------------------------------------------------------------- Disposition

## Écran titre construit dans une fenêtre de la taille demandée (1080 x h).
func _title_at(h: int) -> TitleScreen:
	var vp := SubViewport.new()
	vp.size = Vector2i(1080, h)
	vp.disable_3d = true
	add_child_autofree(vp)
	var t := TitleScreen.new()
	vp.add_child(t)
	await wait_process_frames(3)
	return t


func _interactive(t: TitleScreen) -> Array[Control]:
	return [t.level_chip, t.coins_pill, t.settings_button, t.logo, t.bubble, t.play_button,
		t.companions_button, t.shop_tab, t.album_button, t.village_button, t.modes_button, t.gifts_button]


func test_layout_fits_every_ratio_without_overlap() -> void:
	_level(5)
	for lang in ["fr", "en"]:
		Locale.set_language(lang)
		for h in [1920, 2160, 2340, 2400]:
			var t := await _title_at(h)
			await wait_seconds(0.7)  # fin du rebond d'entrée
			var at := "%s %d" % [lang, h]
			var screen := Rect2(Vector2.ZERO, Vector2(1080, h))
			var controls := _interactive(t)
			for c in controls:
				assert_true(screen.encloses(c.get_global_rect()), "%s : %s à l'écran" % [at, c])
			for i in controls.size():
				for j in range(i + 1, controls.size()):
					assert_false(controls[i].get_global_rect().intersects(controls[j].get_global_rect()),
						"%s : %s / %s sans chevauchement" % [at, controls[i], controls[j]])


## Peu d'éléments : trois zones, JOUER domine, une seule bulle.
func test_menu_stays_light() -> void:
	var t := await _title_at(2400)
	await wait_seconds(0.7)
	var buttons := t.find_children("*", "Button", true, false).filter(
		func(b: Button) -> bool: return b.is_visible_in_tree())
	assert_eq(buttons.size(), 9, "Jouer, Réglages, bulle, tenues, cinq onglets")
	var play := t.play_button.get_global_rect()
	assert_almost_eq(play.get_center().x, 540.0, 1.0, "JOUER centré")
	for b in buttons:
		if b != t.play_button:
			assert_gt(play.get_area(), (b as Control).get_global_rect().get_area(), "JOUER domine")
			assert_gt((b as Control).size.y, 110.0, "cible assez grande pour le pouce")
	assert_almost_eq(t.village_button.get_global_rect().get_center().x, 540.0, 1.0, "Village au centre")
	assert_true(t.village_button.main)


## Toutes les fonctionnalités restent accessibles, en deux touches au plus.
func test_every_feature_is_reachable_and_badges_follow_state() -> void:
	var m: Main = MainScene.instantiate()
	add_child_autofree(m)
	await wait_process_frames(3)
	var t := m.title
	if t.panel:
		t.panel.close()
	_level(5)
	Seasons.forced = &"tabaski"
	await wait_process_frames(1)
	var targets := {
		t.modes_button: {ProgressionCore.CHALLENGE: ChallengePanel, ProgressionCore.ORDERS: OrdersPanel,
			ProgressionCore.RUSH: RushPanel, MenuHubPanel.RANKING: RankingPanel},
		t.gifts_button: {ProgressionCore.DAILY: DailyPanel, ProgressionCore.MISSIONS: MissionsPanel,
			ProgressionCore.ACHIEVEMENTS: AchievementsPanel, MenuHubPanel.SEASON: SeasonPanel}}
	for b in targets:
		for id in targets[b]:
			(b as Button).pressed.emit()
			var hub := t.panel as MenuHubPanel
			assert_eq(hub.rows.size(), 4)
			hub.rows[id].pressed.emit()
			assert_true(is_instance_of(t.panel, targets[b][id]), "%s ouvert" % id)
	Seasons.forced = &""
	t.album_button.pressed.emit()
	assert_true(t.panel is AlbumPanel)
	t.panel.close()
	t.settings_button.pressed.emit()
	assert_true(t.settings_open())
	Achievements.core.add(&"merges", 1)
	Achievements.check()
	await wait_process_frames(1)
	assert_true(t._badges[TitleScreen.GIFTS].visible, "pastille : succès à réclamer")
	assert_eq(t._badges[TitleScreen.MODES].visible, Challenge.can_play() or Rush.plays == 0)


func test_hub_shows_locks_and_fits_short_screens() -> void:
	for lang in ["fr", "en"]:
		Locale.set_language(lang)
		for entries in [MenuHubPanel.MODES, MenuHubPanel.GIFTS]:
			var hub := MenuHubPanel.new("TITLE_MODES", entries)
			_on_top(hub)
			await wait_process_frames(3)
			assert_lt(hub.card.size.y, 1840.0)
			for id in hub.rows:
				var texts: Array = hub.rows[id].find_children("*", "Label", true, false).filter(
					func(l: Label) -> bool: return l != hub.badges[id])
				assert_eq(texts.size(), 2 if MenuHubPanel.locked_until(id) > 0 else 1, id)
				var name_l := texts[0] as Label
				var end := name_l.position.x + name_l.get_minimum_size().x
				assert_lt(end, texts[1].position.x + 90.0 if texts.size() > 1 else MenuHubPanel.ROW.x - 30.0,
					"%s %s : texte entier" % [lang, name_l.text])
				if MenuHubPanel.locked_until(id) > 0:
					assert_false(hub.badges[id].visible, "verrouillé : pas de pastille")


func test_menu_in_english_and_locked_labels() -> void:
	var t := await _title_at(2400)
	Locale.set_language("en")
	await wait_process_frames(1)
	assert_eq(t.play_button.text, "Play")
	assert_eq(t.village_button.label.text, "Village")
	assert_eq(t.gifts_button.label.text, "Gifts")
	assert_eq(t.album_button.label.text, "Lv. 5", "verrouillé : niveau requis")
	assert_true(t.album_button.locked)
	_level(5)
	await wait_process_frames(1)
	assert_eq(t.album_button.label.text, "Album")


# ---------------------------------------------------------------- Bulle de la mascotte

func test_tip_priority() -> void:
	assert_eq(HeroTips.pick({}, 0)["id"], HeroTips.WELCOME)
	var record := HeroTips.pick({}, 5166)
	assert_eq(record["id"], HeroTips.RECORD)
	assert_eq(record["args"], [5166])
	var ready := {}
	for i in range(HeroTips.ORDER.size() - 1, -1, -1):
		ready[HeroTips.ORDER[i]] = true
		assert_eq(HeroTips.pick(ready, 5166)["id"], HeroTips.ORDER[i], "le plus pressant d'abord")


func test_every_tip_is_translated_and_fits() -> void:
	for lang in ["fr", "en"]:
		Locale.set_language(lang)
		var t := await _title_at(1920)
		var zone: Rect2 = TitleScreen.layout(Vector2(1080, 1920))["hero"]
		for id in HeroTips.ORDER + ([HeroTips.RECORD, HeroTips.WELCOME] as Array[StringName]):
			var key := "TIP_%s" % String(id).to_upper()
			t.bubble.say(key, [999999] if id == HeroTips.RECORD else [])
			await wait_process_frames(2)
			assert_ne(t.bubble.label.text, key, "%s traduit" % key)
			assert_gt(t.bubble.position.y, t.logo.get_global_rect().end.y - 60.0, key)
			assert_lt(t.bubble.position.y + t.bubble.size.y, zone.end.y - 200.0, key)


func test_tip_leads_to_what_it_announces() -> void:
	_level(5)
	var t := await _title_at(2400)
	assert_eq(t.tip["id"], HeroTips.DAILY, "cadeau du jour prêt")
	t.follow_tip()
	assert_true(t.panel is DailyPanel)
	t.panel.close()
	watch_signals(t)
	t.tip = {"id": HeroTips.RECORD}
	t.follow_tip()
	assert_signal_emitted(t, "play_pressed")
	t.tip = {"id": HeroTips.VILLAGE}
	t.follow_tip()
	assert_signal_emitted(t, "village_pressed")


# ---------------------------------------------------------------- Scène 3D et écran de fin

func test_stage_shows_only_fruits_already_reached() -> void:
	SaveManager.best_rank = 7
	var m: Main = MainScene.instantiate()
	add_child_autofree(m)
	await wait_process_frames(3)
	var stage := m._stage
	assert_not_null(stage.mascot)
	assert_eq(stage.fruits[0].rank, 7, "le plus gros fruit en vedette")
	for f in stage.fruits:
		assert_lte(f.rank, 7)
	m.title.mascot_pressed.emit()
	assert_eq(stage.mascot.current_mood(), Mascot.Mood.CHEER, "elle réagit au toucher")
	m.show_village()
	await wait_process_frames(2)
	assert_false(is_instance_valid(stage), "une seule scène 3D à la fois")


func test_end_screen_shows_the_two_closest_missions() -> void:
	var a := [{"progress": 0, "target": 5}, {"progress": 4, "target": 5}, {"progress": 9, "target": 9}]
	assert_eq(GameOverScreen.missions_shown(a), [2, 1] as Array[int])
	assert_eq(GameOverScreen.missions_shown([]), [] as Array[int])
