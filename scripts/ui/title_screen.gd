class_name TitleScreen
extends CanvasLayer
## Écran titre (V2-1, menu modernisé). Disposition portrait :
##   haut gauche  : Réglages (icône ronde) ;
##   haut droite  : pièces + niveau (barre de progression) ;
##   centre       : logo, « Plus gros fruit », grand bouton JOUER ;
##   sous JOUER   : DÉFI et COMMANDES ;
##   bas gauche   : Missions, Cadeau ; bas droite : Album, Succès (icônes 3D) ;
##   bas centre   : Mon Village ; sous Réglages : Rush (V2-2) ;
##   sous le niveau : Boutique (V2-3), masquée sans store ;
##   à droite de Réglages : Classement de la semaine (V2-4).
## Les icônes sont modélisées dans Blender (tools/blender/menu_icons.py).
## Positions calculées depuis la zone sûre et le cadre du panier : tient de
## 9:16 à 9:21 sans rien faire déborder.

signal play_pressed
## V2-1 : Défi du jour (Main démarre la partie seedée).
signal challenge_pressed
## V2-1 : Commande choisie.
signal order_pressed(index: int)
## V2-2
signal rush_pressed
signal village_pressed

const LOGO := "res://assets/branding/fruit-village-logo.png"
const ICON_DIR := "res://assets/ui/icons/"
## Marge aux bords de la zone sûre (px, écran 1080 de large).
const EDGE := 36.0
## Bord gauche + écart entre Réglages et Classement.
const EDGE_IN := EDGE + 20.0
const PLAY_SIZE := Vector2(720, 256)
## Défi et Commandes : même largeur (la plus longue traduction y tient).
const ROW_BUTTON_SIZE := Vector2(390, 170)
const ROW_FONT := 40
const ROW_ICON := 84
const PILL_SIZE := Vector2(620, 200)
## Bouton rond à icône (Réglages, Missions, Cadeau, Album, Succès).
const ROUND := 150.0
const ROUND_SETTINGS := 132.0
const ROUND_LABEL := 36
## Clé de la pastille du Classement (choix de sauvegarde à faire).
const RANKING := &"ranking"
const ROUND_CELL := Vector2(176, 206)
const GAP := 40.0
## Mon Village : plus grand que ses voisins, il dépasse de la barre du bas.
const ROUND_VILLAGE := 196.0
const VILLAGE_CELL := Vector2(280, 252)
## Libellés courts des boutons Missions / Cadeau / Album / Succès (clés Loc).
const FEATURE_SHORT := {ProgressionCore.MISSIONS: "TITLE_MISSIONS", ProgressionCore.DAILY: "TITLE_DAILY",
	ProgressionCore.ALBUM: "TITLE_ALBUM", ProgressionCore.ACHIEVEMENTS: "TITLE_ACHIEVEMENTS"}
const FEATURE_ICON := {ProgressionCore.MISSIONS: "missions", ProgressionCore.DAILY: "gift",
	ProgressionCore.ALBUM: "album", ProgressionCore.ACHIEVEMENTS: "trophy"}
## Bas gauche puis bas droite.
const BOTTOM_LEFT: Array[StringName] = [ProgressionCore.MISSIONS, ProgressionCore.DAILY]
const BOTTOM_RIGHT: Array[StringName] = [ProgressionCore.ALBUM, ProgressionCore.ACHIEVEMENTS]

var play_button: Button
var settings_button: Button
var challenge_button: Button
var orders_button: Button
var village_button: Button
var rush_button: Button
var village_label: Label
var rush_label: Label
var shop_button: Button
var shop_label: Label
var ranking_button: Button
var orders_panel: OrdersPanel
var challenge_panel: ChallengePanel
var best_thumb: FruitThumb
var best_name: Label
var logo: TextureRect
var menu: VBoxContainer
var top_bar: Control
var bottom_bar: Control
var coins_pill: PanelContainer
var level_label: Label
var level_bar: ProgressBar
var feature_buttons: Dictionary = {}  # ProgressionCore.* -> Button
var feature_labels: Dictionary = {}  # ProgressionCore.* -> Label
var panel: MetaModal
var _root: Control
var _settings: SettingsPanel
var _badges: Dictionary = {}


func _ready() -> void:
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	ScreenFit.fit_to_safe(_root)
	var canvas := ScreenFit.safe_rect(get_viewport()).size
	var basket := basket_screen_rect(canvas)

	_build_top_bar(canvas)
	_build_center(canvas, basket)
	_build_bottom_bar(canvas)
	_build_v22(canvas)
	_build_shop(canvas)

	# Entrée en cascade, puis vie discrète (Jouer respire, logo flotte).
	var order: Array[Control] = [logo, top_bar, menu, bottom_bar]
	for i in order.size():
		_pop_later(order[i], 0.06 * i)
	play_button.set_meta(UiJuice.META, true)
	UiJuice.bounce_all(_root)
	UiJuice.breathe(play_button)
	get_tree().create_timer(0.5).timeout.connect(_float_logo)

	# Méthodes (pas de lambdas) : déconnectées d'office quand l'écran est libéré.
	Wallet.coins_changed.connect(_on_coins_changed)
	Progression.xp_changed.connect(_on_xp_changed)
	Missions.changed.connect(refresh_meta)
	DailyRewards.changed.connect(refresh_meta)
	Challenge.changed.connect(refresh_meta)
	Orders.changed.connect(refresh_meta)
	Achievements.changed.connect(refresh_meta)
	Village.changed.connect(refresh_meta)
	Rush.changed.connect(refresh_meta)
	IAP.changed.connect(refresh_meta)
	CloudSave.changed.connect(_on_cloud)
	Locale.changed.connect(_on_locale_changed)
	refresh_meta()
	_start_wiggle()
	# Cadeau du jour disponible : la fenêtre s'ouvre d'elle-même à l'arrivée.
	if DailyRewards.can_claim():
		get_tree().create_timer(0.6).timeout.connect(func() -> void:
			if is_inside_tree() and panel == null and _settings == null:
				open_feature(ProgressionCore.DAILY))


# ---------------------------------------------------------------- Construction

## Haut : Réglages à gauche, pièces + niveau à droite.
func _build_top_bar(canvas: Vector2) -> void:
	top_bar = Control.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.position = Vector2(0, EDGE)
	top_bar.size = Vector2(canvas.x, ROUND_SETTINGS)
	_root.add_child(top_bar)

	settings_button = round_button("settings", ROUND_SETTINGS)
	settings_button.position = Vector2(EDGE, 0)
	settings_button.pressed.connect(open_settings)
	top_bar.add_child(settings_button)

	ranking_button = round_button("ranking", ROUND_SETTINGS)
	ranking_button.position = Vector2(EDGE_IN + ROUND_SETTINGS, 0)
	ranking_button.pressed.connect(open_ranking)
	ranking_button.visible = Social.config.leaderboard_enabled
	Loc.set_text(ranking_button, "")
	ranking_button.tooltip_text = Loc.t("FEATURE_RANKING")
	top_bar.add_child(ranking_button)
	_badges[RANKING] = _add_badge(ranking_button, ROUND_SETTINGS)

	var right := HBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 16)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var x0 := EDGE_IN + ROUND_SETTINGS * 2.0 + 16.0
	right.position = Vector2(x0, 0)
	right.size = Vector2(canvas.x - EDGE - x0, ROUND_SETTINGS)
	top_bar.add_child(right)
	coins_pill = MetaUi.coin_pill(Wallet.coins(), 46)
	coins_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.add_child(coins_pill)
	var lv := PanelContainer.new()
	lv.theme_type_variation = &"Pill"
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.add_child(lv)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	lv.add_child(col)
	level_label = MetaUi.label("", 40, UiTheme.INK, true)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(level_label)
	level_bar = MetaUi.progress_bar(18, UiTheme.WAX_YELLOW)
	level_bar.custom_minimum_size = Vector2(190, 18)
	level_bar.max_value = 1.0
	col.add_child(level_bar)


## Centre : logo dans le ciel, puis dans le panier : plus gros fruit, JOUER,
## DÉFI + COMMANDES.
func _build_center(canvas: Vector2, basket: Rect2) -> void:
	logo = TextureRect.new()
	logo.texture = load(LOGO)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := EDGE + ROUND_SETTINGS + 16.0
	var h := clampf(basket.position.y - 12.0 - top, 300.0, 640.0)
	logo.size = Vector2(h, h)
	logo.position = Vector2(canvas.x * 0.5 - h * 0.5, top + maxf(basket.position.y - 12.0 - top - h, 0.0) * 0.5)
	_root.add_child(logo)

	menu = VBoxContainer.new()
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.add_theme_constant_override("separation", GAP)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Le bas du panier peut passer sous la barre du bas (écrans 9:16) : le
	# groupe se centre dans la partie du panier qui reste libre.
	var free_bottom := minf(basket.end.y, canvas.y - EDGE - VILLAGE_CELL.y - 12.0)
	menu.position = Vector2(basket.position.x, basket.position.y)
	menu.size = Vector2(basket.size.x, maxf(free_bottom - basket.position.y, 0.0))
	_root.add_child(menu)

	menu.add_child(_best_pill())

	play_button = Button.new()
	Loc.set_text(play_button, "MENU_PLAY")
	play_button.theme_type_variation = &"ButtonGreenBig"
	play_button.custom_minimum_size = PLAY_SIZE
	play_button.add_theme_font_size_override("font_size", 96)
	play_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play_button.pressed.connect(func() -> void: play_pressed.emit())
	menu.add_child(play_button)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu.add_child(row)
	challenge_button = _row_button("TITLE_CHALLENGE", "challenge", open_challenge)
	row.add_child(challenge_button)
	orders_button = _row_button("TITLE_ORDERS", "orders", open_orders)
	row.add_child(orders_button)
	_badges[ProgressionCore.CHALLENGE] = _add_badge(challenge_button, ROW_BUTTON_SIZE.x)
	_badges[ProgressionCore.ORDERS] = _add_badge(orders_button, ROW_BUTTON_SIZE.x)


## Bas : Missions + Cadeau à gauche, Album + Succès à droite.
func _build_bottom_bar(canvas: Vector2) -> void:
	bottom_bar = Control.new()
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.position = Vector2(0, canvas.y - EDGE - ROUND_CELL.y)
	bottom_bar.size = Vector2(canvas.x, ROUND_CELL.y)
	_root.add_child(bottom_bar)
	for i in BOTTOM_LEFT.size():
		_feature_cell(BOTTOM_LEFT[i], Vector2(EDGE + i * (ROUND_CELL.x + 8.0), 0))
	for i in BOTTOM_RIGHT.size():
		var x := canvas.x - EDGE - (BOTTOM_RIGHT.size() - i) * ROUND_CELL.x - (BOTTOM_RIGHT.size() - 1 - i) * 8.0
		_feature_cell(BOTTOM_RIGHT[i], Vector2(x, 0))


func _feature_cell(f: StringName, pos: Vector2) -> void:
	var cell := Control.new()
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.position = pos
	cell.size = ROUND_CELL
	bottom_bar.add_child(cell)
	var b := round_button(FEATURE_ICON[f], ROUND)
	b.position = Vector2((ROUND_CELL.x - ROUND) * 0.5, 0)
	b.pressed.connect(open_feature.bind(f))
	cell.add_child(b)
	feature_buttons[f] = b
	var l := MetaUi.outlined("", ROUND_LABEL, UiTheme.CREAM, 10)
	Loc.set_text(l, FEATURE_SHORT[f])
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(-20, ROUND - 4)
	l.size = Vector2(ROUND_CELL.x + 40, ROUND_CELL.y - ROUND + 4)
	cell.add_child(l)
	feature_labels[f] = l
	_badges[f] = _add_badge(b, ROUND)


## Mon Village (bas centre) et Rush (sous Réglages).
func _build_v22(canvas: Vector2) -> void:
	village_button = round_button("village", ROUND_VILLAGE)
	village_button.position = Vector2((canvas.x - ROUND_VILLAGE) * 0.5, canvas.y - EDGE - VILLAGE_CELL.y)
	village_button.pressed.connect(func() -> void: village_pressed.emit())
	_root.add_child(village_button)
	village_label = _cell_label("TITLE_VILLAGE", 42)
	village_label.position = Vector2((canvas.x - VILLAGE_CELL.x) * 0.5, canvas.y - EDGE - VILLAGE_CELL.y + ROUND_VILLAGE - 6)
	village_label.size = Vector2(VILLAGE_CELL.x, VILLAGE_CELL.y - ROUND_VILLAGE + 6)
	_badges[ProgressionCore.VILLAGE] = _add_badge(village_button, ROUND_VILLAGE)
	rush_button = round_button("rush", ROUND_SETTINGS)
	rush_button.position = Vector2(EDGE, EDGE + ROUND_SETTINGS + 28.0)
	rush_button.pressed.connect(func() -> void: open_feature(ProgressionCore.RUSH))
	_root.add_child(rush_button)
	rush_label = _cell_label("TITLE_RUSH", ROUND_LABEL)
	rush_label.position = Vector2(EDGE - 20, rush_button.position.y + ROUND_SETTINGS - 4)
	rush_label.size = Vector2(ROUND_SETTINGS + 40, 56)
	_badges[ProgressionCore.RUSH] = _add_badge(rush_button, ROUND_SETTINGS)


## Boutique : symétrique du Rush, à droite. Pas de pastille d'appel (la boutique
## ne réclame jamais l'attention).
func _build_shop(canvas: Vector2) -> void:
	shop_button = round_button("shop", ROUND_SETTINGS)
	shop_button.position = Vector2(canvas.x - EDGE - ROUND_SETTINGS, EDGE + ROUND_SETTINGS + 28.0)
	shop_button.pressed.connect(open_shop)
	_root.add_child(shop_button)
	shop_label = _cell_label("TITLE_SHOP", ROUND_LABEL)
	shop_label.position = Vector2(canvas.x - EDGE - ROUND_SETTINGS - 24, shop_button.position.y + ROUND_SETTINGS - 4)
	shop_label.size = Vector2(ROUND_SETTINGS + 48, 56)
	ShopPanel.link_pill(coins_pill, open_shop)


func open_shop() -> MetaModal:
	if not IAP.is_available():
		return null
	if panel:
		panel.close()
	panel = ShopPanel.new()
	_root.add_child(panel)
	panel.closed.connect(func() -> void:
		panel = null
		refresh_meta())
	return panel


## V2-4 : classement de la semaine.
func open_ranking() -> MetaModal:
	if panel:
		panel.close()
	var rp := RankingPanel.new()
	rp.account_requested.connect(func() -> void: open_account())
	return _show_panel(rp)


## V2-4 : sauvegarde en ligne. `restored` : une partie vient d'être récupérée.
func open_account(restored: bool = false) -> MetaModal:
	if not Social.has_cloud():
		return null
	if panel:
		panel.close()
	return _show_panel(AccountPanel.new(restored))


func _show_panel(p: MetaModal) -> MetaModal:
	panel = p
	_root.add_child(p)
	p.closed.connect(func() -> void:
		if panel == p:
			panel = null
		refresh_meta())
	return p


## Deux parties à départager : la question s'ouvre d'elle-même si rien d'autre
## n'est affiché ; sinon la pastille du Classement la signale.
func _on_cloud() -> void:
	refresh_meta()
	if CloudSave.state == CloudSave.State.CONFLICT and panel == null and _settings == null:
		open_account()


func _cell_label(key: String, px: int) -> Label:
	var l := MetaUi.outlined("", px, UiTheme.CREAM, 10)
	Loc.set_text(l, key)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(l)
	return l


## Bouton orange large avec icône 3D (Défi, Commandes).
func _row_button(key: String, icon: String, cb: Callable) -> Button:
	var b := Button.new()
	Loc.set_text(b, key)
	b.theme_type_variation = &"ButtonOrangeBig"
	b.custom_minimum_size = ROW_BUTTON_SIZE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", ROW_FONT)
	b.icon = load(ICON_DIR + icon + ".png")
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", ROW_ICON)
	b.add_theme_constant_override("h_separation", 6)
	b.pressed.connect(cb)
	return b


## Bouton rond crème en relief (ombre douce, contour encre) portant une icône.
static func round_button(icon: String, px: float) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(px, px)
	b.size = Vector2(px, px)
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, round_style(state))
	var tex := TextureRect.new()
	tex.texture = load(ICON_DIR + icon + ".png")
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex.name = "Icon"
	var pad := px * 0.15
	tex.position = Vector2(pad, pad - px * 0.02)
	tex.size = Vector2(px - pad * 2.0, px - pad * 2.0)
	b.add_child(tex)
	return b


static func round_style(state: String) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.CREAM
	if state == "pressed":
		sb.bg_color = UiTheme.SECTION
	elif state == "hover":
		sb.bg_color = UiTheme.CARD
	sb.set_corner_radius_all(999)
	sb.border_color = UiTheme.INK
	sb.set_border_width_all(6)
	sb.border_width_bottom = 12 if state != "pressed" else 6
	sb.shadow_color = Color(0.1, 0.05, 0.0, 0.35)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 8) if state != "pressed" else Vector2(0, 3)
	sb.anti_aliasing = true
	if state == "focus":
		sb.draw_center = false
		sb.set_border_width_all(0)
		sb.shadow_size = 0
	return sb


func _add_badge(parent: Control, width: float) -> Control:
	var badge := MetaUi.badge("!")
	badge.position = Vector2(width - 46, -14)
	badge.visible = false
	parent.add_child(badge)
	UiJuice.breathe(badge, 0.12, 1.0)
	return badge


## Méthodes liées (pas de lambdas qui captureraient un nœud) : la connexion
## disparaît avec l'écran s'il est libéré avant l'échéance.
func _pop_later(c: Control, delay: float) -> void:
	c.modulate.a = 0.0
	get_tree().create_timer(delay).timeout.connect(_pop_now.bind(c))


func _pop_now(c: Control) -> void:
	UiJuice.pop_in(c, 0.32)


func _float_logo() -> void:
	UiJuice.float_idle(logo, 8.0, 3.2)


## Les boutons qui ont quelque chose à réclamer se dandinent de temps en temps.
func _start_wiggle() -> void:
	var tw := create_tween().set_loops()
	tw.tween_interval(2.6)
	tw.tween_callback(func() -> void:
		for f in feature_buttons:
			if _badges[f].visible:
				_wiggle(feature_buttons[f])
		for v in [[village_button, ProgressionCore.VILLAGE], [rush_button, ProgressionCore.RUSH]]:
			if _badges[v[1]].visible:
				_wiggle(v[0])
		for b in [challenge_button, orders_button]:
			var key: StringName = ProgressionCore.CHALLENGE if b == challenge_button else ProgressionCore.ORDERS
			if _badges[key].visible:
				_wiggle(b))


func _wiggle(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween()
	for a in [0.12, -0.10, 0.06, 0.0]:
		tw.tween_property(c, "rotation", a, 0.08).set_trans(Tween.TRANS_SINE)


# ---------------------------------------------------------------- État

func _on_coins_changed(_c: int, _d: int, _r: StringName) -> void:
	refresh_meta()


func _on_locale_changed(_language: String) -> void:
	refresh_meta()


func _on_xp_changed(_x: int, _l: int) -> void:
	refresh_meta()


func refresh_meta() -> void:
	if coins_pill == null:
		return
	MetaUi.set_pill_amount(coins_pill, Wallet.coins())
	shop_button.visible = IAP.is_available()
	_badges[RANKING].visible = CloudSave.state in [CloudSave.State.CONFLICT, CloudSave.State.NEWER,
		CloudSave.State.DAMAGED]
	shop_label.visible = shop_button.visible
	Loc.set_text(level_label, "META_LEVEL", [Progression.level()])
	level_bar.value = Progression.core.progress_ratio()
	for f in feature_buttons:
		var b: Button = feature_buttons[f]
		var open := Progression.is_unlocked(f)
		if open:
			Loc.set_text(feature_labels[f], FEATURE_SHORT[f])
		else:
			Loc.set_text(feature_labels[f], "META_LEVEL_SHORT", [Progression.unlock_level(f)])
		(b.get_node("Icon") as CanvasItem).modulate = Color.WHITE if open else Color(0.55, 0.55, 0.55, 0.8)
		feature_labels[f].modulate = Color.WHITE if open else Color(1, 1, 1, 0.75)
	_badges[ProgressionCore.MISSIONS].visible = Missions.claimable_count() > 0
	_badges[ProgressionCore.DAILY].visible = DailyRewards.can_claim()
	_badges[ProgressionCore.ACHIEVEMENTS].visible = Achievements.claimable_count() > 0
	_set_row_state(challenge_button, "TITLE_CHALLENGE", ProgressionCore.CHALLENGE, Challenge.is_unlocked())
	_badges[ProgressionCore.CHALLENGE].visible = Challenge.can_play()
	_set_row_state(orders_button, "TITLE_ORDERS", ProgressionCore.ORDERS, Orders.is_unlocked())
	_badges[ProgressionCore.VILLAGE].visible = Village.has_action()
	var rush_open := Rush.is_unlocked()
	if rush_open:
		Loc.set_text(rush_label, "TITLE_RUSH")
	else:
		Loc.set_text(rush_label, "META_LEVEL_SHORT", [Progression.unlock_level(ProgressionCore.RUSH)])
	(rush_button.get_node("Icon") as CanvasItem).modulate = Color.WHITE if rush_open else Color(0.55, 0.55, 0.55, 0.8)
	_badges[ProgressionCore.RUSH].visible = rush_open and Rush.plays == 0


func _set_row_state(b: Button, key: String, f: StringName, open: bool) -> void:
	if open:
		Loc.set_text(b, key)
	else:
		Loc.set_text(b, "META_LEVEL_SHORT", [Progression.unlock_level(f)])
	b.modulate = Color.WHITE if open else Color(1, 1, 1, 0.6)


# ---------------------------------------------------------------- Fenêtres

## Ouvre Missions / Cadeau / Album / Succès (fenêtre « verrouillé » sinon).
func open_feature(f: StringName) -> MetaModal:
	if f == ProgressionCore.CHALLENGE and Progression.is_unlocked(f):
		return open_challenge()
	if f == ProgressionCore.ORDERS and Progression.is_unlocked(f):
		return open_orders()
	if panel:
		panel.close()
	if not Progression.is_unlocked(f):
		panel = MetaModal.new(MetaUi.feature_key(f), 820.0)
		var l := MetaUi.tlabel("META_LOCKED_INFO", [Progression.unlock_level(f)], 44)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.body.add_child(l)
	else:
		match f:
			ProgressionCore.MISSIONS: panel = MissionsPanel.new()
			ProgressionCore.DAILY: panel = DailyPanel.new()
			ProgressionCore.ACHIEVEMENTS: panel = AchievementsPanel.new()
			ProgressionCore.RUSH:
				var rp := RushPanel.new()
				rp.play_requested.connect(func() -> void:
					rp.close()
					rush_pressed.emit())
				panel = rp
			_: panel = AlbumPanel.new()
	_root.add_child(panel)
	panel.closed.connect(func() -> void:
		panel = null
		refresh_meta())
	return panel


## V2-1 : fenêtre du Défi du jour (ou « verrouillé » avant le niveau requis).
func open_challenge() -> MetaModal:
	if not Challenge.is_unlocked():
		return open_feature(ProgressionCore.CHALLENGE)
	if panel:
		panel.close()
	challenge_panel = ChallengePanel.new()
	panel = challenge_panel
	challenge_panel.play_requested.connect(func() -> void:
		challenge_panel.close()
		challenge_pressed.emit())
	_root.add_child(panel)
	panel.closed.connect(func() -> void:
		panel = null
		challenge_panel = null
		refresh_meta())
	return panel


## V2-1 : sélection des Commandes du marché.
func open_orders() -> MetaModal:
	if not Orders.is_unlocked():
		return open_feature(ProgressionCore.ORDERS)
	if panel:
		panel.close()
	orders_panel = OrdersPanel.new()
	panel = orders_panel
	orders_panel.order_selected.connect(func(i: int) -> void:
		orders_panel.close()
		order_pressed.emit(i))
	_root.add_child(panel)
	panel.closed.connect(func() -> void:
		panel = null
		orders_panel = null
		refresh_meta())
	return panel


## Pastille crème : miniature 3D dans le médaillon, texte à droite.
func _best_pill() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = PILL_SIZE
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill := PanelContainer.new()
	pill.theme_type_variation = &"PillBest"
	pill.set_anchors_preset(Control.PRESET_FULL_RECT)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(pill)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", -10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(col)
	for line in [["TITLE_BIGGEST_FRUIT", 38, []],
			["%s", 60, [Loc.fruit_name_key(FruitCatalogNames.def_of(SaveManager.best_rank).id)]]]:
		var l := Label.new()
		Loc.set_text(l, line[0], line[2])
		l.add_theme_font_override("font", UiTheme.display_font())
		l.add_theme_font_size_override("font_size", line[1])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	best_name = col.get_child(1)
	# Médaillon de la texture (UiTheme.PILL_SRC) mis à l'échelle de la pastille.
	var k := PILL_SIZE.y / UiTheme.PILL_SRC.h
	var c: Vector2 = UiTheme.PILL_SRC.inset * k
	var r: float = UiTheme.PILL_SRC.inset_r * k * 0.95
	best_thumb = FruitThumb.new()
	best_thumb.position = c - Vector2(r, r)
	best_thumb.size = Vector2(r, r) * 2.0
	holder.add_child(best_thumb)
	best_thumb.set_fruit(SaveManager.best_rank)
	return holder


## Intérieur du panier à l'écran (px du canevas 1080 de large), même cadrage
## que la caméra de la partie (Game.camera_center_y).
static func basket_screen_rect(canvas: Vector2) -> Rect2:
	var cfg: GameConfig = load("res://data/game_config.tres")
	var world_w := cfg.basket_inner_width + cfg.wall_thickness * 2.0 + cfg.camera_side_margin
	var ppm := canvas.x / world_w
	var center_y := Game.camera_center_y(cfg, canvas.y / maxf(canvas.x, 1.0))
	var half := cfg.basket_inner_width * 0.5
	var top := canvas.y * 0.5 - (cfg.basket_height - center_y) * ppm
	var bottom := canvas.y * 0.5 + center_y * ppm
	return Rect2(canvas.x * 0.5 - half * ppm, top, half * 2.0 * ppm, bottom - top)


func open_settings() -> SettingsPanel:
	if _settings == null:
		_settings = SettingsPanel.new()
		_settings.show_account = true
		_settings.account_requested.connect(func() -> void: open_account())
		_root.add_child(SettingsPanel.centered(_settings, true))
		UiJuice.pop_in(_settings)
		_settings.closed.connect(func() -> void: _settings = null)
	return _settings


func settings_open() -> bool:
	return _settings != null
