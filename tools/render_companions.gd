extends SceneTree
## Portraits des compagnons et des tenues (assets/ui/icons/) : des images fixes
## coûtent bien moins qu'une scène 3D par bouton.
##   godot --path . -s tools/render_companions.gd

const OUT := "res://assets/ui/icons/"
const PX := 320


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var cfg: CompanionsConfig = load("res://data/companions.tres")
	for d in cfg.companions:
		await _shot("comp_%s" % d.id, d.id, &"berger", 0.98, 1.36, false)
	for o in cfg.outfits:
		await _shot("tenue_%s" % o.id, &"singe", o.id, 0.86, 1.62, true)
	quit()


func _shot(file: String, companion: StringName, outfit: StringName, y: float, size: float, only_outfit: bool) -> void:
	var thumb: SubViewportContainer = load("res://scripts/ui/mascot_thumb.gd").new()
	thumb.companion = companion
	thumb.outfit = outfit
	thumb.size = Vector2(PX, PX)
	root.add_child(thumb)
	var vp: SubViewport = thumb._vp
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for c in vp.get_children():
		if c is Camera3D:
			c.size = size
			c.position.y = y
	if not only_outfit:
		for m in thumb.mascot._meshes:
			if String(m.name).begins_with("hat_") or String(m.name).begins_with("vest_"):
				m.visible = false
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + file + ".png"))
	thumb.queue_free()
