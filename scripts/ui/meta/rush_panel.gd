class_name RushPanel
extends MetaModal
## V2-2 : fenêtre du Rush du marché (règle, record, lancer).

signal play_requested

var play_button: Button


func _init() -> void:
	super(MetaUi.feature_key(ProgressionCore.RUSH), 860.0)
	var icon := TextureRect.new()
	icon.texture = load("res://assets/ui/icons/rush.png")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(0, 240)
	body.add_child(icon)
	var info := MetaUi.tlabel("RUSH_INFO", [], 42)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(info)
	var best := MetaUi.tlabel("RUSH_BEST" if Rush.best > 0 else "RUSH_NO_BEST",
		[MetaUi.format_int(Rush.best)] if Rush.best > 0 else [], 52, UiTheme.WAX_ORANGE.darkened(0.2), true)
	best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(best)
	play_button = MetaUi.button("RUSH_PLAY", &"ButtonGreenBig", Vector2(620, 180),
		func() -> void: play_requested.emit(), 60)
	body.add_child(play_button)
