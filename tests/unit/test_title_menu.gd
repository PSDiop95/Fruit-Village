extends GutTest
## Menu principal modernisé + listes défilantes au doigt (Succès, Commandes).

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
	var out: Array[Control] = [t.settings_button, t.play_button, t.challenge_button, t.orders_button,
		t.village_button, t.rush_button, t.shop_button, t.ranking_button]
	for f in t.feature_buttons:
		out.append(t.feature_buttons[f])
	return out


func test_layout_fits_every_ratio_without_overlap() -> void:
	for h in [1920, 2160, 2340, 2400]:
		var t := await _title_at(h)
		var screen := Rect2(Vector2.ZERO, Vector2(1080, h))
		var controls := _interactive(t)
		for c in controls:
			assert_true(screen.encloses(c.get_global_rect()), "%d : %s à l'écran" % [h, c.name])
		for i in controls.size():
			for j in range(i + 1, controls.size()):
				assert_false(controls[i].get_global_rect().intersects(controls[j].get_global_rect()),
					"%d : %s / %s sans chevauchement" % [h, controls[i], controls[j]])
		for f in t.feature_labels:
			assert_true(screen.encloses(t.feature_labels[f].get_global_rect()), "%d : libellé %s" % [h, f])
		assert_true(screen.encloses(t.village_label.get_global_rect()), "%d : libellé Mon Village" % h)
		assert_false(t.rush_button.get_global_rect().intersects(t.menu.get_global_rect()), "%d : Rush hors du panier" % h)
		assert_lt(t.logo.get_global_rect().end.y, t.play_button.get_global_rect().position.y)
		assert_lt(t.top_bar.get_global_rect().end.y, t.logo.get_global_rect().position.y + 1.0, "%d : logo sous la barre" % h)


func test_layout_hierarchy_matches_brief() -> void:
	var t := await _title_at(2400)
	var play := t.play_button.get_global_rect()
	var area := func(c: Control) -> float: return c.get_global_rect().get_area()
	for c in _interactive(t):
		if c != t.play_button:
			assert_gt(play.get_area(), area.call(c), "JOUER domine")
	assert_almost_eq(play.get_center().x, 540.0, 1.0, "JOUER centré")
	for b in [t.challenge_button, t.orders_button]:
		assert_gt(b.get_global_rect().position.y, play.end.y, "Défi / Commandes sous JOUER")
	assert_lt(t.challenge_button.get_global_rect().get_center().x, t.orders_button.get_global_rect().get_center().x)
	var s := t.settings_button.get_global_rect()
	assert_lt(s.get_center().x, 270.0, "Réglages en haut à gauche")
	assert_lt(s.get_center().y, 300.0)
	assert_gt(t.coins_pill.get_global_rect().get_center().x, 540.0, "pièces en haut à droite")
	assert_lt(t.coins_pill.get_global_rect().get_center().y, 300.0)
	for f in [ProgressionCore.MISSIONS, ProgressionCore.DAILY]:
		var r: Rect2 = t.feature_buttons[f].get_global_rect()
		assert_lt(r.get_center().x, 540.0, "%s en bas à gauche" % f)
		assert_gt(r.position.y, play.end.y)
	for f in [ProgressionCore.ACHIEVEMENTS, ProgressionCore.ALBUM]:
		var r: Rect2 = t.feature_buttons[f].get_global_rect()
		assert_gt(r.get_center().x, 540.0, "%s en bas à droite" % f)
	assert_gt(t.feature_buttons[ProgressionCore.ACHIEVEMENTS].get_global_rect().position.x,
		t.feature_buttons[ProgressionCore.ALBUM].get_global_rect().position.x, "Succès dans le coin")


func test_buttons_open_real_features_and_badges_follow_state() -> void:
	var m: Main = MainScene.instantiate()
	add_child_autofree(m)
	await wait_process_frames(3)
	var t := m.title
	if t.panel:
		t.panel.close()
	_level(5)
	await wait_process_frames(1)
	t.feature_buttons[ProgressionCore.MISSIONS].pressed.emit()
	assert_true(t.panel is MissionsPanel)
	t.feature_buttons[ProgressionCore.DAILY].pressed.emit()
	assert_true(t.panel is DailyPanel)
	t.feature_buttons[ProgressionCore.ALBUM].pressed.emit()
	assert_true(t.panel is AlbumPanel)
	t.feature_buttons[ProgressionCore.ACHIEVEMENTS].pressed.emit()
	assert_true(t.panel is AchievementsPanel)
	t.challenge_button.pressed.emit()
	assert_true(t.panel is ChallengePanel)
	t.orders_button.pressed.emit()
	assert_true(t.panel is OrdersPanel)
	t.panel.close()
	t.settings_button.pressed.emit()
	assert_true(t.settings_open())
	Achievements.core.add(&"merges", 1)
	Achievements.check()
	await wait_process_frames(1)
	assert_true(t._badges[ProgressionCore.ACHIEVEMENTS].visible, "pastille Succès")
	assert_eq(t._badges[ProgressionCore.CHALLENGE].visible, Challenge.can_play(), "pastille Défi")


func test_menu_in_english_and_locked_labels() -> void:
	var t := await _title_at(2400)
	Locale.set_language("en")
	await wait_process_frames(1)
	assert_eq(t.play_button.text, "Play")
	assert_eq(t.feature_labels[ProgressionCore.ACHIEVEMENTS].text, "Trophies")
	assert_eq(t.feature_labels[ProgressionCore.MISSIONS].text, "Lv. 2", "verrouillé : niveau requis")
	assert_eq(t.challenge_button.text, "Lv. 3")
	_level(5)
	await wait_process_frames(1)
	assert_eq(t.feature_labels[ProgressionCore.MISSIONS].text, "Missions")
	assert_eq(t.challenge_button.text, "Challenge")
	assert_eq(t.orders_button.text, "Orders")


func test_challenge_and_orders_same_width_fr_en() -> void:
	for lang in ["fr", "en"]:
		Locale.set_language(lang)
		var t := await _title_at(2400)
		var a := t.challenge_button.get_global_rect()
		var b := t.orders_button.get_global_rect()
		assert_almost_eq(a.size.x, b.size.x, 1.0, "%s : Défi et Commandes de même largeur" % lang)
		var basket := TitleScreen.basket_screen_rect(Vector2(1080, 2400))
		assert_true(basket.encloses(a.merge(b)), "%s : la rangée tient dans le panier" % lang)
