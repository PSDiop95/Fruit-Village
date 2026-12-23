extends SceneTree
## Captures V2-3 : titre, boutique (avant / après achat), réglages, partie avec
## le panier indigo.
## Usage : Godot --path . --resolution 540x1200 -s tools/capture_v23.gd -- <dossier> [fr|en]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://captures_v23"
	DirAccess.make_dir_recursive_absolute(out)
	var save := root.get_node("SaveManager")
	save.erase_files("user://capture_v23_save.json")
	save.use_path("user://capture_v23_save.json")
	save.games_played = 5
	if args.size() > 1:
		save.set_setting(&"language", args[1])
	var iap := root.get_node("IAP")
	iap.provider.delay = 0.05
	var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	iap._start()
	await _frames(90)
	await _shot(out, "1_titre")
	main.title.open_shop()
	await _frames(40)
	await _shot(out, "2_boutique")
	iap.buy(&"fv_starter")
	await _frames(40)
	iap.buy(&"fv_no_ads")
	await _frames(40)
	await _shot(out, "3_boutique_acquis")
	main.title.panel.close()
	main.title.open_settings()
	await _frames(40)
	await _shot(out, "4_reglages")
	main.title.open_settings().close()
	main.start_game()
	await _frames(60)
	await _shot(out, "5_partie")
	print("CAPTURE_V23 ok -> %s" % out)
	quit()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(dir: String, file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(file + ".png"))
