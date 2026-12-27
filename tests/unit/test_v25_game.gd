extends GutTest
## V2-5 en vraie partie : fruit de saison, modes concernés, menu, village,
## fenêtre, décor ; et refonte : échelle des fruits, auvent, tas du menu.

const MainScene := preload("res://scenes/Main.tscn")
const SAVE := "user://test_v25_game_save.json"


func before_each() -> void:
	SaveManager.erase_files(SAVE)
	SaveManager.use_path(SAVE)
	var m := MockAds.new()
	m.manual = true
	m.interactive = false
	AdsManager.use_provider(m)
	Seasons.forced = &"tabaski"


func after_each() -> void:
	Seasons.forced = &""
	get_tree().paused = false
	Engine.time_scale = 1.0
	Locale.set_language("fr")
	SaveManager.erase_files(SAVE)


func after_all() -> void:
	SaveManager.use_path(SaveManager.DEFAULT_SAVE_PATH)


func _def() -> SeasonDef:
	return Seasons.config.get_def(&"tabaski")


func _game(mode: StringName = Game.MODE_CLASSIC) -> Game:
	SaveManager.games_played = 5
	var g := Game.new()
	g.mode = mode
	g.seed_value = 7
	if mode == Game.MODE_ORDER:
		g.order = Orders.get_def(0)
		g.order_index = 0
	g.juice_enabled = false
	add_child_autofree(g)
	await wait_physics_frames(2)
	return g


# ---------------------------------------------------------------- Partie

func test_season_fruit_replaces_the_star_fruit_and_is_counted() -> void:
	var g := await _game()
	watch_signals(g)
	var coins := Wallet.coins()
	g.specials.piece = SpecialsCore.JOKER
	assert_eq(g.held_def().id, &"pasteque")
	g._refresh_preview()
	g.spawn_fruit(4, Vector3(0, g.catalog.get_def(4).radius, 0))
	await wait_physics_frames(5)
	g.drop(0.0)
	await wait_seconds(1.6)
	assert_eq(g.fruits().size(), 1)
	assert_eq(g.fruits()[0].rank, 5, "même règle que la carambole")
	assert_signal_emit_count(g, "season_merged", 1)
	assert_eq(g.season_fruits, 1)
	assert_eq(Seasons.core.available(_def()), 1)
	assert_eq(Wallet.coins(), coins, "aucune pièce")


func test_no_season_fruit_in_challenge_orders_or_off_season() -> void:
	for mode in [Game.MODE_CHALLENGE, Game.MODE_ORDER]:
		var g := await _game(mode)
		assert_null(g.season, String(mode))
	Seasons.forced = &"aucune"
	var c := await _game()
	assert_null(c.season)
	assert_eq(c._special_def(SpecialsCore.JOKER).id, &"carambole")
	c.spawn_fruit(0, Vector3(0, 1, 0), SpecialsCore.JOKER)
	c.spawn_fruit(2, Vector3(0.3, 1.2, 0))
	await wait_physics_frames(20)
	assert_eq(c.season_fruits, 0)


## La saison ne change pas la suite des fruits (tirages à graine).
func test_season_keeps_the_seeded_sequence() -> void:
	var seqs := []
	for f in [&"tabaski", &"aucune"]:
		Seasons.forced = f
		var g := await _game()
		var s := []
		for i in 40:
			s.append([g.spawner.take(), g.specials.next_piece(0.9)])
		seqs.append(s)
	assert_eq(seqs[0], seqs[1])


# ---------------------------------------------------------------- Autoload

func test_build_only_current_season_and_survives_reload() -> void:
	watch_signals(Seasons)
	assert_true(Seasons.has_news(), "nouvelle saison")
	Seasons.mark_seen()
	assert_false(Seasons.has_news())
	Seasons.earn(Seasons.config.get_def(&"magal"), 50)
	assert_false(Seasons.build(&"magal"), "hors saison : pas de construction")
	Seasons.earn(_def(), _def().costs[0])
	assert_true(Seasons.has_news(), "bâtiment prêt")
	var total := Village.core.total()
	assert_true(Seasons.build(&"tabaski"))
	assert_signal_emitted(Seasons, "built")
	assert_eq(Village.core.total(), total, "niveaux du village inchangés")
	SaveManager.save_data()
	Seasons.load_state({})
	SaveManager.load_data()
	assert_eq(Seasons.core.level(&"tabaski"), 1)


func test_clock_moved_back_closes_the_season() -> void:
	Seasons.forced = &""
	var real := DailyRewards.clock
	DailyRewards.load_state({})
	var clock := FakeClock.new(SeasonCore.day_number("2027-05-10") * 86400 + 43200)
	DailyRewards.use_clock(clock)
	assert_true(Seasons.current() != null and Seasons.current().id == &"tabaski")
	assert_eq(Seasons.days_left(), 11)
	DailyRewards.core.guard.mark_seen(clock.now(), clock.ticks())
	clock.set_wall(SeasonCore.day_number("2027-05-08") * 86400)
	assert_null(Seasons.current(), "téléphone reculé dans la saison : fermée")
	DailyRewards.use_clock(real)
	DailyRewards.load_state({})


# ---------------------------------------------------------------- Écrans

func _title_at(h: int) -> TitleScreen:
	var vp := SubViewport.new()
	vp.size = Vector2i(1080, h)
	vp.disable_3d = true
	add_child_autofree(vp)
	var t := TitleScreen.new()
	vp.add_child(t)
	await wait_process_frames(3)
	return t


func test_title_offers_the_season_only_when_open() -> void:
	var t := await _title_at(1920)
	assert_true((t.open_gifts() as MenuHubPanel).rows.has(MenuHubPanel.SEASON))
	Seasons.forced = &"aucune"
	assert_false((t.open_gifts() as MenuHubPanel).rows.has(MenuHubPanel.SEASON), "rien hors saison")
	assert_null(t.open_season())


func test_season_panel_in_both_languages_then_build() -> void:
	Seasons.earn(_def(), _def().costs[0])
	for lang in ["en", "fr"]:
		Locale.set_language(lang)
		var t := await _title_at(1920)
		var p := t.open_season() as SeasonPanel
		await wait_process_frames(3)
		assert_eq(p.title_label.text, "Tabaski season" if lang == "en" else "Saison de la Tabaski")
		assert_lt(p.card.size.y, 1840.0)
		assert_lt(p.card.size.x, 1061.0)
		assert_not_null(p.build_button)
		if lang == "fr":
			p.build_button.pressed.emit()
			await wait_process_frames(2)
			assert_eq(Seasons.core.level(&"tabaski"), 1)
			assert_null(p.build_button, "plus assez de fruits")


func test_village_shows_season_building_and_tag() -> void:
	Seasons.core.levels[&"magal"] = 2
	Seasons.earn(_def(), _def().costs[0])
	var v := VillageScreen.new()
	add_child_autofree(v)
	await wait_process_frames(4)
	assert_true(v.scene.season_buildings[&"tabaski"].visible, "panneau du chantier")
	assert_true(v.scene.season_buildings[&"magal"].visible, "souvenir d'une autre saison")
	assert_false(v.scene.season_buildings[&"mangues"].visible)
	var screen := v.get_viewport().get_visible_rect()
	assert_true(screen.encloses(v.season_tag.get_global_rect()), "étiquette à l'écran")
	for id in v.tags:
		assert_false(v.season_tag.get_global_rect().intersects(v.tags[id].get_global_rect()), String(id))
	v.season_tag.pressed.emit()
	assert_not_null(v.season_panel)
	v.season_panel.build_button.pressed.emit()
	await wait_process_frames(2)
	assert_null(v.season_panel, "la fenêtre laisse voir la fête")
	assert_eq(v.scene.season_buildings[&"tabaski"].mesh, SeasonModels.mesh("tabaski_1"))


## Écran court : étiquettes de saison visibles, au-dessus de la fiche du coffre.
func test_season_tags_stay_above_the_chest_card() -> void:
	for h in [1920, 2160, 2400]:
		for s in Seasons.config.seasons:
			Seasons.forced = s.id
			var vp := SubViewport.new()
			vp.size = Vector2i(1080, h)
			add_child_autofree(vp)
			var v := VillageScreen.new()
			vp.add_child(v)
			await wait_process_frames(4)
			var r := v.season_tag.get_global_rect()
			assert_true(Rect2(0, 0, 1080, h).encloses(r), "%d %s" % [h, s.id])
			assert_lt(r.end.y, v._chest_card.get_global_rect().position.y, "%d %s" % [h, s.id])
			for id in v.tags:
				assert_false(r.intersects(v.tags[id].get_global_rect()), "%d %s / %s" % [h, s.id, id])


func test_market_decor_follows_the_season() -> void:
	var m := MarketScene.new()
	add_child_autofree(m)
	m.setup(load("res://data/visual.tres"))
	m.follow_ambiance_setting()
	assert_not_null(m.season_decor)
	assert_not_null(m.season_decor.get_node("Prop"))
	m.apply_season(null)
	assert_null(m.season_decor)


# ---------------------------------------------------------------- Refonte

func test_evolution_strip_tracks_progress_and_modes() -> void:
	SaveManager.best_rank = 4
	var g := await _game()
	var e := g.hud().evolution
	assert_eq(e.icons.size(), g.catalog.max_rank() + 1)
	assert_eq(e.target, 5, "premier fruit jamais atteint")
	g.max_rank_reached = 6
	g.fruit_discovered.emit(6)
	assert_eq(e.target, 7)
	assert_eq(e.icons[6].self_modulate, Color.WHITE)
	var o := await _game(Game.MODE_ORDER)
	assert_null(o.hud().evolution, "une Commande montre ses objectifs")
	assert_true(o.hud()._goal.visible)
	var r := await _game(Game.MODE_RUSH)
	assert_null(r.hud().evolution, "le Rush montre son chrono")


## Un nouveau jour de missions ne doit pas remplir la liste deux fois.
func test_missions_panel_lists_each_mission_once() -> void:
	Progression.add_xp(Progression.config.xp_for_level(6))
	Missions.core.active.clear()
	Missions.core.day = -1
	var p := MissionsPanel.new()
	add_child_autofree(p)
	await wait_process_frames(2)
	assert_eq(p.rows.size(), Missions.core.active.size())
	assert_eq(p.body.get_child_count(), Missions.core.active.size() + 1)
