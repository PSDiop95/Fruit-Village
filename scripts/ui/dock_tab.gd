class_name DockTab
extends Button
## Onglet de la barre du menu : grande icône 3D et nom dessous. `main` : onglet
## central mis en avant, dans un médaillon doré qui dépasse du comptoir.

const ICON := 118.0
const ICON_MAIN := 150.0
const LABEL_H := 50.0

var label: Label
var icon_rect: TextureRect
var main: bool
var locked: bool = false
var _key: String


func _init(key: String, icon_name: String, p_size: Vector2, p_main: bool = false) -> void:
	_key = key
	main = p_main
	size = p_size
	custom_minimum_size = p_size
	focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var px := ICON_MAIN if main else ICON
	icon_rect = TextureRect.new()
	icon_rect.name = "Icon"
	icon_rect.texture = load("res://assets/ui/icons/%s.png" % icon_name)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.position = Vector2((p_size.x - px) * 0.5, p_size.y - LABEL_H - px - (12.0 if main else 2.0))
	icon_rect.size = Vector2(px, px)
	add_child(icon_rect)
	label = MetaUi.outlined("", 36 if main else 32, UiTheme.BUTTON_TEXT, 11)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(0, p_size.y - LABEL_H - 2.0)
	label.size = Vector2(p_size.x, LABEL_H)
	add_child(label)
	TitleScreen._add_lock(self, icon_rect.position + Vector2(px - 44, px - 56), 58.0)
	set_level_required(0)


## Niveau requis encore à atteindre (0 : débloqué).
func set_level_required(level: int) -> void:
	locked = level > 0
	if locked:
		Loc.set_text(label, "META_LEVEL_SHORT", [level])
	else:
		Loc.set_text(label, _key)
	TitleScreen._set_locked(self, locked)


func badge_position() -> Vector2:
	return icon_rect.position + Vector2(icon_rect.size.x - 34.0, -8.0)


func _draw() -> void:
	if not main:
		return
	var c := icon_rect.position + icon_rect.size * 0.5
	var r := ICON_MAIN * 0.5 + 18.0
	draw_circle(c + Vector2(0, 10), r + 6.0, Color(0.1, 0.05, 0.0, 0.35), true, -1.0, true)
	draw_circle(c, r + 6.0, UiTheme.INK, true, -1.0, true)
	draw_circle(c, r, UiTheme.WAX_YELLOW, true, -1.0, true)
	draw_circle(c + Vector2(0, 5), r - 10.0, UiTheme.WAX_ORANGE, true, -1.0, true)
	draw_circle(c, r - 14.0, Color("8ed6f2"), true, -1.0, true)
	draw_arc(c, r - 5.0, PI * 1.1, PI * 1.6, 24, Color(1, 1, 1, 0.8), 6.0, true)
