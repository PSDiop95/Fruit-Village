class_name SpeechBubble
extends Button
## Bulle de la mascotte : carte crème, pointe vers la gauche, texte sur
## plusieurs lignes. La hauteur suit le texte ; la pointe reste en place.

const TAIL := 34.0
const PAD := Vector2(26, 20)

var label: Label
var _tail_y: float = 0.0


func _init(width: float) -> void:
	focus_mode = Control.FOCUS_NONE
	size = Vector2(width, 100)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	label = MetaUi.label("", 38, UiTheme.INK, true)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_constant_override("line_spacing", -6)
	add_child(label)


func say(key: String, args: Array = []) -> void:
	Loc.set_text(label, key, args)
	_fit.call_deferred()


## Milieu de la bulle à la hauteur `y` (repère du parent).
func center_on(y: float) -> void:
	_tail_y = y
	_fit()


func _fit() -> void:
	var w := size.x - PAD.x * 2.0
	label.size = Vector2(w, 0)
	var font := label.get_theme_font("font")
	var h := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, w,
		label.get_theme_font_size("font_size")).y
	size.y = maxf(h + PAD.y * 2.0 + 6.0, 120.0)
	label.position = PAD
	label.size = Vector2(w, size.y - PAD.y * 2.0 - 6.0)
	position.y = _tail_y - size.y * 0.5
	pivot_offset = Vector2(0, size.y * 0.5)
	queue_redraw()


func _draw() -> void:
	var y := size.y * 0.5
	var tail := PackedVector2Array([Vector2(8, y - 24), Vector2(-TAIL, y + 12), Vector2(8, y + 26)])
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.CARD
	sb.set_corner_radius_all(40)
	sb.border_color = UiTheme.INK
	sb.set_border_width_all(6)
	sb.border_width_bottom = 12
	sb.shadow_color = Color(0.1, 0.05, 0.0, 0.3)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 8)
	sb.anti_aliasing = true
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	draw_colored_polygon(tail, UiTheme.CARD)
	draw_polyline(PackedVector2Array([tail[0] + Vector2(-5, 0), tail[1], tail[2] + Vector2(-5, 0)]), UiTheme.INK, 6.0, true)
