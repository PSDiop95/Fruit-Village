extends SceneTree
## Icônes 2D des 11 fruits (échelle des fruits du HUD) : assets/ui/fruits/<rang>.png.
## Usage : Godot --path . -s tools/render_fruit_icons.gd -- [dossier]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "res://assets/ui/fruits"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	FruitModels.set_quality(2)
	var host := Control.new()
	root.add_child(host)
	for rank in (FruitCatalogNames.CATALOG as FruitCatalog).max_rank() + 1:
		var t := FruitThumb.new()
		t.size = Vector2(192, 192)
		host.add_child(t)
		t.set_fruit(rank)
		t.set_process(false)
		t._visual.hide_halo()
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := (t.get_child(0) as SubViewport).get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(96, 96, Image.INTERPOLATE_LANCZOS)
		img.save_png(out.path_join("%d.png" % rank))
		t.queue_free()
	print("FRUIT_ICONS ok -> %s" % out)
	quit()
