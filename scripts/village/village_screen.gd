class_name VillageScreen
extends CanvasLayer
## Mon Village (V2-2) : écran complet. La scène 3D (VillageScene) montre l'état ;
## ici : étiquettes des parcelles, coffre, fiche d'un bâtiment, fêtes.
## Les règles et le paiement restent dans l'autoload Village.

signal back_pressed
signal play_pressed

const EDGE := 36.0
const CARD_H := 380.0
const TAG_SIZE := Vector2(196, 74)
const ICONS := "res://assets/ui/icons/"

var scene: VillageScene
var selected: StringName = &""
var back_button: Button
var coins_pill: PanelContainer
var shop: ShopPanel
var build_button: Button
var collect_button: Button
var double_button: Button
var tags: Dictionary = {}  # id -> Button
## V2-5 : étiquette du bâtiment de la saison en cours (null hors saison).
var season_tag: Button
var season_panel: SeasonPanel
## Premier bâtiment : le compagnon montre quoi toucher.
var guide: VillageGuide

var _root: Control
var _level_label: Label
var _gift_label: Label
var _progress: ProgressBar
var _chest_card: PanelContainer
var _chest_bar: ProgressBar
var _chest_label: Label
var _chest_info: Label
var _sheet: PanelContainer
var _sheet_title: Label
var _sheet_level: Label
var _sheet_desc: Label
var _sheet_now: Label
var _sheet_after: Label
var _sheet_note: Label
var _toast: Label
var _toast_tween: Tween
var _shown_coins: int = 0
var _coin_tween: Tween
var _refresh_in: float = 0.0
var _press := Vector2(-1, -1)
var _cfg: JuiceConfig = preload("res://data/juice.tres")


func _ready() -> void:
	Village.refresh()
	scene = VillageScene.new()
	add_child(scene)
	var amb := Ambiances.load_default()
	scene.setup(amb.current())
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_root.gui_input.connect(_on_input)
	add_child(_root)
	ScreenFit.fit_to_safe(_root)
	var canvas := ScreenFit.safe_rect(get_viewport()).size
	_build_tags()
	_build_top(canvas)
	_build_chest(canvas)
	_build_sheet(canvas)
	_build_toast(canvas)
	UiJuice.bounce_all(_root)
	_shown_coins = Wallet.coins()
	Village.changed.connect(refresh)
	Village.built.connect(_on_built)
	Seasons.built.connect(_on_season_built)
	Seasons.changed.connect(refresh)
	Village.milestone.connect(_on_milestone)
	Village.collected.connect(_on_collected)
	Wallet.coins_changed.connect(_on_coins)
	AdsManager.availability_changed.connect(refresh)
	refresh()
	UiJuice.pop_in(_chest_card)
	if VillageGuide.wanted():
		guide = VillageGuide.new()
		_root.add_child(guide)
		guide.bind(self)


# ---------------------------------------------------------------- Construction

func _build_top(canvas: Vector2) -> void:
	back_button = TitleScreen.round_button("retour", 132.0)
	back_button.position = Vector2(EDGE, EDGE)
	back_button.pressed.connect(_on_back)
	_root.add_child(back_button)
	var right := HBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.position = Vector2(EDGE + 160, EDGE)
	right.size = Vector2(canvas.x - EDGE * 2 - 160, 132)
	_root.add_child(right)
	coins_pill = MetaUi.coin_pill(Wallet.coins(), 50)
	coins_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.add_child(coins_pill)
	ShopPanel.link_pill(coins_pill, open_shop)

	var card := PanelContainer.new()
	card.theme_type_variation = &"Pill"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.position = Vector2(EDGE + 90, EDGE + 152)
	card.size = Vector2(canvas.x - EDGE * 2 - 180, 0)
	_root.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	card.add_child(col)
	_level_label = MetaUi.label("", 46, UiTheme.INK, true)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_level_label)
	_progress = MetaUi.progress_bar(26, UiTheme.WAX_YELLOW)
	_progress.max_value = 1.0
	col.add_child(_progress)
	_gift_label = MetaUi.label("", 34, UiTheme.INK_SOFT)
	_gift_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_gift_label)


## Une étiquette par parcelle : prix du prochain niveau, ou cadenas.
func _build_tags() -> void:
	for b in Village.config.buildings:
		var t := Button.new()
		t.name = "Tag_%s" % b.id
		t.focus_mode = Control.FOCUS_NONE
		t.size = TAG_SIZE
		t.add_theme_font_override("font", UiTheme.display_font())
		t.add_theme_font_size_override("font_size", 38)
		t.expand_icon = false
		t.add_theme_constant_override("icon_max_width", 46)
		t.add_theme_constant_override("h_separation", 6)
		t.pressed.connect(select.bind(b.id))
		_root.add_child(t)
		tags[b.id] = t
	_build_season_tag()


func _build_season_tag() -> void:
	var def := Seasons.current()
	if def == null:
		return
	season_tag = Button.new()
	season_tag.name = "Tag_saison"
	season_tag.focus_mode = Control.FOCUS_NONE
	season_tag.size = TAG_SIZE
	season_tag.icon = def.icon
	season_tag.add_theme_font_override("font", UiTheme.display_font())
	season_tag.add_theme_font_size_override("font_size", 38)
	season_tag.add_theme_constant_override("icon_max_width", 56)
	season_tag.add_theme_constant_override("h_separation", 6)
	season_tag.pressed.connect(open_season)
	_root.add_child(season_tag)


func open_season() -> void:
	var def := Seasons.current()
	if def == null or season_panel:
		return
	select(&"")
	season_panel = SeasonPanel.new(def, true)
	_root.add_child(season_panel)
	season_panel.closed.connect(func() -> void: season_panel = null)


## Le bâtiment de saison monte d'un niveau : la fenêtre s'efface pour la fête.
func _on_season_built(id: StringName, _level: int) -> void:
	if season_panel:
		season_panel.close()
	scene.play_build(id)
	refresh()


func _refresh_season_tag() -> void:
	var def := Seasons.current()
	if season_tag == null or def == null:
		return
	var core := Seasons.core
	if core.is_max(def):
		Loc.set_text(season_tag, "VILLAGE_MAX_SHORT")
		_style_tag(season_tag, UiTheme.WAX_YELLOW, UiTheme.INK)
		return
	_plain(season_tag, "%d/%d" % [core.available(def), core.next_cost(def)])
	var ok := core.can_build(def)
	_style_tag(season_tag, Color("6fc23f") if ok else UiTheme.CREAM, Color.WHITE if ok else UiTheme.INK)


static func _tag_style(color: Color, pressed: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color.darkened(0.12) if pressed else color
	sb.set_corner_radius_all(37)
	sb.border_color = UiTheme.INK
	sb.set_border_width_all(5)
	sb.border_width_bottom = 5 if pressed else 10
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.shadow_color = Color(0.1, 0.05, 0.0, 0.3)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 5)
	return sb


func _style_tag(t: Button, color: Color, font: Color) -> void:
	if t.get_meta(&"tint", Color.BLACK) == color:
		return
	t.set_meta(&"tint", color)
	for state in ["normal", "hover", "focus", "disabled"]:
		t.add_theme_stylebox_override(state, _tag_style(color, false))
	t.add_theme_stylebox_override("pressed", _tag_style(color, true))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.add_theme_color_override(c, font)
	t.add_theme_constant_override("outline_size", 10 if font == Color.WHITE else 0)


func _bottom_card(canvas: Vector2) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"PanelCard"
	card.position = Vector2(EDGE, canvas.y - EDGE - CARD_H)
	card.size = Vector2(canvas.x - EDGE * 2, CARD_H)
	_root.add_child(card)
	return card


func _build_chest(canvas: Vector2) -> void:
	_chest_card = _bottom_card(canvas)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_chest_card.add_child(row)
	var icon := TextureRect.new()
	icon.texture = load(ICONS + "coffre.png")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(220, 220)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	row.add_child(col)
	_chest_label = MetaUi.label("", 56, UiTheme.INK, true)
	col.add_child(_chest_label)
	_chest_bar = MetaUi.progress_bar(34, UiTheme.WAX_GREEN)
	_chest_bar.max_value = 1.0
	col.add_child(_chest_bar)
	_chest_info = MetaUi.label("", 34, UiTheme.INK_SOFT)
	_chest_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_chest_info)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	col.add_child(buttons)
	collect_button = MetaUi.button("VILLAGE_COLLECT", &"ButtonGreen", Vector2(300, 112), _on_collect, 42)
	buttons.add_child(collect_button)
	double_button = MetaUi.ad_button("VILLAGE_DOUBLE", Vector2(300, 112), _on_double, 40)
	buttons.add_child(double_button)


func _build_sheet(canvas: Vector2) -> void:
	_sheet = _bottom_card(canvas)
	_sheet.visible = false
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_sheet.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	_sheet_title = MetaUi.label("", 56, UiTheme.INK, true)
	_sheet_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_sheet_title)
	_sheet_level = MetaUi.label("", 44, UiTheme.WAX_ORANGE.darkened(0.25), true)
	head.add_child(_sheet_level)
	_sheet_desc = MetaUi.label("", 36, UiTheme.INK_SOFT)
	_sheet_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_sheet_desc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(row)
	_sheet_now = _perk_cell(row, "VILLAGE_NOW", UiTheme.SECTION)
	_sheet_after = _perk_cell(row, "VILLAGE_AFTER", Color("dcefc4"))
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 20)
	col.add_child(foot)
	_sheet_note = MetaUi.label("", 38, UiTheme.WAX_RED, true)
	_sheet_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_sheet_note)
	build_button = MetaUi.button("", &"ButtonGreen", Vector2(470, 116), _on_build, 44)
	foot.add_child(build_button)


func _perk_cell(parent: Control, title: String, color: Color) -> Label:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(24)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	p.add_child(col)
	var t := MetaUi.tlabel(title, [], 28, UiTheme.INK_SOFT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var l := MetaUi.label("", 36, UiTheme.INK, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
	return l


func _build_toast(canvas: Vector2) -> void:
	_toast = MetaUi.outlined("", 80, UiTheme.WAX_YELLOW, 26)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.position = Vector2(EDGE, canvas.y * 0.26)
	_toast.size = Vector2(canvas.x - EDGE * 2, 260)
	_toast.modulate.a = 0.0
	_root.add_child(_toast)


# ---------------------------------------------------------------- État

static func perk_text(b: VillageBuildingDef, value: float) -> String:
	if value <= 0.0:
		return Loc.t("VILLAGE_NONE")
	match b.perk:
		VillageCore.PERK_COINS: return Loc.f("PERK_COINS", [roundi(value * 100)])
		VillageCore.PERK_CHEST: return Loc.f("PERK_CHEST", [roundi(value)])
		VillageCore.PERK_GOLD: return Loc.f("PERK_GOLD", [roundi(value * 100)])
		VillageCore.PERK_FEVER: return Loc.f("PERK_FEVER", [String.num(value, 1).trim_suffix(".0")])
		VillageCore.PERK_RUSH: return Loc.f("PERK_RUSH", [roundi(value)])
	return Loc.f("PERK_JOKER", [roundi(value)])


static func name_key(id: StringName) -> String:
	return "VILLAGE_%s_NAME" % String(id).to_upper()


func refresh() -> void:
	if _sheet == null:
		return
	var core := Village.core
	Loc.set_text(_level_label, "VILLAGE_LEVEL", [core.total(), Village.config.max_total()])
	var prev := 0
	var next := -1
	if core.milestones_done < Village.config.milestones.size():
		next = Village.config.milestones[core.milestones_done]
		if core.milestones_done > 0:
			prev = Village.config.milestones[core.milestones_done - 1]
	if next > 0:
		_progress.value = float(core.total() - prev) / maxi(next - prev, 1)
		Loc.set_text(_gift_label, "VILLAGE_NEXT_GIFT",
			[next, MetaUi.format_int(Village.config.milestone_coins[core.milestones_done])])
	else:
		_progress.value = 1.0
		Loc.set_text(_gift_label, "VILLAGE_COMPLETE")
	for b in Village.config.buildings:
		_refresh_tag(b)
	_refresh_season_tag()
	_refresh_chest()
	if selected != &"":
		_refresh_sheet(Village.config.get_def(selected))


func _refresh_tag(b: VillageBuildingDef) -> void:
	var t: Button = tags[b.id]
	var core := Village.core
	t.icon = null
	if not core.is_unlocked(b):
		t.icon = load(ICONS + "cadenas.png")
		Loc.set_text(t, "VILLAGE_LEVEL_SHORT", [b.requires])
		_style_tag(t, Color("cfc4b4"), UiTheme.INK)
	elif core.is_max(b):
		Loc.set_text(t, "VILLAGE_MAX_SHORT")
		_style_tag(t, UiTheme.WAX_YELLOW, UiTheme.INK)
	else:
		t.icon = _coin_texture()
		_plain(t, MetaUi.format_int(core.next_cost(b)))
		var ok := core.can_build(b, Wallet.coins())
		_style_tag(t, Color("6fc23f") if ok else UiTheme.CREAM, Color.WHITE if ok else UiTheme.INK)


static var _coin_tex: ImageTexture


## Pièce dessinée une fois (icône des étiquettes et des boutons).
static func _coin_texture() -> ImageTexture:
	if _coin_tex:
		return _coin_tex
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length()
			var c := MetaUi.COIN if d < 27.0 else UiTheme.INK
			if d < 18.0:
				c = MetaUi.COIN.darkened(0.15)
			c.a = clampf(32.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, c)
	_coin_tex = ImageTexture.create_from_image(img)
	return _coin_tex


func _refresh_chest() -> void:
	var core := Village.core
	var cap := core.capacity()
	_chest_bar.value = core.fill_ratio()
	_chest_bar.visible = cap > 0
	_chest_label.visible = cap > 0
	_chest_label.text = "%s / %s" % [MetaUi.format_int(core.available()), MetaUi.format_int(cap)]
	if cap <= 0:
		Loc.set_text(_chest_info, "VILLAGE_CHEST_EMPTY")
	elif core.is_full():
		Loc.set_text(_chest_info, "VILLAGE_CHEST_FULL")
	else:
		Loc.set_text(_chest_info, "VILLAGE_CHEST_RATE", [MetaUi.format_int(roundi(core.income_per_hour()))])
	collect_button.disabled = core.available() <= 0
	collect_button.visible = cap > 0
	double_button.visible = Village.can_double()


func _refresh_sheet(b: VillageBuildingDef) -> void:
	var core := Village.core
	var lv := core.level(b.id)
	Loc.set_text(_sheet_title, name_key(b.id))
	Loc.set_text(_sheet_desc, "VILLAGE_%s_DESC" % String(b.id).to_upper())
	Loc.set_text(_sheet_level, "VILLAGE_LEVEL_SHORT", [lv])
	_sheet_now.text = _effect_text(b, lv)
	_sheet_after.get_parent().get_parent().visible = not core.is_max(b)
	Loc.set_text(_sheet_note, "%s", [""])
	build_button.visible = true
	build_button.disabled = false
	build_button.icon = null
	if core.is_max(b):
		Loc.set_text(_sheet_note, "VILLAGE_MAX")
		build_button.visible = false
		return
	_sheet_after.text = _effect_text(b, lv + 1)
	var cost := core.next_cost(b)
	if not core.is_unlocked(b):
		Loc.set_text(_sheet_note, "VILLAGE_LOCKED", [b.requires])
		build_button.visible = false
	elif Wallet.coins() < cost:
		Loc.set_text(_sheet_note, "VILLAGE_MISSING", [MetaUi.format_int(cost - Wallet.coins())])
		build_button.theme_type_variation = &"ButtonOrange"
		Loc.set_text(build_button, "MENU_PLAY")
	else:
		build_button.theme_type_variation = &"ButtonGreen"
		build_button.icon = _coin_texture()
		build_button.add_theme_constant_override("icon_max_width", 54)
		Loc.set_text(build_button, "%s  %s", [&"VILLAGE_BUILD" if lv == 0 else &"VILLAGE_UPGRADE", MetaUi.format_int(cost)])


func _effect_text(b: VillageBuildingDef, lv: int) -> String:
	if lv <= 0:
		return Loc.t("VILLAGE_NONE")
	return "%s\n%s" % [perk_text(b, Village.core.perk_value(b, lv)),
		Loc.f("VILLAGE_INCOME", [roundi(b.income[lv - 1])])]


# ---------------------------------------------------------------- Actions

func select(id: StringName) -> void:
	if id != &"" and not Village.config.get_def(id):
		return
	var opened := selected == &"" and id != &""
	selected = id
	scene.focus(id)
	_sheet.visible = id != &""
	_chest_card.visible = id == &""
	if id != &"":
		_refresh_sheet(Village.config.get_def(id))
		if opened:
			UiJuice.pop_in(_sheet, 0.24)
	else:
		UiJuice.pop_in(_chest_card, 0.24)


func _on_back() -> void:
	if season_panel:
		season_panel.close()
	elif shop:
		shop.close()
	elif selected != &"":
		select(&"")
	else:
		back_pressed.emit()


func _on_build() -> void:
	if selected == &"":
		return
	var b := Village.config.get_def(selected)
	if Village.core.can_build(b, Wallet.coins()):
		Village.build(selected)
	else:
		play_pressed.emit()


## Une étiquette au texte simple (prix) ne doit plus suivre une clé Loc.
func _plain(t: Button, text: String) -> void:
	Loc.set_text(t, "%s", [text])


func _on_collect() -> void:
	Village.collect()


func _on_double() -> void:
	Village.collect_with_ad()


func _on_built(id: StringName, level: int) -> void:
	scene.play_build(id)
	_sound(_cfg.sounds.build)
	if OS.has_feature("mobile") and SaveManager.get_setting(&"vibration_on"):
		Input.vibrate_handheld(_cfg.vibrate_merge_ms)
	toast(Loc.f("VILLAGE_BUILT", [Loc.t(name_key(id)), level]))


func _on_milestone(total: int, coins: int) -> void:
	# Après la fête du bâtiment : palier, pluie de pièces.
	get_tree().create_timer(1.3).timeout.connect(_celebrate.bind(total, coins))


func _celebrate(total: int, coins: int) -> void:
	scene.focus(&"", 0.8)
	scene.celebrate()
	_sound(_cfg.sounds.milestone)
	toast(Loc.f("VILLAGE_MILESTONE", [total, MetaUi.format_int(coins)]), 2.6)


func _on_collected(coins: int) -> void:
	scene.play_collect()
	toast(Loc.f("VILLAGE_COLLECTED", [MetaUi.format_int(coins)]), 1.2)


func toast(text: String, seconds: float = 1.7) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast.pivot_offset = _toast.size * 0.5
	_toast.scale = Vector2.ONE * 0.4
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.35)


func _sound(s: AudioStream) -> void:
	if s:
		Audio.play(s, _cfg.play_volume_db)


## Compteur de pièces qui défile jusqu'au nouveau solde.
## V2-3 : boutique par-dessus le village (pastille de pièces « + »).
func open_shop() -> void:
	if shop == null and IAP.is_available():
		shop = ShopPanel.new()
		_root.add_child(shop)
		shop.closed.connect(func() -> void: shop = null)


func _on_coins(coins: int, _d: int, _r: StringName) -> void:
	if _coin_tween:
		_coin_tween.kill()
	_coin_tween = create_tween()
	_coin_tween.tween_method(_show_coins, _shown_coins, coins, 0.6)
	refresh()


func _show_coins(n: int) -> void:
	_shown_coins = n
	MetaUi.set_pill_amount(coins_pill, n)


func _on_input(e: InputEvent) -> void:
	var b := e as InputEventMouseButton
	if b == null or b.button_index != MOUSE_BUTTON_LEFT:
		return
	if b.pressed:
		_press = b.position
	elif _press.distance_to(b.position) < 40.0:
		select(scene.pick(_root.get_global_transform_with_canvas() * b.position))


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()


## Hauteur au plus juste du contenu (langue, retours à la ligne), calée en bas.
func _fit_card(card: PanelContainer) -> void:
	var h := maxf(CARD_H, card.get_combined_minimum_size().y)
	var y := _root.size.y - EDGE - h
	if card.visible and not (is_equal_approx(card.size.y, h) and is_equal_approx(card.position.y, y)):
		card.size.y = h
		card.position.y = y


func _process(delta: float) -> void:
	_fit_card(_chest_card)
	_fit_card(_sheet)
	# Les étiquettes suivent la caméra ; masquées pendant le zoom sur une fiche.
	var inv := _root.get_global_transform_with_canvas().affine_inverse()
	for b in Village.config.buildings:
		var t: Button = tags[b.id]
		t.visible = selected == &""
		t.position = inv * scene.label_position(b) - TAG_SIZE * 0.5
	if season_tag:
		var def := Seasons.current()
		season_tag.visible = selected == &"" and def != null
		if def:
			season_tag.position = inv * scene.season_label_position(def) - TAG_SIZE * 0.5
	_refresh_in -= delta
	if _refresh_in <= 0.0:
		_refresh_in = 5.0
		Village.refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back()
