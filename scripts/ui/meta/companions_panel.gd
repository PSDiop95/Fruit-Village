class_name CompanionsPanel
extends MetaModal
## Compagnons et tenues : aperçu vivant en haut, deux rangées de vignettes, un
## bouton. Toucher ce qu'on possède le choisit ; le reste s'essaie avant l'achat.

const WIDTH := 1000.0
const TILE := 150.0
const STAGE_H := 430.0

var thumb: MascotThumb
var action: Button
var coins_pill: PanelContainer
var tiles: Dictionary = {}  # id -> Button
var companion: CompanionDef
var outfit: OutfitDef
## Vignette touchée en dernier : c'est elle que le bouton achète.
var on_outfit: bool = false
var _name: Label
var _power: Label
var _desc: Label


func _init() -> void:
	super("FEATURE_COMPANIONS", WIDTH)
	companion = Companions.companion()
	outfit = Companions.outfit()
	body.add_theme_constant_override("separation", 14)
	var stage := HBoxContainer.new()
	stage.custom_minimum_size = Vector2(0, STAGE_H)
	stage.add_theme_constant_override("separation", 10)
	body.add_child(stage)
	thumb = MascotThumb.new()
	thumb.custom_minimum_size = Vector2(430, STAGE_H)
	stage.add_child(thumb)
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 8)
	stage.add_child(side)
	coins_pill = MetaUi.coin_pill(Wallet.coins(), 42)
	coins_pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	side.add_child(coins_pill)
	_name = MetaUi.label("", 58, UiTheme.INK, true)
	side.add_child(_name)
	_power = MetaUi.label("", 40, UiTheme.WAX_ORANGE.darkened(0.2), true)
	_power.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_power)
	_desc = MetaUi.label("", 35, UiTheme.INK_SOFT)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(0, 150)
	side.add_child(_desc)
	_row("COMPANIONS_ANIMALS", Companions.config.companions, _pick_companion)
	_row("COMPANIONS_OUTFITS", Companions.config.outfits, _pick_outfit)
	action = MetaUi.button("", &"ButtonGreen", Vector2(620, 122), _on_action, 48)
	action.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(action)


func _ready() -> void:
	super()
	Companions.changed.connect(refresh)
	Wallet.coins_changed.connect(_on_coins)
	refresh()
	thumb.react(Mascot.Mood.WAVE)


func _row(title: String, defs: Array, pick: Callable) -> void:
	body.add_child(MetaUi.tlabel(title, [], 38, UiTheme.INK, true))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	for d in defs:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		row.add_child(col)
		var b := Button.new()
		b.name = "Tile"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(TILE, TILE)
		b.icon = d.portrait
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.pressed.connect(pick.bind(d))
		col.add_child(b)
		var price := HBoxContainer.new()
		price.name = "Price"
		price.alignment = BoxContainer.ALIGNMENT_CENTER
		price.custom_minimum_size = Vector2(0, 44)
		price.add_theme_constant_override("separation", 4)
		price.add_child(MetaUi.coin_icon(28))
		price.add_child(MetaUi.label(MetaUi.format_int(d.price), 32, UiTheme.INK, true))
		var check := MetaUi.label("✓", 44, UiTheme.WAX_GREEN, true)
		check.name = "Check"
		price.add_child(check)
		col.add_child(price)
		tiles[d.id] = b


func _pick_companion(d: CompanionDef) -> void:
	on_outfit = false
	companion = d
	if Companions.core.owns(d.id):
		Companions.select(d.id)
	refresh()
	thumb.react(Mascot.Mood.CHEER)


func _pick_outfit(d: OutfitDef) -> void:
	on_outfit = true
	outfit = d
	if Companions.core.owns_outfit(d.id):
		Companions.select_outfit(d.id)
	refresh()
	thumb.react(Mascot.Mood.CHEER)


func _owned() -> bool:
	return Companions.core.owns_outfit(outfit.id) if on_outfit else Companions.core.owns(companion.id)


func _on_action() -> void:
	if _owned():
		close()
		return
	var ok := Companions.buy_outfit(outfit.id) if on_outfit else Companions.buy(companion.id)
	if ok:
		var sounds: SoundBank = load("res://data/sounds.tres")
		Audio.play(sounds.milestone)
		thumb.react(Mascot.Mood.PARTY)
		UiJuice.pop_in(coins_pill)


func _on_coins(coins: int, _d: int, _r: StringName) -> void:
	MetaUi.set_pill_amount(coins_pill, coins)
	refresh()


func refresh() -> void:
	if thumb.mascot:
		thumb.mascot.set_look(companion.id, outfit.id)
	Loc.set_text(_name, outfit.name_key() if on_outfit else companion.key("NAME"))
	_power.visible = not on_outfit
	Loc.set_text(_power, companion.key("POWER"))
	if on_outfit:
		Loc.set_text(_desc, "OUTFIT_DESC")
	else:
		Loc.set_text(_desc, companion.key("DESC"))
	for d in Companions.config.companions:
		_style(d.id, d == companion, Companions.core.owns(d.id))
	for d in Companions.config.outfits:
		_style(d.id, d == outfit, Companions.core.owns_outfit(d.id))
	var price := outfit.price if on_outfit else companion.price
	action.disabled = false
	if _owned():
		Loc.set_text(action, "COMMON_OK")
	elif Wallet.can_afford(price):
		Loc.set_text(action, "COMPANIONS_BUY", [MetaUi.format_int(price)])
	else:
		Loc.set_text(action, "COMPANIONS_MISSING", [MetaUi.format_int(price - Wallet.coins())])
		action.disabled = true


func _style(id: StringName, chosen: bool, owned: bool) -> void:
	var b: Button = tiles[id]
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("fff0bd") if chosen else UiTheme.SECTION
		sb.set_corner_radius_all(34)
		sb.set_border_width_all(8 if chosen else 4)
		sb.border_color = UiTheme.WAX_ORANGE if chosen else Color(UiTheme.INK, 0.35)
		sb.set_content_margin_all(8)
		b.add_theme_stylebox_override(state, sb)
	var price := b.get_parent().get_node(^"Price")
	for c in price.get_children():
		(c as Control).visible = (c.name == &"Check") == owned
