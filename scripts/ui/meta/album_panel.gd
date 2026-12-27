class_name AlbumPanel
extends MetaModal
## Album des fruits : 11 cartes (silhouette tant que le fruit n'a jamais été
## créé). Une carte débloquée ouvre sa fiche : modèle 3D qui tourne, noms
## FR / EN / wolof, anecdote, partage.

var cards: Array[Button] = []
var detail: FruitCard
## V2-1 : carte spéciale « Moment Baobab » et tampons des Commandes.
var baobab_card: Button
var baobab_detail: MetaModal
var stamps: Array[Control] = []


func _init() -> void:
	super("FEATURE_ALBUM", 1000.0)


func _ready() -> void:
	super()
	var cat: FruitCatalog = Collection.catalog
	var progress := MetaUi.tlabel("ALBUM_PROGRESS", [Collection.count(), cat.count()], 44,
		UiTheme.INK_SOFT, true)
	body.add_child(progress)
	if Collection.gold_unlocked():
		body.add_child(MetaUi.tlabel("ALBUM_COMPLETE", [], 38, Color("b8860b"), true))
	else:
		body.add_child(MetaUi.tlabel("ALBUM_GOAL", [], 34, UiTheme.INK_SOFT))
	# Rangées de 4 centrées (la dernière, incomplète, reste au milieu).
	var row: HBoxContainer
	for r in cat.count():
		if r % 4 == 0:
			row = HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 10)
			body.add_child(row)
		var b := _card(r)
		row.add_child(b)
		cards.append(b)
	baobab_card = _baobab_card()
	row.add_child(baobab_card)
	_stamps_section()


func _baobab_card() -> Button:
	var found := Collection.has_special(Collection.BAOBAB)
	var b := Button.new()
	b.theme_type_variation = &"ButtonRound"
	b.custom_minimum_size = Vector2(180, 214)
	b.disabled = not found
	var icon := AlbumPanel.baobab_icon(130.0, found)
	icon.position = Vector2(25, 14)
	b.add_child(icon)
	var name := MetaUi.tlabel("ALBUM_BAOBAB_NAME" if found else "???", [], 28, UiTheme.INK, true)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.position = Vector2(4, 150)
	name.size = Vector2(172, 60)
	b.add_child(name)
	b.pressed.connect(open_baobab)
	return b


func open_baobab() -> MetaModal:
	if not Collection.has_special(Collection.BAOBAB):
		return null
	baobab_detail = MetaModal.new("ALBUM_BAOBAB_NAME", 860.0)
	var holder := CenterContainer.new()
	holder.add_child(AlbumPanel.baobab_icon(260.0, true))
	baobab_detail.body.add_child(holder)
	var lore := MetaUi.tlabel("ALBUM_BAOBAB_LORE", [], 40)
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore.custom_minimum_size = Vector2(760, 0)
	baobab_detail.body.add_child(lore)
	add_child(baobab_detail)
	return baobab_detail


## Tampons du marché : une pastille par commande (livrée = couleur, 3 étoiles = or).
func _stamps_section() -> void:
	stamps.clear()
	var orders := Orders.config.orders
	body.add_child(MetaUi.tlabel("ALBUM_STAMPS", [Collection.stamp_count(), orders.size()], 40,
		UiTheme.INK_SOFT, true))
	var row: HBoxContainer
	for i in orders.size():
		if i % 10 == 0:
			row = HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 8)
			body.add_child(row)
		var s := AlbumPanel.stamp(i + 1, Orders.core.stars_of(orders[i].id), 76.0)
		row.add_child(s)
		stamps.append(s)


## Pastille de tampon : numéro ; gris si non livrée, wax si livrée, or à 3 étoiles.
static func stamp(number: int, stars: int, px: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta(&"stars", stars)
	c.draw.connect(func() -> void:
		var col := Color(0.8, 0.76, 0.68)
		if stars >= 3:
			col = Color("d4a017")
		elif stars > 0:
			col = UiTheme.WAX_ORANGE
		c.draw_circle(Vector2(px, px) * 0.5, px * 0.46, col)
		c.draw_arc(Vector2(px, px) * 0.5, px * 0.46, 0.0, TAU, 32, UiTheme.INK, 3.0, true)
		var font := UiTheme.display_font()
		var txt := str(number)
		var fs := int(px * 0.42)
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(font, Vector2((px - w) * 0.5, px * 0.64), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			UiTheme.CREAM if stars > 0 else UiTheme.INK_SOFT))
	return c


## Baobab dessiné (tronc + houppier) ; silhouette sombre tant que non découvert.
static func baobab_icon(px: float, found: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var trunk := Color("8b5a2b") if found else Color(0.5, 0.38, 0.27)
		var leaf := Color("4f8a3c") if found else Color(0.58, 0.46, 0.34)
		c.draw_colored_polygon(PackedVector2Array([Vector2(px * 0.36, px), Vector2(px * 0.64, px),
			Vector2(px * 0.58, px * 0.42), Vector2(px * 0.42, px * 0.42)]), trunk)
		for k in [[0.3, 0.32, 0.2], [0.5, 0.24, 0.24], [0.7, 0.32, 0.2], [0.5, 0.4, 0.18]]:
			c.draw_circle(Vector2(px * k[0], px * k[1]), px * k[2], leaf))
	return c


func _card(rank: int) -> Button:
	var found := Collection.has(rank)
	var b := Button.new()
	b.theme_type_variation = &"ButtonRound"
	b.custom_minimum_size = Vector2(180, 214)
	b.disabled = not found
	if not found:
		var sb := UiTheme.get_theme().get_stylebox("panel", "PanelSection").duplicate() as StyleBoxFlat
		sb.set_corner_radius_all(44)
		b.add_theme_stylebox_override("disabled", sb)
	var thumb := FruitThumb.new()
	thumb.position = Vector2(20, 10)
	thumb.size = Vector2(140, 140)
	# Silhouette : le modèle teinté en sombre, sans halo.
	thumb.silhouette = not found
	b.add_child(thumb)
	thumb.set_fruit(rank)
	var name := MetaUi.tlabel(String(Loc.fruit_name_key(Collection.catalog.get_def(rank).id))
		if found else "???", [], 28, UiTheme.INK, true)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.position = Vector2(4, 150)
	name.size = Vector2(172, 60)
	b.add_child(name)
	b.pressed.connect(open_card.bind(rank))
	return b


func open_card(rank: int) -> FruitCard:
	if not Collection.has(rank):
		return null
	detail = FruitCard.new(rank)
	add_child(detail)
	return detail
