class_name SeasonPanel
extends MetaModal
## V2-5 : saison en cours. Fruit limité, jours restants, bâtiment souvenir à
## monter avec les fruits de saison (jamais avec des pièces).

## Le joueur veut voir le bâtiment (bouton masqué si `from_village`).
signal village_requested

const WIDTH := 940.0

var def: SeasonDef
var from_village: bool = false
var build_button: Button
var progress: ProgressBar


func _init(p_def: SeasonDef, p_from_village: bool = false) -> void:
	def = p_def
	from_village = p_from_village
	super(Seasons.key(def.id, "NAME"), WIDTH, [def.accent, "season_%s" % def.id])


func _ready() -> void:
	super()
	Seasons.mark_seen()
	Seasons.changed.connect(_rebuild)
	_rebuild()


func _rebuild() -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	build_button = null
	progress = null
	var left := Label.new()
	var days := Seasons.days_left()
	if days > 1:
		Loc.set_text(left, "SEASON_DAYS_LEFT", [days])
	else:
		Loc.set_text(left, "SEASON_LAST_DAY")
	left.add_theme_font_override("font", UiTheme.display_font())
	left.add_theme_font_size_override("font_size", 40)
	left.add_theme_color_override("font_color", UiTheme.WAX_ORANGE.darkened(0.12))
	left.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(left)
	_text(body, MetaUi.tlabel(Seasons.key(def.id, "DESC"), [], 38, UiTheme.INK_SOFT), true)

	# Le fruit et sa règle.
	var fruit := _section()
	fruit.add_child(_thumb("res://assets/ui/icons/season_%s.png" % def.id, 170))
	var how := MetaUi.tlabel("SEASON_HOW", [StringName(Seasons.key(def.id, "FRUIT"))], 36)
	_text(fruit, how, false)

	# Le bâtiment souvenir.
	var core := Seasons.core
	var sec := _section()
	sec.add_child(_thumb("res://assets/ui/icons/village.png", 150))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 8)
	sec.add_child(col)
	col.add_child(MetaUi.tlabel("SEASON_BUILDING_LEVEL",
		[StringName(Seasons.key(def.id, "BUILDING")), core.level(def.id), def.max_level()], 40, UiTheme.INK, true))
	if core.is_max(def):
		_text(col, MetaUi.tlabel("SEASON_DONE", [], 36, UiTheme.WAX_GREEN, true), false)
	else:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		col.add_child(row)
		progress = MetaUi.progress_bar(34, def.accent)
		progress.max_value = core.next_cost(def)
		progress.value = mini(core.available(def), core.next_cost(def))
		progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(progress)
		row.add_child(MetaUi.label("%d/%d" % [core.available(def), core.next_cost(def)], 38, UiTheme.INK, true))
		_text(col, MetaUi.tlabel("SEASON_KEEP", [], 32, UiTheme.INK_SOFT), false)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 18)
	body.add_child(actions)
	if core.can_build(def):
		build_button = MetaUi.button("SEASON_BUILD", &"ButtonGreen", Vector2(400, 124),
			func() -> void: Seasons.build(def.id), 48)
		actions.add_child(build_button)
	if not from_village:
		actions.add_child(MetaUi.button("SEASON_SEE_VILLAGE", &"ButtonCream", Vector2(380, 124),
			func() -> void: village_requested.emit(), 38))
	actions.visible = actions.get_child_count() > 0
	UiJuice.bounce_all(actions)


func _section() -> HBoxContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = &"PanelSection"
	body.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	p.add_child(row)
	return row


static func _thumb(path: String, px: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	return t


static func _text(parent: Control, l: Label, centered: bool) -> void:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if centered:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
