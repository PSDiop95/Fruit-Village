class_name RushTimer
extends Control
## Chrono du Rush : gros chiffres et barre ; rouge et battant sur la fin.

var game: Game
var _time_label: Label
var _bar: ProgressBar
var _hint: Label
var _pulse: float = 0.0
var _full: float = 1.0


func bind(g: Game) -> void:
	game = g
	_full = g.rush.time_left
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(620, 150)
	pivot_offset = size * 0.5
	var icon := TextureRect.new()
	icon.texture = load("res://assets/ui/icons/rush.png")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size = Vector2(130, 130)
	icon.position = Vector2(90, -14)
	add_child(icon)
	_time_label = MetaUi.outlined("", 100, UiTheme.CREAM, 26)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_label.position = Vector2(200, -28)
	_time_label.size = Vector2(330, 110)
	add_child(_time_label)
	_bar = MetaUi.progress_bar(26, UiTheme.WAX_ORANGE)
	_bar.max_value = 1.0
	_bar.position = Vector2(60, 104)
	_bar.size = Vector2(500, 26)
	add_child(_bar)
	_hint = MetaUi.outlined("", 38, UiTheme.CREAM, 14)
	Loc.set_text(_hint, "RUSH_READY")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.position = Vector2(-90, 138)
	_hint.size = Vector2(800, 50)
	add_child(_hint)
	g.time_bonus.connect(func(_p: Vector3, _s: float) -> void: _pulse = 1.0)


func _process(delta: float) -> void:
	if game == null:
		return
	var t := game.rush.time_left
	var warn := game.rush.is_warning()
	_pulse = move_toward(_pulse, 0.0, delta * 3.0)
	var sec := ceili(t)
	_time_label.text = "%d:%02d" % [sec / 60, sec % 60]
	_time_label.add_theme_color_override("font_color",
		Color("ff5a3c") if warn else UiTheme.CREAM.lerp(Color("7be0ff"), _pulse))
	_bar.value = clampf(t / maxf(_full, 1.0), 0.0, 1.0)
	_hint.visible = not game.rush.running
	var beat := absf(sin(t * PI)) * 0.1 if warn else 0.0
	scale = Vector2.ONE * (1.0 + 0.12 * _pulse + beat)
