class_name TitleScreen
extends CanvasLayer
## Écran titre premium : la scène 3D (TitleStage : mascotte sur son djembé,
## fruits, marché peint) occupe l'écran, l'interface tient en trois zones.
##   haut   : niveau, pièces (+ : Boutique), Réglages ;
##   milieu : logo, mascotte et sa bulle (UN conseil, touchable), JOUER ;
##   bas    : cinq onglets — Boutique, Album, Mon Village, Modes, Cadeaux.
## Le reste s'ouvre en deux touches, dans MenuHubPanel :
##   Modes   : Défi du jour, Commandes, Rush, Classement ;
##   Cadeaux : Cadeau du jour, Missions, Succès, Saison.
## Une nouveauté se signale par une pastille sur le bouton qui y mène.

signal play_pressed
## V2-1 : Défi du jour (Main démarre la partie seedée).
signal challenge_pressed
## V2-1 : Commande choisie.
signal order_pressed(index: int)
## V2-2
signal rush_pressed
signal village_pressed
## La mascotte est touchée (Main la fait réagir).
signal mascot_pressed

const LOGO := "res://assets/branding/fruit-village-logo.png"
const ICON_DIR := "res://assets/ui/icons/"
## Marge aux bords de la zone sûre (px, écran 1080 de large).
const EDGE := 32.0
const TOP_BAR := 112.0
const PLAY_W := 720.0
const DOCK_H := 232.0
const TAB_MAIN_RISE := 50.0
## Bulle de la mascotte : à droite de sa tête.
const BUBBLE_W := 350.0
## Décalage du groupe vers la gauche : la place de la bulle.
const HERO_SHIFT := 118.0
const LOGO_RATIO := 720.0 / 561.0
## Clés des pastilles des boutons du menu.
const MODES := &"modes"
const GIFTS := &"gifts"
const SETTINGS := &"settings"
const COMPANIONS := &"companions"
const COMPANIONS_PX := 140.0
## Cadenas posé sur ce qui n'est pas encore débloqué (barre de power-ups).
const LOCK := "Lock"
const DIMMED := Color(0.78, 0.76, 0.76)

var play_button: Button
var shop_tab: DockTab
var album_button: DockTab
var village_button: DockTab
var modes_button: DockTab
var gifts_button: DockTab
var settings_button: Button
var companions_button: Button
var _pointer: HandPointer
var orders_panel: OrdersPanel
var challenge_panel: ChallengePanel
var logo: TextureRect
var bubble: SpeechBubble
var tip: Dictionary = {}
var dock: WoodDock
var coins_pill: PanelContainer
var level_chip: Control
var level_label: Label
var level_bar: ProgressBar
var panel: MetaModal
var _root: Control
var _settings: SettingsPanel
var _badges: Dictionary = {}


## Place de chaque zone (px, repère de la zone sûre), partagée avec TitleStage.
static func layout(canvas: Vector2) -> Dictionary:
	var dock_y := canvas.y - DOCK_H
	var play_h := clampf(canvas.y * 0.105, 205.0, 240.0)
	var play := Rect2((canvas.x - PLAY_W) * 0.5, dock_y - TAB_MAIN_RISE - 34.0 - play_h, PLAY_W, play_h)
	var logo_h := clampf(canvas.y * 0.2, 340.0, 480.0)
	var logo_w := logo_h * LOGO_RATIO
	var logo_rect := Rect2((canvas.x - logo_w) * 0.5, EDGE + TOP_BAR + 6.0, logo_w, logo_h)
	var hero_top := logo_rect.end.y + 6.0
	return {
		"logo": logo_rect,
		"hero": Rect2(-HERO_SHIFT, hero_top, canvas.x, play.position.y - 24.0 - hero_top),
		"play": play,
		"dock": Rect2(0, dock_y, canvas.x, DOCK_H),
	}


func _ready() -> void:
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	ScreenFit.fit_to_safe(_root)
	var canvas := ScreenFit.safe_rect(get_viewport()).size
	var places := layout(canvas)

	_build_hero_area(places)
	_build_logo(places["logo"])
	_build_play(places["play"])
	_build_dock(places["dock"])
	_build_top_bar(canvas)

	_root.add_child(_pointer)  # au-dessus du dock
	# Entrée en cascade, puis vie discrète (Jouer respire, logo flotte).
	var order: Array[Control] = [logo, level_chip, coins_pill, settings_button, play_button, bubble]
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
	Companions.changed.connect(refresh_meta)
	Rush.changed.connect(refresh_meta)
	Seasons.changed.connect(refresh_meta)
	IAP.changed.connect(refresh_meta)
	CloudSave.changed.connect(_on_cloud)
	Locale.changed.connect(_on_locale_changed)
	refresh_meta()
	# Cadeau du jour disponible : la fenêtre s'ouvre d'elle-même à l'arrivée.
	if DailyRewards.can_claim():
		get_tree().create_timer(0.6).timeout.connect(func() -> void:
			if is_inside_tree() and panel == null and _settings == null:
				open_feature(ProgressionCore.DAILY))


# ---------------------------------------------------------------- Construction

func _build_logo(at: Rect2) -> void:
	logo = TextureRect.new()
	logo.texture = load(LOGO)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.position = at.position
	logo.size = at.size
	_root.add_child(logo)


## Zone de la mascotte (elle réagit au toucher) et sa bulle.
func _build_hero_area(places: Dictionary) -> void:
	var hero: Rect2 = places["hero"]
	var area := Control.new()
	area.name = "HeroArea"
	area.size = Vector2(hero.size.y * 0.62, hero.size.y * 0.72)
	area.position = Vector2(hero.get_center().x - area.size.x * 0.5, hero.position.y)
	area.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			mascot_pressed.emit())
	_root.add_child(area)
	bubble = SpeechBubble.new(BUBBLE_W)
	bubble.position.x = hero.size.x - BUBBLE_W - EDGE
	_root.add_child(bubble)
	bubble.center_on(hero.position.y + hero.size.y * 0.25)
	bubble.pressed.connect(func() -> void: follow_tip())
	# Compagnons et tenues : à portée de la mascotte, sous sa bulle.
	companions_button = round_button("tenue_roi", COMPANIONS_PX)
	companions_button.position = Vector2(bubble.position.x + (BUBBLE_W - COMPANIONS_PX) * 0.5,
		hero.position.y + hero.size.y * 0.25 + 104.0)
	companions_button.pressed.connect(open_companions)
	_root.add_child(companions_button)
	var name_pill := PanelContainer.new()
	name_pill.theme_type_variation = &"Pill"
	name_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_pill.add_theme_stylebox_override("panel", PowerupBar._small_pill())
	name_pill.add_child(MetaUi.tlabel("TITLE_COMPANIONS", [], 30, UiTheme.INK, true))
	companions_button.add_child(name_pill)
	name_pill.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	name_pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	name_pill.position.y = COMPANIONS_PX - 26.0
	_badges[COMPANIONS] = _add_badge(companions_button, Vector2(COMPANIONS_PX - 44.0, -10.0))
	_pointer = HandPointer.new()


func _build_play(at: Rect2) -> void:
	play_button = Button.new()
	Loc.set_text(play_button, "MENU_PLAY")
	play_button.theme_type_variation = &"ButtonGreenBig"
	play_button.position = at.position
	play_button.size = at.size
	play_button.custom_minimum_size = at.size
	play_button.add_theme_font_size_override("font_size", 112)
	play_button.pressed.connect(func() -> void: play_pressed.emit())
	_root.add_child(play_button)
	play_button.add_child(ShineSweep.new())


func _build_dock(at: Rect2) -> void:
	dock = WoodDock.new()
	dock.position = at.position
	dock.size = at.size
	_root.add_child(dock)
	var n := 5
	var w := (at.size.x - 24.0) / n
	var tab := Vector2(w, at.size.y - 52.0)
	var big := Vector2(w, at.size.y + TAB_MAIN_RISE)
	album_button = DockTab.new("TITLE_ALBUM", "album", tab)
	village_button = DockTab.new("TITLE_VILLAGE_TAB", "village", big, true)
	modes_button = DockTab.new("TITLE_MODES", "challenge", tab)
	gifts_button = DockTab.new("TITLE_GIFTS", "gift", tab)
	shop_tab = DockTab.new("FEATURE_SHOP", "shop", tab)
	shop_tab.pressed.connect(open_shop)
	var tabs: Array[DockTab] = [shop_tab, album_button, village_button, modes_button, gifts_button]
	for i in n:
		var t := tabs[i]
		t.position = Vector2(12.0 + w * i, at.end.y - t.size.y - 4.0)
		_root.add_child(t)
	album_button.pressed.connect(open_feature.bind(ProgressionCore.ALBUM))
	village_button.pressed.connect(func() -> void: village_pressed.emit())
	modes_button.pressed.connect(open_modes)
	gifts_button.pressed.connect(open_gifts)
	_badges[ProgressionCore.VILLAGE] = _add_badge(village_button, village_button.badge_position())
	_badges[MODES] = _add_badge(modes_button, modes_button.badge_position())
	_badges[GIFTS] = _add_badge(gifts_button, gifts_button.badge_position())


## Niveau à gauche, pièces au centre (la Boutique s'ouvre d'ici), Réglages.
func _build_top_bar(canvas: Vector2) -> void:
	level_chip = _level_chip()
	level_chip.position = Vector2(EDGE, EDGE)
	_root.add_child(level_chip)
	settings_button = round_button("settings", TOP_BAR)
	settings_button.position = Vector2(canvas.x - EDGE - TOP_BAR, EDGE)
	settings_button.pressed.connect(open_settings)
	_root.add_child(settings_button)
	_badges[SETTINGS] = _add_badge(settings_button, Vector2(TOP_BAR - 46.0, -14.0))
	coins_pill = MetaUi.coin_pill(Wallet.coins(), 48)
	ShopPanel.link_pill(coins_pill, open_shop)
	_root.add_child(coins_pill)
	coins_pill.resized.connect(_place_coins)
	_place_coins()


## Collée aux Réglages : la largeur suit le nombre de pièces.
func _place_coins() -> void:
	coins_pill.position = Vector2(settings_button.position.x - 20.0 - coins_pill.size.x,
		EDGE + (TOP_BAR - coins_pill.size.y) * 0.5)


## Étoile dorée à cheval sur une pastille : niveau et progression.
func _level_chip() -> Control:
	var holder := Control.new()
	holder.size = Vector2(330, TOP_BAR)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill := PanelContainer.new()
	pill.theme_type_variation = &"Pill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.position = Vector2(44, 6)
	pill.size = Vector2(286, TOP_BAR - 16.0)
	holder.add_child(pill)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inset := MarginContainer.new()
	inset.add_theme_constant_override("margin_left", 36)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.add_child(col)
	pill.add_child(inset)
	level_label = MetaUi.label("", 38, UiTheme.INK, true)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_label.add_theme_constant_override("line_spacing", 0)
	col.add_child(level_label)
	level_bar = MetaUi.progress_bar(18, UiTheme.WAX_YELLOW)
	level_bar.max_value = 1.0
	col.add_child(level_bar)
	var star := TextureRect.new()
	star.texture = load("res://assets/ui/hud/star.png")
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.position = Vector2(-8, -4)
	star.size = Vector2(TOP_BAR, TOP_BAR)
	holder.add_child(star)
	return holder


# ---------------------------------------------------------------- Bulle

func _refresh_tip() -> void:
	tip = HeroTips.pick({
		HeroTips.GUIDE: VillageGuide.wanted() and Village.has_action(),
		HeroTips.COMPANIONS: Companions.has_action(),
		HeroTips.DAILY: MenuHubPanel.has_news(ProgressionCore.DAILY),
		HeroTips.MISSIONS: MenuHubPanel.has_news(ProgressionCore.MISSIONS),
		HeroTips.ACHIEVEMENTS: MenuHubPanel.has_news(ProgressionCore.ACHIEVEMENTS),
		HeroTips.VILLAGE: Village.has_action(),
		HeroTips.CHALLENGE: MenuHubPanel.has_news(ProgressionCore.CHALLENGE),
		HeroTips.SEASON: MenuHubPanel.has_news(MenuHubPanel.SEASON),
	}, SaveManager.best_score)
	bubble.say(tip["key"], tip["args"])
	_pointer.point_at(village_button if tip["id"] == HeroTips.GUIDE else null)


## La bulle mène droit à ce qu'elle annonce.
func follow_tip() -> void:
	match tip["id"]:
		HeroTips.VILLAGE, HeroTips.GUIDE: village_pressed.emit()
		HeroTips.COMPANIONS: open_companions()
		HeroTips.RECORD, HeroTips.WELCOME: play_pressed.emit()
		HeroTips.SEASON: open_season()
		_: open_feature(tip["id"])


## Défi du jour, Commandes, Rush, Classement.
func open_modes() -> MetaModal:
	return _open_hub("TITLE_MODES", MenuHubPanel.MODES)


## Cadeau du jour, Missions, Succès, Saison.
func open_gifts() -> MetaModal:
	return _open_hub("TITLE_GIFTS", MenuHubPanel.GIFTS)


func _open_hub(title: String, entries: Array[StringName]) -> MetaModal:
	if panel:
		panel.close()
	var hub := MenuHubPanel.new(title, entries)
	hub.entry_pressed.connect(open_entry)
	return _show_panel(hub)


## Destination d'une ligne de Modes ou Cadeaux.
func open_entry(id: StringName) -> MetaModal:
	match id:
		MenuHubPanel.RANKING: return open_ranking()
		MenuHubPanel.SEASON: return open_season()
		_: return open_feature(id)


func open_season() -> MetaModal:
	var def := Seasons.current()
	if def == null:
		return null
	if panel:
		panel.close()
	var sp := SeasonPanel.new(def)
	sp.village_requested.connect(func() -> void:
		sp.close()
		village_pressed.emit())
	return _show_panel(sp)


## Toujours ouverte : sans store, elle ne propose que les compagnons et tenues.
func open_shop() -> MetaModal:
	if panel:
		panel.close()
	return _show_panel(ShopPanel.new())


func open_companions() -> MetaModal:
	if panel:
		panel.close()
	return _show_panel(CompanionsPanel.new())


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
## n'est affiché ; sinon la pastille des Réglages la signale.
func _on_cloud() -> void:
	refresh_meta()
	if CloudSave.state == CloudSave.State.CONFLICT and panel == null and _settings == null:
		open_account()


## Petit cadenas (masqué une fois la fonctionnalité débloquée).
static func _add_lock(parent: Control, pos: Vector2, px: float) -> void:
	var t := TextureRect.new()
	t.name = LOCK
	t.texture = load(ICON_DIR + "cadenas.png")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = pos
	t.size = Vector2(px, px)
	t.visible = false
	parent.add_child(t)


## Verrouillé : icône un peu éteinte + cadenas ; le dessin reste reconnaissable.
static func _set_locked(b: Button, locked: bool) -> void:
	(b.get_node(LOCK) as CanvasItem).visible = locked
	var icon := b.get_node_or_null("Icon") as CanvasItem
	if icon:
		icon.modulate = Color(DIMMED, 0.62) if locked else Color.WHITE
	else:
		b.self_modulate = DIMMED if locked else Color.WHITE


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


func _add_badge(parent: Control, at: Vector2) -> Control:
	var badge := MetaUi.badge("!")
	badge.position = at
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
	_badges[SETTINGS].visible = CloudSave.state in [CloudSave.State.CONFLICT, CloudSave.State.NEWER,
		CloudSave.State.DAMAGED]
	Loc.set_text(level_label, "META_LEVEL", [Progression.level()])
	level_bar.value = Progression.core.progress_ratio()
	_badges[ProgressionCore.VILLAGE].visible = Village.has_action()
	_badges[COMPANIONS].visible = Companions.has_action()
	_badges[MODES].visible = MenuHubPanel.any_news(MenuHubPanel.MODES)
	_badges[GIFTS].visible = MenuHubPanel.any_news(MenuHubPanel.GIFTS)
	album_button.set_level_required(0 if Progression.is_unlocked(ProgressionCore.ALBUM)
		else Progression.unlock_level(ProgressionCore.ALBUM))
	_refresh_tip()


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
