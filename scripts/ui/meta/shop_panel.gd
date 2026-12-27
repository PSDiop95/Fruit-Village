class_name ShopPanel
extends MetaModal
## V2-3 : boutique. Deux grandes cartes (sans pub, démarrage), trois packs de
## pièces, « Restaurer ». Prix : toujours ceux du store. Aucun compte à rebours,
## aucune fausse promotion. Sans store : seuls les compagnons et les tenues, en
## pièces.

const WIDTH := 1000.0

var buy_buttons: Dictionary = {}  # id -> Button
var restore_button: Button
var companions_button: Button
var skin_button: Button
var status: Label
var coins_pill: PanelContainer
var _owned: Dictionary = {}  # id -> Control


func _init() -> void:
	super("FEATURE_SHOP", WIDTH)
	coins_pill = MetaUi.coin_pill(Wallet.coins(), 44)
	coins_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var head := close_button.get_parent()
	head.add_child(coins_pill)
	head.move_child(coins_pill, close_button.get_index())
	head.add_theme_constant_override("separation", 20)
	body.add_child(_companions_card())
	var packs := HBoxContainer.new()
	packs.add_theme_constant_override("separation", 16)
	for def in products():
		if def.consumable:
			packs.add_child(_pack(def))
		else:
			body.add_child(_feature(def))
	body.add_child(packs)
	status = MetaUi.label("", 34, UiTheme.INK_SOFT)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Deux lignes réservées : la carte ne saute pas quand le message change.
	status.custom_minimum_size = Vector2(0, 104)
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.add_child(status)
	restore_button = MetaUi.button("SHOP_RESTORE", &"ButtonCream", Vector2(560, 100), _on_restore, 38)
	body.add_child(restore_button)
	status.visible = IAP.is_available()
	restore_button.visible = IAP.is_available()


func _ready() -> void:
	super()
	IAP.changed.connect(refresh)
	IAP.purchase_finished.connect(_on_finished)
	IAP.delivered.connect(_on_delivered)
	IAP.restored.connect(_on_restored)
	Wallet.coins_changed.connect(_on_coins)
	SaveManager.setting_changed.connect(_on_setting)
	Analytics.log_event(&"shop_opened", {})
	refresh()


## Produits en argent réel : aucun tant que le store n'est pas disponible.
static func products() -> Array[IapProductDef]:
	return IAP.config.products if IAP.is_available() else ([] as Array[IapProductDef])


## Compagnons et tenues, payés en pièces : toujours là.
func _companions_card() -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = &"PanelSection"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	for t: Texture2D in [Companions.config.companions[3].portrait, Companions.config.outfits[5].portrait]:
		h.add_child(_picture(t, 118))
	var l := MetaUi.tlabel("FEATURE_COMPANIONS", [], 40, UiTheme.INK, true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	companions_button = MetaUi.button("SHOP_SEE", &"ButtonOrange", Vector2(250, 120), open_companions, 44)
	companions_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(companions_button)
	return p


func open_companions() -> CompanionsPanel:
	var cp := CompanionsPanel.new()
	get_parent().add_child(cp)
	return cp


## Grande carte : icône, nom, description, prix (ou « Acquis »).
func _feature(def: IapProductDef) -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = &"PanelSection"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	p.add_child(h)
	h.add_child(_icon(def, 170))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	if not def.badge_key.is_empty():
		v.add_child(MetaUi.tlabel(def.badge_key, [], 28, UiTheme.WAX_ORANGE.darkened(0.2), true))
	v.add_child(MetaUi.tlabel(def.name_key(), [], 44, UiTheme.INK, true))
	var desc := MetaUi.tlabel(def.desc_key(), [MetaUi.format_int(def.coins)] if def.coins > 0 else [], 32,
		UiTheme.INK_SOFT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.custom_minimum_size = Vector2(250, 0)
	h.add_child(right)
	right.add_child(_price_button(def, Vector2(250, 120), 44))
	var own := VBoxContainer.new()
	own.add_theme_constant_override("separation", 8)
	var l := MetaUi.tlabel("✓ %s", [&"SHOP_OWNED"], 40, UiTheme.WAX_GREEN, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	own.add_child(l)
	if def.basket_skin != &"":
		skin_button = MetaUi.button("SHOP_SKIN_ON", &"ButtonCream", Vector2(230, 92), _toggle_skin.bind(def), 34)
		own.add_child(skin_button)
	right.add_child(own)
	_owned[def.id] = own
	return p


## Pack de pièces : icône, montant, prix.
func _pack(def: IapProductDef) -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = &"PanelSection"
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.tooltip_text = Loc.t(def.name_key())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var badge := MetaUi.label("", 28, UiTheme.WAX_ORANGE.darkened(0.2), true)
	if not def.badge_key.is_empty():
		Loc.set_text(badge, def.badge_key)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.custom_minimum_size = Vector2(0, 40)
	v.add_child(badge)
	v.add_child(_icon(def, 170))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.add_child(MetaUi.coin_icon(40))
	row.add_child(MetaUi.label(MetaUi.format_int(def.coins), 46, UiTheme.INK, true))
	v.add_child(row)
	v.add_child(_price_button(def, Vector2(250, 112), 42))
	return p


func _icon(def: IapProductDef, px: float) -> TextureRect:
	return _picture(def.icon, px)


func _picture(tex: Texture2D, px: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _price_button(def: IapProductDef, px: Vector2, font: int) -> Button:
	var b := MetaUi.button("", &"ButtonGreen", px, IAP.buy.bind(def.id), font)
	buy_buttons[def.id] = b
	return b


func refresh() -> void:
	for def in products():
		var b: Button = buy_buttons[def.id]
		var price := IAP.price_of(def.id)
		Loc.set_text(b, "%s", [price if price else "…"])
		b.disabled = not IAP.can_buy(def.id)
		if _owned.has(def.id):
			b.visible = not IAP.is_owned(def.id)
			(_owned[def.id] as Control).visible = IAP.is_owned(def.id)
	if skin_button:
		for def in products():
			if def.basket_skin != &"":
				Loc.set_text(skin_button, "SHOP_SKIN_OFF" if _wears(def) else "SHOP_SKIN_ON")
	restore_button.disabled = not IAP.store_ready or IAP.buying != &""
	if IAP.buying != &"":
		_say("SHOP_BUYING")
	elif not IAP.store_ready:
		_say("SHOP_CONNECTING")
	elif status.get_meta(&"key", "") in ["", "SHOP_BUYING", "SHOP_CONNECTING"]:
		_say("SHOP_FAIR")


func _say(key: String) -> void:
	status.set_meta(&"key", key)
	Loc.set_text(status, key)


static func _wears(def: IapProductDef) -> bool:
	return str(SaveManager.get_setting(&"basket_skin")) == String(def.basket_skin)


## Le panier doré (album complet) est rendu quand on retire l'indigo.
func _toggle_skin(def: IapProductDef) -> void:
	var back := String(Collection.GOLD_SKIN) if Collection.core.completion_claimed else ""
	SaveManager.set_setting(&"basket_skin", back if _wears(def) else String(def.basket_skin))


func _on_restore() -> void:
	if IAP.restore():
		_say("SHOP_RESTORING")


func _on_finished(_id: StringName, result: StringName) -> void:
	_say({&"granted": "SHOP_GRANTED", &"owned": "SHOP_RESTORED", &"pending": "SHOP_PENDING",
		&"cancelled": "SHOP_CANCELLED"}.get(result, "SHOP_FAILED"))
	if result == &"granted":
		_celebrate()


func _on_delivered(_id: StringName) -> void:
	_say("SHOP_GRANTED")
	_celebrate()


func _on_restored(ok: bool, count: int) -> void:
	_say("SHOP_RESTORE_FAILED" if not ok else ("SHOP_RESTORED" if count > 0 else "SHOP_RESTORED_NONE"))


func _celebrate() -> void:
	var sounds: SoundBank = load("res://data/sounds.tres")
	Audio.play(sounds.milestone)
	UiJuice.pop_in(coins_pill)


func _on_coins(coins: int, _d: int, _r: StringName) -> void:
	MetaUi.set_pill_amount(coins_pill, coins)


func _on_setting(key: StringName, _v: Variant) -> void:
	if key == &"basket_skin":
		refresh()


## Rend une pastille de pièces cliquable (« + ») : elle ouvre la boutique.
static func link_pill(pill: PanelContainer, open: Callable) -> void:
	if not IAP.is_available():
		return
	var plus := MetaUi.label("+", 44, UiTheme.WAX_GREEN, true)
	plus.name = "Plus"
	pill.get_child(0).add_child(plus)
	pill.mouse_filter = Control.MOUSE_FILTER_STOP
	pill.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			open.call())
