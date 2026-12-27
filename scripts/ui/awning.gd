class_name Awning
extends RefCounted
## Auvent d'étal : signature des fenêtres du jeu (V2-5). Toile rayée ton sur
## ton à festons, tendue sous une poutre, qui déborde un peu de la carte.
## Dessiné en code sur la carte elle-même (aucune texture, aucun nœud en plus).

## Bas de la toile, avant les festons (px depuis le haut de la carte).
const HEIGHT := 140.0
const SCALLOP := 30.0
const OVERHANG := 12.0
const TOP := -14.0
const BEAM := 26.0
const STRIPE := 92.0
const WOOD := Color("9a5a2c")

const ORANGE := Color("f08a24")
const GREEN := Color("2f9a5c")
const BLUE := Color("2f74c0")
const RED := Color("d9433a")
const INDIGO := Color("4a4fb0")
const TEAL := Color("1f9a98")
const GOLD := Color("e6a817")
const PINK := Color("d2477f")


## Pose l'auvent sur `card` (redessiné quand elle change de taille).
static func attach(card: Control, color: Color, height: float = HEIGHT) -> void:
	card.draw.connect(paint.bind(card, color, height))
	card.queue_redraw()


static func paint(c: Control, color: Color, height: float) -> void:
	var x0 := -OVERHANG
	var w := c.size.x + OVERHANG * 2.0
	var n := maxi(int(round(w / STRIPE)) | 1, 3)
	var sw := w / n
	var inset := 16.0  # toile plus étroite en haut : elle penche vers nous
	var top_w := (w - inset * 2.0) / n
	var outline := PackedVector2Array([Vector2(x0 + inset, TOP)])
	var stripes: Array[PackedVector2Array] = []
	for i in n:
		var a := x0 + sw * i
		var pts := PackedVector2Array([Vector2(x0 + inset + top_w * (i + 1), TOP), Vector2(x0 + inset + top_w * i, TOP)])
		for k in 11:
			var t := PI - PI * k / 10.0
			var p := Vector2(a + sw * 0.5 + cos(t) * sw * 0.5, height + sin(t) * SCALLOP)
			pts.append(p)
			outline.append(p)
		stripes.append(pts)
	outline.append(Vector2(x0 + w - inset, TOP))
	outline.append(outline[0])
	# Ombre de la toile sur la carte.
	for pts in stripes:
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(Vector2(clampf(p.x, 4.0, c.size.x - 4.0), p.y + (12.0 if p.y > TOP + 1.0 else 0.0)))
		c.draw_colored_polygon(sh, Color(UiTheme.INK, 0.16))
	for i in n:
		var base := color if i % 2 == 0 else color.lerp(Color.WHITE, 0.2)
		var cols := PackedColorArray()
		for p in stripes[i]:
			cols.append(base.lightened(0.1) if p.y <= TOP + 1.0 else base.darkened(0.06))
		c.draw_polygon(stripes[i], cols)
	c.draw_polyline(outline, UiTheme.INK, 6.0, true)
	# Poutre et ses deux chevilles.
	var beam := StyleBoxFlat.new()
	beam.bg_color = WOOD
	beam.set_corner_radius_all(int(BEAM * 0.5))
	beam.set_border_width_all(5)
	beam.border_color = UiTheme.INK
	c.draw_style_box(beam, Rect2(x0 + 2.0, TOP - BEAM * 0.5, w - 4.0, BEAM))
	for x in [x0 + 26.0, x0 + w - 26.0]:
		c.draw_circle(Vector2(x, TOP), 5.0, UiTheme.INK, true, -1.0, true)


## Bouton rond rouge à croix dessinée (fermer).
static func close_button(px: float = 100.0) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(px, px)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := TitleScreen.round_style(state)
		sb.bg_color = Color("e2473c").darkened(0.12 if state == "pressed" else 0.0)
		sb.shadow_size = 0
		sb.set_content_margin_all(0)
		b.add_theme_stylebox_override(state, sb)
	b.draw.connect(func() -> void:
		var m := b.size * 0.5 - Vector2(0, 3)
		var r := b.size.x * 0.17
		for s in [[18.0, UiTheme.INK], [11.0, Color.WHITE]]:
			b.draw_line(m - Vector2(r, r), m + Vector2(r, r), s[1], s[0], true)
			b.draw_line(m + Vector2(r, -r), m + Vector2(-r, r), s[1], s[0], true))
	return b


## Réduit la police d'un titre pour qu'il tienne sur une ligne (FR et EN).
static func fit_title(l: Label, width: float, px: int) -> void:
	var f := l.get_theme_font("font")
	var w := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 0.3
	l.add_theme_font_size_override("font_size", int(px * minf(1.0, width / maxf(w, 1.0))))
