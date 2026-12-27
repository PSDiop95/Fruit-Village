class_name WoodDock
extends Control
## Comptoir du marché : planche de bois au bord arrondi, frise wax en haut.
## Porte les boutons du bas (menu et partie). Dessiné en code ; déborde sous
## la zone sûre pour couvrir la barre d'accueil des téléphones.

const RADIUS := 52
const FRIEZE := 34.0
const BLEED := 400.0
const WOOD := Color("8a4e27")
const WOOD_LIGHT := Color("a9652f")
const WOOD_DARK := Color("6b3a1c")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var r := Rect2(-6, 0, size.x + 12, size.y + BLEED)
	var sb := StyleBoxFlat.new()
	sb.bg_color = WOOD
	sb.corner_radius_top_left = RADIUS
	sb.corner_radius_top_right = RADIUS
	sb.border_color = UiTheme.INK
	sb.border_width_top = 6
	sb.shadow_color = Color(0.1, 0.05, 0.0, 0.35)
	sb.shadow_size = 22
	sb.shadow_offset = Vector2(0, -6)
	draw_style_box(sb, r)
	# Lisière claire puis frise de losanges.
	draw_line(Vector2(RADIUS, 11), Vector2(size.x - RADIUS, 11), WOOD_LIGHT, 7.0, true)
	var y := 38.0
	var h := FRIEZE * 0.5
	var n := maxi(int(size.x / 58.0), 1)
	var step := (size.x - RADIUS) / n
	for i in n:
		var c := Vector2(RADIUS * 0.5 + step * (i + 0.5), y)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-step * 0.42, 0), c + Vector2(0, -h),
			c + Vector2(step * 0.42, 0), c + Vector2(0, h)]), WaxBand.COLORS[i % WaxBand.COLORS.size()])
		draw_circle(c, 4.0, UiTheme.CREAM, true, -1.0, true)
	# Veines du bois.
	for k in 4:
		var ly := 84.0 + k * 62.0
		draw_line(Vector2(0, ly), Vector2(size.x, ly + (6.0 if k % 2 == 0 else -6.0)), Color(WOOD_DARK, 0.45), 4.0, true)
