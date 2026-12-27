extends GutTest
## Compagnons : possession, achat, sauvegarde, capacités (une par partie).

const CONFIG: CompanionsConfig = preload("res://data/companions.tres")
var _path := "user://test_companions.save"


func before_each() -> void:
	SaveManager.erase_files(_path)
	SaveManager.use_path(_path)


func after_each() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	SaveManager.erase_files(_path)


func _core() -> CompanionsCore:
	return CompanionsCore.new(CONFIG)


func _game(id: StringName, mode: StringName = Game.MODE_CLASSIC) -> Game:
	Companions.core.owned.append(id)
	Companions.core.select(id)
	var g := Game.new()
	g.seed_value = 7
	g.mode = mode
	add_child_autofree(g)
	await wait_process_frames(2)
	return g


func test_config_is_complete() -> void:
	assert_eq(CONFIG.companions[0].price, 0, "le premier est offert")
	assert_eq(CONFIG.outfits[0].price, 0)
	var powers := {}
	for d in CONFIG.companions:
		powers[d.power] = true
		assert_true(ResourceLoader.exists(d.model), d.model)
		for s in ["NAME", "POWER", "DESC"]:
			assert_ne(Loc.t(d.key(s)), d.key(s))
	assert_eq(powers.size(), CONFIG.companions.size(), "une capacité différente par animal")
	for o in CONFIG.outfits:
		assert_ne(Loc.t(o.name_key()), o.name_key())


func test_new_player_has_the_free_ones() -> void:
	var c := _core()
	c.from_dict({})
	assert_eq(c.companion().id, &"singe")
	assert_eq(c.outfit().id, &"berger")
	assert_false(c.select(&"lion"), "pas choisi sans achat")
	assert_false(c.affordable(100))
	assert_true(c.affordable(600))


func test_grant_selects_and_round_trips() -> void:
	var c := _core()
	assert_true(c.grant(&"lion"))
	assert_false(c.grant(&"lion"), "une seule fois")
	assert_false(c.grant(&"licorne"))
	assert_true(c.grant_outfit(&"roi"))
	var d := _core()
	d.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(d.companion().id, &"lion")
	assert_eq(d.outfit().id, &"roi")


func test_damaged_or_newer_save() -> void:
	var c := _core()
	c.from_dict({"owned": ["dragon", 3, "lion", "lion"], "companion": "dragon", "outfits": "x"})
	assert_eq(c.companion().id, &"singe", "choix inconnu : le singe")
	assert_eq(c.to_dict()["owned"], ["dragon", "lion"], "achat inconnu conservé")


func test_buy_spends_once_and_is_saved() -> void:
	assert_false(Companions.buy(&"perroquet"), "sans pièces")
	Wallet.earn(2000)
	var before := Wallet.coins()
	assert_true(Companions.buy(&"perroquet"))
	assert_eq(Wallet.coins(), before - CONFIG.get_companion(&"perroquet").price)
	assert_false(Companions.buy(&"perroquet"))
	SaveManager.load_data()
	assert_eq(Companions.companion().id, &"perroquet")


func test_cloud_never_merges_purchases() -> void:
	var a := {"systems": {"wallet": {"coins": 10}}}
	var b := {"systems": {"companions": {"owned": ["lion"]}}}
	var out := SaveMerge.combine(a, b, IAP.config)
	assert_false(out["systems"].has("companions"), "achat en pièces : suit sa partie")
	assert_ne(SaveMerge.fingerprint(a), SaveMerge.fingerprint(
		{"systems": {"wallet": {"coins": 10}, "companions": {"owned": ["lion"]}}}))


func test_pure_rules() -> void:
	assert_eq(CompanionsCore.mimic_rank([1, 7, 3] as Array[int], 2, 5), 5, "plafonné")
	assert_eq(CompanionsCore.mimic_rank([1, 2] as Array[int], 2, 5), -1, "rien de mieux")
	assert_eq(CompanionsCore.smallest([4, 0, 2, 0] as Array[int], 3), [1, 3, 2] as Array[int])


func test_ability_once_per_game() -> void:
	var g := await _game(&"singe")
	assert_false(g.powerups.can_use_ability(), "panier vide")
	g.spawn_fruit(3, Vector3(0, 1, 0))
	g.spawn_fruit(1, Vector3(1, 6, 0))
	watch_signals(g.powerups)
	assert_true(g.powerups.use_ability())
	assert_eq(g.fruits().size(), 1)
	assert_eq(g.fruits()[0].rank, 3, "le plus haut est cueilli")
	assert_false(g.powerups.use_ability(), "une seule fois")
	assert_signal_emit_count(g.powerups, "ability_used", 1)
	g.revive()
	assert_false(g.powerups.can_use_ability(), "« Continuer » ne la rend pas")


func test_elephant_takes_the_smallest() -> void:
	var g := await _game(&"elephant")
	for i in 7:
		g.spawn_fruit(i, Vector3(-3.0 + i, 2, 0))
	assert_true(g.powerups.use_ability())
	var left := g.fruits().map(func(f: Fruit) -> int: return f.rank)
	left.sort()
	assert_eq(left, [5, 6])


func test_parrot_copies_the_biggest() -> void:
	var g := await _game(&"perroquet")
	assert_false(g.powerups.can_use_ability())
	g.spawn_fruit(8, Vector3(0, 2, 0))
	assert_true(g.powerups.use_ability())
	assert_eq(g.spawner.current(), 5)


func test_turtle_holds_the_overflow() -> void:
	var g := await _game(&"tortue")
	assert_true(g.powerups.use_ability())
	var f := g.spawn_fruit(4, Vector3(0, g.config.danger_line_y, 0))
	f.age = 10.0
	g._check_danger(g.config.danger_game_over_time + 1.0)
	assert_false(g.is_over, "au calme")
	g.calm_left = 0.0
	g._check_danger(0.1)
	g._check_danger(g.config.danger_game_over_time + 1.0)
	assert_true(g.is_over, "la protection a une fin")


func test_lion_shakes() -> void:
	var g := await _game(&"lion")
	g.spawn_fruit(2, Vector3(0, 1, 0))
	watch_signals(g)
	assert_true(g.powerups.use_ability())
	assert_signal_emitted(g, "basket_shaken")


func test_no_ability_outside_classic() -> void:
	for mode in [Game.MODE_CHALLENGE, Game.MODE_RUSH]:
		var g := await _game(&"tortue", mode)
		assert_false(g.powerups.use_ability(), String(mode))


# ---------------------------------------------------------------- Écran, guide

func test_panel_tries_then_buys() -> void:
	Wallet.earn(700)
	var p := CompanionsPanel.new()
	add_child_autofree(p)
	await wait_process_frames(2)
	p._pick_companion(CONFIG.get_companion(&"lion"))
	assert_true(p.action.disabled, "trop cher")
	assert_eq(p.thumb.mascot.companion_id, &"lion", "essayé quand même")
	assert_eq(Companions.companion().id, &"singe")
	p._pick_outfit(CONFIG.get_outfit(&"pecheur"))
	assert_false(p.action.disabled)
	p.action.pressed.emit()
	assert_eq(Companions.outfit().id, &"pecheur")
	assert_eq(Wallet.coins(), 100)


func test_every_companion_has_the_same_skeleton_and_wears_outfits() -> void:
	var vc: VisualConfig = load("res://data/visual.tres")
	for d in CONFIG.companions:
		for o in CONFIG.outfits:
			var m := Mascot.create(vc, load("res://data/juice.tres"), d.id, o.id)
			assert_eq(m._parts.size(), 6 + Mascot.FACE_PARTS.size(), String(d.id))
			assert_not_null(m.find_child("hat_%s" % o.id, true, false), "%s / %s" % [d.id, o.id])
			assert_not_null(m.find_child("vest_%s" % o.id, true, false))
			m.free()


func test_first_game_is_guided_step_by_step() -> void:
	var g := await _game(&"singe")
	var t := g.hud().tutorial
	assert_not_null(t)
	assert_eq(t.step, TutorialHint.Step.DRAG)
	assert_true(t._swipe.visible, "la main montre le geste")
	g.drop(0.0)
	assert_eq(t.step, TutorialHint.Step.MERGE)
	g.merged.emit(1, Vector3.ZERO, 3, 1)
	assert_eq(t.step, TutorialHint.Step.CHAIN)
	t._process(TutorialHint.CHAIN_TIME + 1.0)
	assert_eq(t.step, TutorialHint.Step.POWER)
	assert_eq(t._pointer.target, g.hud().powerup_bar.ability_button)
	g.powerups.use_ability()
	assert_eq(t.step, TutorialHint.Step.DONE)


func test_village_guide_leads_to_the_first_building() -> void:
	assert_false(VillageGuide.wanted(), "d'abord une partie")
	SaveManager.record_game(100, 2)
	Wallet.earn(50)
	assert_true(VillageGuide.wanted())
	var v := VillageScreen.new()
	add_child_autofree(v)
	await wait_process_frames(2)
	assert_eq(v.guide._pointer.target, v.tags[&"marche"])
	v.select(&"marche")
	await wait_process_frames(2)
	assert_eq(v.guide._pointer.target, v.build_button)
	assert_true(Village.build(&"marche"))
	assert_null(v.guide._pointer.target)
	assert_false(VillageGuide.wanted())
