class_name OrdersPanel
extends MetaModal
## V2-1.2 : sélection des Commandes du marché. Liste défilante : numéro,
## objectifs, contraintes, étoiles ; verrouillée tant que la précédente n'a
## pas au moins une étoile. Étoiles dessinées (aucun glyphe : rendu identique).

signal order_selected(index: int)

var rows: Array[Button] = []
var stars_label: Label


func _init() -> void:
	super("FEATURE_ORDERS", 980.0)


func _ready() -> void:
	super()
	Orders.changed.connect(_rebuild)
	_rebuild()


func _rebuild() -> void:
	for c in body.get_children():
		c.queue_free()
	rows.clear()
	var core := Orders.core
	stars_label = MetaUi.tlabel("ORDERS_TOTAL_STARS", [core.total_stars(), core.count() * 3], 42,
		UiTheme.WAX_ORANGE, true)
	stars_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(stars_label)
	var scroll := TouchScroll.new()
	scroll.custom_minimum_size = Vector2(900, 1100)
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for i in core.count():
		var o: OrderDef = Orders.config.orders[i]
		var open := core.is_unlocked(i)
		var b := Button.new()
		b.theme_type_variation = &"ButtonCream"
		b.custom_minimum_size = Vector2(860, 150)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 34)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.clip_text = true
		if open:
			Loc.set_text(b, "ORDERS_ROW", [i + 1, OrdersPanel.objectives_text.bind(o)])
			b.pressed.connect(func() -> void: order_selected.emit(i))
			var stars := OrdersPanel.star_row(core.stars_of(o.id), 40.0)
			stars.position = Vector2(860 - 170, 14)
			b.add_child(stars)
		else:
			Loc.set_text(b, "ORDERS_ROW_LOCKED", [i + 1])
			b.disabled = true
			b.add_theme_stylebox_override("disabled", _locked_style())
			b.icon = load("res://assets/ui/icons/cadenas.png")
			b.add_theme_constant_override("icon_max_width", 64)
			b.add_theme_constant_override("h_separation", 18)
			b.add_theme_color_override("icon_disabled_color", Color.WHITE)
			b.add_theme_color_override("font_disabled_color", UiTheme.INK_SOFT)
		list.add_child(b)
		rows.append(b)


## Commande verrouillée : planchette claire, comme les sections.
static func _locked_style() -> StyleBox:
	var sb := UiTheme.get_theme().get_stylebox("panel", "PanelSection").duplicate() as StyleBoxFlat
	sb.content_margin_left = 34
	return sb


## Rangée de 3 étoiles dessinées : `n` pleines.
static func star_row(n: int, px: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px * 3.4, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta(&"stars", n)
	c.draw.connect(func() -> void:
		for k in 3:
			var center := Vector2(px * 0.5 + k * px * 1.15, px * 0.5)
			var pts := PackedVector2Array()
			for j in 10:
				var r := px * (0.5 if j % 2 == 0 else 0.22)
				var a := -PI / 2.0 + j * PI / 5.0
				pts.append(center + Vector2(cos(a), sin(a)) * r)
			c.draw_colored_polygon(pts, UiTheme.WAX_YELLOW if k < n else Color(0.85, 0.8, 0.7))
			pts.append(pts[0])
			c.draw_polyline(pts, UiTheme.INK, 3.0, true))
	return c


## Texte d'un objectif (réutilise les libellés des missions du jour).
static func objective_text(o: OrderDef, i: int) -> String:
	var kind: int = o.objective_kinds[i]
	var target: int = o.objective_targets[i]
	var key := "MISSION_KIND_%s" % MissionDef.Kind.keys()[kind]
	if kind == MissionDef.Kind.CREATE_RANK:
		return Loc.plural(key, target, [target, Loc.fruit_name_of(o.rank_of(i))])
	return Loc.plural(key, target)


## Objectifs + contraintes, une ligne.
static func objectives_text(o: OrderDef) -> String:
	var parts := PackedStringArray()
	for i in o.objective_count():
		parts.append(objective_text(o, i))
	parts.append(Loc.f("ORDER_MAX_DROPS", [o.max_drops]))
	if o.no_powerups:
		parts.append(Loc.t("ORDER_NO_POWERUPS"))
	if o.no_danger:
		parts.append(Loc.t("ORDER_NO_DANGER"))
	return " · ".join(parts)


## Ligne de progression en partie (HUD) : objectifs x/y + lâchers restants.
static func progress_text(run: OrderRun) -> String:
	var parts := PackedStringArray()
	for i in run.order.objective_count():
		var t := run.order.objective_targets[i]
		var shown := mini(run.progress[i], t)
		var label := ""
		match run.order.objective_kinds[i]:
			MissionDef.Kind.CREATE_RANK: label = Loc.fruit_name_of(run.order.rank_of(i))
			MissionDef.Kind.COMBOS: label = Loc.t("ORDER_SHORT_COMBOS")
			MissionDef.Kind.MERGES: label = Loc.t("ORDER_SHORT_MERGES")
			MissionDef.Kind.SCORE_SINGLE: label = Loc.t("ORDER_SHORT_POINTS")
		parts.append("%s%d/%d %s" % ["✓ " if run.objective_done(i) else "", shown, t, label])
	parts.append(Loc.f("ORDER_DROPS_LEFT", [run.drops_left()]))
	if run.failed_constraint():
		parts.append(Loc.t("ORDER_DANGER_FAILED"))
	return " · ".join(parts)
