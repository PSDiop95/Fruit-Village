extends SceneTree
## Captures V2-4 : titre, classement (hors ligne, connecté), sauvegarde en
## ligne (connexion, à jour, choix), réglages, fin de partie.
## Usage : Godot --path . --resolution 540x1200 -s tools/capture_v24.gd -- <dossier> [fr|en]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://captures_v24"
	DirAccess.make_dir_recursive_absolute(out)
	var save := root.get_node("SaveManager")
	save.erase_files("user://capture_v24_save.json")
	save.use_path("user://capture_v24_save.json")
	save.record_game(5166, 7)
	if args.size() > 1:
		save.set_setting(&"language", args[1])
	var social := root.get_node("Social")
	var boards := root.get_node("Leaderboards")
	var cloud := root.get_node("CloudSave")
	root.get_node("Wallet").earn(12345, &"game")
	boards.record(2480)
	boards.record(1200)
	for i in 5:
		boards.core.history.append({"w": boards.core.week - 1 - i, "s": [3120, 5166, 890, 2210, 1475][i]})
	var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(90)
	await _shot(out, "1_titre")
	main.title.open_ranking()
	await _frames(40)
	await _shot(out, "2_classement_hors_ligne")
	main.title.open_account()
	await _frames(40)
	await _shot(out, "3_sauvegarde_connexion")
	social.sign_in()
	await _frames(40)
	await _shot(out, "4_sauvegarde_ok")
	main.title.open_ranking()
	await _frames(40)
	await _shot(out, "5_classement")
	main.title.panel.close()
	main.title.open_settings()
	await _frames(40)
	await _shot(out, "6_reglages")
	main.title.open_settings().close()
	var other: Dictionary = {"core": {"best_score": 8420, "best_rank": 8, "games_played": 64, "settings": {}},
		"systems": {"wallet": {"coins": 2150, "earned": 9000, "spent": 6850}, "progression": {"xp": 5200},
		"village": {"levels": {"stall": 3, "well": 2}},
		"cloud": {"rev": "zz", "seen": ["zz"], "time": int(Time.get_unix_time_from_system()) - 90000}}}
	social.provider.cloud_text = load("res://scripts/meta/save_codec.gd").encode(other)
	cloud.sync()
	await _frames(40)
	await _shot(out, "7_choix")
	cloud.resolve(false)
	await _frames(90)
	await _shot(out, "8_recuperee")
	boards.core.best = 0
	main.start_game()
	await _frames(30)
	main.game.meta.drops = 3
	main.game.score = 640
	main.game._end_game()
	await _frames(60)
	if main.game._hud._over.offer_active():
		main.game._hud._over.decline_button.pressed.emit()
	await _frames(240)
	await _shot(out, "9_fin")
	print("CAPTURE_V24 ok -> %s" % out)
	quit()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(dir: String, file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(file + ".png"))
