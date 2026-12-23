extends SceneTree
## Captures de Mon Village à plusieurs stades.
## Usage : Godot --path . --resolution 540x1200 -s tools/capture_village.gd -- <dossier> [ambiance]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://captures_village"
	DirAccess.make_dir_recursive_absolute(out)
	var save := root.get_node("SaveManager")
	save.erase_files("user://capture_village_save.json")
	save.use_path("user://capture_village_save.json")
	if args.size() > 1:
		save.set_setting(&"ambiance", int(args[1]))
	var village := root.get_node("Village")
	var wallet := root.get_node("Wallet")
	wallet.earn(35, &"capture")
	var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(20)
	village.core.last_time = int(Time.get_unix_time_from_system()) - 3 * 3600
	main.show_village()
	await _frames(60)
	await _shot(out, "village_0")
	var screen: Node = main.village
	wallet.earn(60_000, &"capture")
	var stops := {4: "village_1", 12: "village_2", 21: "village_3", 30: "village_4"}
	while not village.core.is_complete():
		var b: Resource = village.core.next_goal()
		village.build(b.id)
		if stops.has(village.core.total()):
			await _frames(6)
			await _shot(out, stops[village.core.total()] + "_fete")
			await _frames(330 if village.core.is_complete() else 200)
			await _shot(out, stops[village.core.total()])
			if village.core.total() == 21:
				screen.select(&"pirogue")
				await _frames(120)
				await _shot(out, "village_detail")
				screen.select(&"")
				await _frames(40)
	print("CAPTURE_VILLAGE ok fps=%d draw=%d tris=%d" % [Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	quit()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(dir: String, file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(file + ".png"))
