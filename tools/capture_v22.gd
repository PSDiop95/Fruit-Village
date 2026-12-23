extends SceneTree
## Captures V2-2 : menu, tutoriel, Fièvre, fruits magiques, Rush, fin de partie.
## Usage : Godot --path . --resolution 540x1200 -s tools/capture_v22.gd -- <dossier> [ambiance]

const SAVE := "user://capture_v22_save.json"

var main: Node
var out: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://captures_v22"
	DirAccess.make_dir_recursive_absolute(out)
	var save := root.get_node("SaveManager")
	save.erase_files(SAVE)
	save.use_path(SAVE)
	if args.size() > 1:
		save.set_setting(&"ambiance", int(args[1]))
	main = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(20)
	main.start_game()
	await _frames(70)
	await _shot("1_tutoriel")
	main.game.drop(-1.0)
	await _frames(40)
	await _shot("2_tutoriel_fusion")
	# Joueur régulier
	save.games_played = 12
	save.best_score = 900
	save.best_rank = 6
	var prog := root.get_node("Progression")
	prog.add_xp(prog.config.xp_for_level(6))
	root.get_node("Wallet").earn(130, &"capture")
	main.show_title()
	await _frames(100)
	if main.title.panel:
		main.title.panel.close()
	await _frames(20)
	await _shot("3_titre")
	main.title.open_feature(&"rush")
	await _frames(40)
	await _shot("4_rush_fenetre")
	main.start_game()
	await _frames(20)
	var g: Node = main.game
	_fill(g)
	await _frames(90)
	g.specials.piece = &"gold"
	g._refresh_preview()
	await _frames(12)
	await _shot("5_dore")
	g.fever.charge = g.fever.goal() - 1.0
	g.spawn_fruit(3, Vector3(-0.5, 4.6, 0)).set_gold(true)
	g.spawn_fruit(3, Vector3(-0.4, 5.6, 0))
	for i in 240:
		await process_frame
		if g.fever.is_active():
			break
	await _frames(14)
	await _shot("6_fievre")
	await _frames(60)
	await _shot("7_fievre_suite")
	g.specials.piece = &"joker"
	g._refresh_preview()
	g.special_ready.emit(&"joker")
	await _frames(30)
	await _shot("8_carambole")
	g._cooldown = 0.0
	g.drop(1.0)
	await _frames(60)
	g.specials.piece = &"bomb"
	g._refresh_preview()
	await _frames(10)
	g._cooldown = 0.0
	g.drop(0.3)
	for i in 300:
		await process_frame
		if g.fruits().all(func(f: Node) -> bool: return f.kind != &"bomb"):
			break
	await _frames(4)
	await _shot("9_explosion")
	g.spawn_fruit(10, Vector3(-0.6, 5.0, 0))
	g.spawn_fruit(10, Vector3(-0.5, 8.4, 0))
	for i in 240:
		await process_frame
		if g.juice()._baobab_t >= 0.0:
			break
	await _frames(75)
	await _shot("9b_baobab")
	await _frames(120)
	g.score = 850
	g._end_game()
	await _frames(170)
	await _shot("10_fin")
	g.hud()._finalize_and_show()
	await _frames(60)
	if g.hud().level_popup:
		g.hud().level_popup.queue_free()
	await _frames(10)
	await _shot("10b_recompenses")
	main.start_rush()
	await _frames(30)
	_fill(main.game)
	main.game.drop(0.0)
	await _frames(60)
	main.game.rush.time_left = 8.4
	await _frames(20)
	await _shot("11_rush")
	print("CAPTURE_V22 ok fps=%d" % Engine.get_frames_per_second())
	quit()


func _fill(g: Node) -> void:
	var ranks := [5, 3, 4, 2, 6, 1, 3, 0, 2, 4, 1, 5]
	for i in ranks.size():
		g.spawn_fruit(ranks[i], Vector3(-2.2 + 1.45 * (i % 4), 0.9 + 1.5 * (i / 4), 0))


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
