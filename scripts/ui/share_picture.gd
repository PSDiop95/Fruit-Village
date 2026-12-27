class_name SharePicture
extends SubViewport
## Image à partager, dessinée hors écran quand le joueur la demande : logo,
## photo du panier (vraie scène 3D, sans l'interface), plus gros fruit, score
## et invitation. Aussi la carte d'un fruit de l'album. Rien de personnel.

const SIZE := Vector2i(1080, 1440)
const PHOTO := Rect2(56, 432, 610, 816)
## Vue un peu plus large que la partie : la mascotte et le ciel entrent dans la photo.
const PHOTO_ZOOM := 1.1
const LOGO := "res://assets/branding/fruit-village-logo.png"

var _photo_vp: SubViewport
var _root: Control


func _init() -> void:
	size = SIZE
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_root = Control.new()
	_root.size = Vector2(SIZE)
	_root.theme = UiTheme.get_theme()
	add_child(_root)


## Partie terminée. `moment` : ShareText.moment(...).
static func of_game(game: Game, moment: String, host: Node) -> Image:
	var p := SharePicture.new()
	host.add_child(p)
	p._build_game(game, moment)
	return await p._render()


static func of_fruit(rank: int, host: Node) -> Image:
	var p := SharePicture.new()
	host.add_child(p)
	p._build_fruit(rank)
	return await p._render()


## Deux images de rendu : la photo 3D, puis la carte qui la contient.
func _render() -> Image:
	for i in 4:
		await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		queue_free()
		return Image.create(4, 4, false, Image.FORMAT_RGB8)
	await RenderingServer.frame_post_draw
	var img := get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	queue_free()
	return img


# ---------------------------------------------------------------- Partie

func _build_game(game: Game, moment: String) -> void:
	_background(Color("ffb52e"), Color("f0761d"))
	_logo(Rect2(250, 14, 580, 290))
	_banner(ShareText.headline_key(moment), Rect2(70, 292, 940, 116))

	# Les fruits grisés par la fin de partie reprennent leurs couleurs.
	for f in game.fruits():
		f.visual().set_gray(0.0)
	_photo_vp = SubViewport.new()
	_photo_vp.size = Vector2i(PHOTO.size)
	_photo_vp.world_3d = game.get_world_3d()
	_photo_vp.msaa_3d = Viewport.MSAA_4X
	_photo_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_photo_vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = game.camera().size * PHOTO_ZOOM
	_photo_vp.add_child(cam)
	# Bas du cadre en bas de la photo ; la mascotte et le ciel au-dessus.
	var h := cam.size * PHOTO.size.y / PHOTO.size.x
	cam.position = Vector3(0, h * 0.5 - 1.0, 20)
	cam.current = true
	var frame := _panel(PHOTO.grow(12), Color("8a4b22"), 40)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var photo := TextureRect.new()
	photo.texture = _photo_vp.get_texture()
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.position = Vector2(12, 12)
	photo.size = PHOTO.size
	frame.add_child(photo)

	# Plus gros fruit, à droite.
	var side := _panel(Rect2(700, 432, 330, 500), UiTheme.CREAM, 48)
	var thumb := FruitThumb.new()
	thumb.size = Vector2(290, 290)
	thumb.position = Vector2(20, 18)
	side.add_child(thumb)
	thumb.set_fruit(game.max_rank_reached)
	_text(side, "SHARE_BIGGEST", [], 34, UiTheme.INK_SOFT, Rect2(14, 312, 302, 70), false)
	_text(side, "%s", [Loc.fruit_name_key(game.catalog.get_def(game.max_rank_reached).id)], 58, UiTheme.INK,
		Rect2(14, 380, 302, 100), true)

	_score(MetaUi.format_int(game.score), Rect2(684, 950, 370, 290))
	_invite()


# ---------------------------------------------------------------- Fruit de l'album

func _build_fruit(rank: int) -> void:
	var def := Collection.catalog.get_def(rank)
	_background(Color("3fc0a6"), Color("16807c"))
	_logo(Rect2(250, 14, 580, 290))
	_banner("SHARE_HEAD_FRUIT", Rect2(70, 292, 940, 116))
	var box := _panel(Rect2(90, 440, 900, 810), UiTheme.CREAM, 60)
	var thumb := FruitThumb.new()
	thumb.size = Vector2(440, 440)
	thumb.position = Vector2(230, 24)
	box.add_child(thumb)
	thumb.set_fruit(rank)
	_text(box, "%s", [Loc.fruit_name_key(def.id)], 92, UiTheme.INK, Rect2(30, 464, 840, 120), true)
	_text(box, "%s", [Loc.data_key("LORE", def.id, "TEXT")], 40, UiTheme.INK_SOFT, Rect2(50, 590, 800, 200), false)
	_invite()


# ---------------------------------------------------------------- Pièces communes

func _background(top: Color, bottom: Color) -> void:
	var bg := Control.new()
	bg.size = Vector2(SIZE)
	_root.add_child(bg)
	bg.draw.connect(func() -> void:
		var s := bg.size
		bg.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
			PackedColorArray([top, top, bottom, bottom]))
		# Rayons derrière le logo.
		var c := Vector2(s.x * 0.5, 190)
		var ray := Color(1, 1, 1, 0.13)
		for i in 14:
			var a := TAU * i / 14.0
			bg.draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * 1500.0,
				c + Vector2.from_angle(a + TAU / 28.0) * 1500.0]), ray))


func _logo(r: Rect2) -> void:
	var t := TextureRect.new()
	t.texture = load(LOGO)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = r.position
	t.size = r.size
	_root.add_child(t)


func _panel(r: Rect2, color: Color, radius: int) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(7)
	sb.border_color = UiTheme.INK
	sb.shadow_color = Color(UiTheme.INK, 0.3)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 10)
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	_root.add_child(p)
	return p


func _banner(key: String, r: Rect2) -> void:
	var p := _panel(r, Awning.RED, 34)
	p.z_index = 1
	var l := _text(p, key, [], 62, Color.WHITE, Rect2(20, 0, r.size.x - 40, r.size.y - 6), true)
	l.add_theme_color_override("font_outline_color", UiTheme.INK)
	l.add_theme_constant_override("outline_size", 16)


func _score(text: String, r: Rect2) -> void:
	for line in [["%s", [text], 130, Rect2(r.position, Vector2(r.size.x, 170))],
			["SHARE_POINTS", [], 72, Rect2(r.position + Vector2(0, 160), Vector2(r.size.x, 100))]]:
		var l := _text(_root, line[0], line[1], line[2], Color("ffd84d"), line[3], true)
		l.add_theme_color_override("font_outline_color", UiTheme.INK)
		l.add_theme_constant_override("outline_size", 28)


func _invite() -> void:
	var p := _panel(Rect2(90, 1290, 900, 116), Color("3f9f3a"), 58)
	var l := _text(p, "SHARE_INVITE", [], 50, Color.WHITE, Rect2(24, 0, 852, 110), true)
	l.add_theme_color_override("font_outline_color", UiTheme.INK)
	l.add_theme_constant_override("outline_size", 14)


## Texte centré, réduit pour tenir dans `r` (une ligne si `display`).
func _text(parent: Node, key: String, args: Array, px: int, color: Color, r: Rect2, display: bool) -> Label:
	var l := Label.new()
	Loc.set_text(l, key, args)
	l.position = r.position
	l.size = r.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", px)
	parent.add_child(l)
	if display:
		l.add_theme_font_override("font", UiTheme.display_font())
		Awning.fit_title(l, r.size.x, px)
	else:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var f := l.get_theme_font("font")
		while px > 20 and f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px).y > r.size.y:
			px -= 2
		l.add_theme_font_size_override("font_size", px)
	l.size = r.size
	return l
