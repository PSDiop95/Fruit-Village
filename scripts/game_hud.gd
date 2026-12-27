class_name GameHud
extends CanvasLayer
## HUD final (M3) : score en gros chiffres (compteur roulant), record, bouton
## pause, bulle « Suivant » avec le vrai modèle 3D, barre « prochain fruit
## jamais atteint », jauge de danger, menu pause, écran de fin.
## Combos / bandeaux : Juice.

## L'écran de fin ou la pause demande le retour au titre.
signal menu_requested
## V2-1 : « Commande suivante » (écran de résultat).
signal next_order_requested

const HUD_DIR := "res://assets/ui/hud/"
const SCORE_GOLD := Color("ffc93a")

var _game: Game
var _cfg: JuiceConfig
var _root: Control
var _score: Label
var _best: Label
var _star: TextureRect
var _star_tween: Tween
var _flyers: Array[TextureRect] = []
var _fact: PanelContainer
var _fact_title: Label
var _fact_text: Label
var _fact_thumb: FruitThumb
var _fact_tween: Tween
var _next: Label
var _next_thumb: FruitThumb
var _goal_label: Label
var _goal_bar: ProgressBar
var _danger: ProgressBar
var _pause_button: TextureButton
var _pause_dim: BlurBackdrop
var _pause_panel: PanelContainer
var _settings: SettingsPanel
## Écran de fin (construit à la fin de la première partie) et sa carte.
var _over: GameOverScreen
var _over_panel: PanelContainer
## Stats de la partie (écran de fin).
var merges: int = 0
var best_combo: int = 1
var play_time: float = 0.0
var _target_score: int = 0
var _shown_score: float = 0.0
var _roll_speed: float = 0.0
var _pulse_tween: Tween
var _goal_rank: int = -1
## M4
var powerup_bar: PowerupBar
var level_popup: LevelUpPopup
var modal_root: Control
## V2-2
var fever_gauge: FeverGauge
var rush_timer: RushTimer
var tutorial: TutorialHint
var _goal: PanelContainer
## V2-5 : échelle des fruits (parties sans objectif de Commande).
var evolution: EvolutionStrip


func bind(game: Game) -> void:
	_game = game
	_cfg = game.juice_config
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	game.score_changed.connect(_on_score)
	game.game_over.connect(_on_game_over)
	game.merged.connect(func(_r: int, _p: Vector3, _pts: int, combo: int) -> void:
		merges += 1
		best_combo = maxi(best_combo, combo))
	game.fruit_discovered.connect(func(_r: int) -> void: _refresh_goal())
	game.revived.connect(_on_revived)
	if game.meta and game.meta.order_run:
		game.meta.order_run.progressed.connect(_refresh_goal)
	_score.text = "0"
	Loc.set_text(_best, "HUD_RECORD", [game.best_score()])
	_refresh_goal()
	if game.has_extras():
		fever_gauge = FeverGauge.new()
		fever_gauge.position = Vector2(18, 254)
		_root.add_child(fever_gauge)
		fever_gauge.bind(game)
	_goal.visible = game.is_order()
	if not game.is_order() and not game.is_rush():
		evolution = EvolutionStrip.new()
		var x := 206.0 if game.has_extras() else 60.0
		evolution.position = Vector2(x, 294)
		evolution.size = Vector2(1080.0 - 24.0 - x, 90)
		_root.add_child(evolution)
		evolution.bind(game)
	if game.is_rush():
		rush_timer = RushTimer.new()
		rush_timer.position = Vector2(270, 316)
		_root.add_child(rush_timer)
		rush_timer.bind(game)
	# Fenêtres méta en partie (offre de power-up, niveau supérieur) : calque
	# au-dessus des textes Juice (calque 5).
	var modal_layer := CanvasLayer.new()
	modal_layer.layer = 10
	modal_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(modal_layer)
	modal_root = Control.new()
	modal_root.theme = UiTheme.get_theme()
	modal_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_layer.add_child(modal_root)
	if game.powerups and game.allows_powerups():
		powerup_bar = PowerupBar.new()
		_root.add_child(powerup_bar)
		powerup_bar.modal_host = modal_root
		powerup_bar.bind(game.powerups)
	if game.powerups:
		game.powerups.ability_used.connect(_announce_ability)


	if TutorialHint.wanted(game):
		tutorial = TutorialHint.new()
		_root.add_child(tutorial)
		tutorial.ability_button = powerup_bar.ability_button if powerup_bar else null
		tutorial.bind(game)


## Capacité du compagnon : son nom en grand, un instant.
func _announce_ability(d: CompanionDef) -> void:
	var l := MetaUi.outlined("", 84, UiTheme.WAX_YELLOW, 26)
	Loc.set_text(l, d.key("POWER"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = Vector2(0, _root.size.y * 0.4)
	l.size = Vector2(1080, 130)
	_root.add_child(l)
	UiJuice.pop_in(l)
	var tw := l.create_tween().set_ignore_time_scale(true)
	tw.tween_interval(1.1)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)


func _build() -> void:
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	ScreenFit.fit_to_safe(_root)

	# --- Bandeau haut : planche du score | bouton pause | anneau « Suivant »
	# (éléments peints : assets/ui/hud/, découpés par tools/prepare_ui_art.gd)
	var plank := _texture_rect(HUD_DIR + "score_plank.png", Rect2(158, 14, 500, 254))
	_root.add_child(plank)
	var star := _texture_rect(HUD_DIR + "star.png", Rect2(46, 52, 146, 146))
	star.pivot_offset = Vector2(73, 73)
	plank.add_child(star)
	_star = star
	_score = _wood_label(104, SCORE_GOLD, 22)
	_score.position = Vector2(196, 34)
	_score.size = Vector2(290, 130)
	plank.add_child(_score)
	_best = _wood_label(40, UiTheme.CREAM, 12)
	_best.position = Vector2(150, 166)
	_best.size = Vector2(340, 56)
	plank.add_child(_best)

	_pause_button = TextureButton.new()
	_pause_button.texture_normal = load(HUD_DIR + "pause.png")
	_pause_button.ignore_texture_size = true
	_pause_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_pause_button.position = Vector2(16, 58)
	_pause_button.size = Vector2(136, 136)
	_pause_button.pivot_offset = Vector2(68, 68)
	_pause_button.button_down.connect(func() -> void:
		UiJuice.click()
		_press_bounce(_pause_button, 0.88))
	_pause_button.button_up.connect(func() -> void: _press_bounce(_pause_button, 1.0))
	_pause_button.pressed.connect(open_pause)
	_root.add_child(_pause_button)

	var ring := _texture_rect(HUD_DIR + "next_ring.png", Rect2(1080 - 262, 34, 236, 215))
	_root.add_child(ring)
	_next_thumb = FruitThumb.new()
	_next_thumb.position = Vector2(48, 38)
	_next_thumb.size = Vector2(140, 140)
	ring.add_child(_next_thumb)
	# Étiquette « Suivant » à cheval sur le haut de l'anneau, nom dessous.
	var tag := CenterContainer.new()
	tag.position = Vector2(-20, -26)
	tag.size = Vector2(276, 56)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_child(tag)
	var tag_pill := PanelContainer.new()
	tag_pill.theme_type_variation = &"Pill"
	tag_pill.add_theme_stylebox_override("panel", PowerupBar._small_pill())
	tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(tag_pill)
	var nt := MetaUi.label("", 32, UiTheme.INK, true)
	Loc.set_text(nt, "HUD_NEXT")
	tag_pill.add_child(nt)
	_next = _wood_label(38, Color.WHITE, 14)
	_next.position = Vector2(-20, 194)
	_next.size = Vector2(276, 56)
	ring.add_child(_next)

	# --- Objectifs d'une Commande (ailleurs : EvolutionStrip)
	_goal = PanelContainer.new()
	_goal.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_goal.offset_top = 286
	_goal.offset_left = 60
	_goal.offset_right = -60
	_goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gs := StyleBoxFlat.new()
	gs.bg_color = Color(UiTheme.INK, 0.62)
	gs.set_corner_radius_all(40)
	gs.set_border_width_all(4)
	gs.border_color = Color(UiTheme.CREAM, 0.85)
	gs.content_margin_left = 34
	gs.content_margin_right = 34
	gs.content_margin_top = 6
	gs.content_margin_bottom = 16
	_goal.add_theme_stylebox_override("panel", gs)
	_root.add_child(_goal)
	var goal := VBoxContainer.new()
	goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal.add_child(goal)
	_goal_label = Label.new()
	_goal_label.theme_type_variation = &"LabelSmall"
	_goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_label.add_theme_color_override("font_color", UiTheme.CREAM)
	_goal_label.add_theme_color_override("font_outline_color", UiTheme.INK)
	_goal_label.add_theme_constant_override("outline_size", 14)
	goal.add_child(_goal_label)
	_goal_bar = ProgressBar.new()
	_goal_bar.show_percentage = false
	_goal_bar.custom_minimum_size = Vector2(0, 26)
	_goal_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal.add_child(_goal_bar)

	_danger = ProgressBar.new()
	_danger.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_danger.offset_top = 402
	_danger.offset_bottom = 418
	_danger.offset_left = 150
	_danger.offset_right = -150
	_danger.show_percentage = false
	_danger.max_value = 1.0
	_danger.modulate = Color(1, 0.25, 0.2)
	_danger.visible = false
	_danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_danger)

	# Préchauffés : aucune création de nœud pendant la partie (étoiles volantes,
	# carte « Le savais-tu ? », dont la miniature ne rend que si elle est visible).
	for i in maxi(_cfg.fly_pool_size, 1):
		_new_flyer()
	_build_fact_card()

	# Pause et fin de partie : construits à la première ouverture (partie plus
	# rapide à lancer, aucun SubViewport inutile pendant le jeu).


func _texture_rect(path: String, r: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Texte « bois » : police d'affichage, contour brun épais, ombre portée.
static func _wood_label(font_size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = UiTheme.display_font()
	ls.font_size = font_size
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = UiTheme.INK
	ls.shadow_size = 0
	ls.shadow_color = Color(0.1, 0.05, 0.02, 0.45)
	ls.shadow_offset = Vector2(0, font_size * 0.06)
	l.label_settings = ls
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Carte « Le savais-tu ? » (premier fruit découvert) : glisse depuis la
## droite sous le bandeau, reste fact_card_time s, repart. Ne bloque pas le
## jeu (aucune saisie interceptée, pas de pause).
func show_fact(rank: int) -> void:
	var def := _game.catalog.get_def(rank)
	if _fact == null:
		_build_fact_card()
	Loc.set_text(_fact_title, "FRUIT_DISCOVERED", [Loc.fruit_name_key(def.id)])
	Loc.set_text(_fact_text, "%s", [Loc.data_key("FRUIT", def.id, "FACT")])
	_fact_thumb.set_fruit(rank)
	_fact_thumb.pop()
	if _fact_tween:
		_fact_tween.kill()
	_fact.visible = true
	_fact.position.x = 1100.0
	_fact_tween = create_tween().set_ignore_time_scale(true)
	_fact_tween.tween_property(_fact, "position:x", 40.0, 0.4).set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	_fact_tween.tween_interval(_cfg.fact_card_time)
	_fact_tween.tween_property(_fact, "position:x", -1100.0, 0.3).set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_IN)
	_fact_tween.tween_callback(func() -> void: _fact.visible = false)


func fact_visible() -> bool:
	return _fact != null and _fact.visible


func _build_fact_card() -> void:
	_fact = PanelContainer.new()
	_fact.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fact.position = Vector2(40, 440)
	_fact.custom_minimum_size = Vector2(1000, 0)
	_fact.size = Vector2(1000, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.CREAM
	sb.border_color = UiTheme.INK
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(36)
	sb.set_content_margin_all(22)
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 6)
	_fact.add_theme_stylebox_override("panel", sb)
	_root.add_child(_fact)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fact.add_child(row)
	_fact_thumb = FruitThumb.new()
	_fact_thumb.custom_minimum_size = Vector2(170, 170)
	_fact_thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_fact_thumb)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var head := Label.new()
	Loc.set_text(head, "HUD_DID_YOU_KNOW")
	head.add_theme_font_size_override("font_size", 34)
	head.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	col.add_child(head)
	_fact_title = Label.new()
	_fact_title.add_theme_font_override("font", UiTheme.display_font())
	_fact_title.add_theme_font_size_override("font_size", 52)
	_fact_title.add_theme_color_override("font_color", UiTheme.WAX_ORANGE)
	_fact_title.add_theme_color_override("font_outline_color", UiTheme.INK)
	_fact_title.add_theme_constant_override("outline_size", 10)
	col.add_child(_fact_title)
	_fact_text = Label.new()
	_fact_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fact_text.custom_minimum_size = Vector2(760, 0)
	_fact_text.add_theme_font_size_override("font_size", 36)
	_fact_text.add_theme_color_override("font_color", UiTheme.INK)
	col.add_child(_fact_text)
	_fact.visible = false
	# Préchauffe le halo du fruit précieux (créé à la première demande).
	_fact_thumb.set_fruit(_game.catalog.max_rank())


## Étoiles qui volent d'un point de l'écran (fusion) jusqu'à l'étoile du
## score, en arc ; chaque arrivée fait sauter l'étoile. Poolées.
func fly_points(from: Vector2, count: int) -> void:
	var to := _star.global_position + _star.size * 0.5
	for i in count:
		var s := _free_flyer()
		var start := from + Vector2(randf_range(-40, 40), randf_range(-40, 40))
		# Point de contrôle : arc vers le haut et vers l'extérieur.
		var ctrl := start.lerp(to, 0.3) + Vector2(randf_range(-180, 180), -260)
		s.visible = true
		s.position = start - s.size * 0.5
		s.scale = Vector2.ZERO
		var tw := create_tween().set_ignore_time_scale(true)
		tw.tween_interval(i * _cfg.fly_stagger)
		tw.tween_property(s, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(t: float) -> void:
			var a := start.lerp(ctrl, t)
			var b := ctrl.lerp(to, t)
			s.position = a.lerp(b, t) - s.size * 0.5
			s.rotation = t * TAU * 0.75
			s.scale = Vector2.ONE * lerpf(1.0, 0.55, t), 0.0, 1.0, _cfg.fly_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			s.visible = false
			_bump_star())


func _free_flyer() -> TextureRect:
	for f in _flyers:
		if not f.visible:
			return f
	return _flyers[0]  # pool plein : on recycle la plus ancienne


func _new_flyer() -> void:
	var t := _texture_rect(HUD_DIR + "star.png", Rect2(0, 0, 64, 64))
	t.pivot_offset = Vector2(32, 32)
	t.visible = false
	_root.add_child(t)
	_flyers.append(t)


func _bump_star() -> void:
	if _star_tween:
		_star_tween.kill()
	_star.scale = Vector2.ONE * 1.35
	_star_tween = create_tween().set_ignore_time_scale(true)
	_star_tween.tween_property(_star, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC) \
		.set_ease(Tween.EASE_OUT)


func flyers_visible() -> int:
	var n := 0
	for f in _flyers:
		n += int(f.visible)
	return n


## Bouton qui s'enfonce puis rebondit (élastique).
func _press_bounce(c: Control, target: float) -> void:
	var tw := create_tween().set_ignore_time_scale(true)
	if target < 1.0:
		tw.tween_property(c, "scale", Vector2.ONE * target, 0.06)
	else:
		tw.tween_property(c, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC) \
			.set_ease(Tween.EASE_OUT)


func _dim() -> BlurBackdrop:
	var d := BlurBackdrop.new()
	d.visible = false
	_root.add_child(d)
	return d


## Panneau centré à l'écran (CenterContainer plein écran, visible avec le panneau).
func _centered_panel(width: float) -> PanelContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var p := PanelContainer.new()
	p.theme_type_variation = &"PanelCard"
	p.custom_minimum_size = Vector2(width, 0)
	p.visible = false
	center.add_child(p)
	return p


func _button(text: String, variation: StringName, cb: Callable) -> Button:
	var b := Button.new()
	Loc.set_text(b, text)
	b.theme_type_variation = variation
	b.custom_minimum_size = Vector2(560, 124)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(cb)
	return b


func _build_pause() -> void:
	if _pause_panel:
		return
	_pause_dim = _dim()
	_pause_panel = _centered_panel(760)
	_pause_panel.theme_type_variation = &"PanelStall"
	Awning.attach(_pause_panel, Awning.ORANGE)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 30)
	_pause_panel.add_child(box)
	var t := Label.new()
	Loc.set_text(t, "PAUSE_TITLE")
	t.theme_type_variation = &"LabelStall"
	t.add_theme_font_size_override("font_size", 78)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.custom_minimum_size = Vector2(0, MetaModal.HEAD_H)
	box.add_child(t)
	var gap := Control.new()  # bas de l'auvent
	gap.custom_minimum_size = Vector2(0, 22)
	box.add_child(gap)
	box.add_child(_button("PAUSE_RESUME", &"ButtonGreen", close_pause))
	box.add_child(_button("MENU_SETTINGS", &"Button", open_settings))
	box.add_child(_button("GAMEOVER_MENU", &"ButtonCream", func() -> void:
		close_pause()
		menu_requested.emit()))
	UiJuice.bounce_all(_pause_panel)


func _build_game_over() -> void:
	if _over:
		return
	_over = GameOverScreen.new()
	_root.add_child(_over)
	_over.setup(_cfg)
	_over_panel = _over.card
	_over.replay_pressed.connect(func() -> void: _game.restart())
	_over.menu_pressed.connect(func() -> void: menu_requested.emit())
	_over.share_pressed.connect(open_share)
	_over.village_pressed.connect(func() -> void: _game.go_to_village())
	_over.continue_accepted.connect(_on_continue_accepted)
	_over.continue_declined.connect(_finalize_and_show)
	_over.double_pressed.connect(_on_double_pressed)


# ---------------------------------------------------------------- Pause / réglages

func is_paused() -> bool:
	return (_pause_panel != null and _pause_panel.visible) or _settings != null


func open_pause() -> void:
	_build_pause()
	if _game.is_over or _pause_panel.visible:
		return
	get_tree().paused = true
	_pause_dim.fade_in(0.25)
	_pause_panel.visible = true
	UiJuice.pop_in(_pause_panel)


func close_pause() -> void:
	if _settings:
		_settings.close()
	if _pause_panel:
		_pause_dim.visible = false
		_pause_panel.visible = false
	get_tree().paused = false


func open_settings() -> SettingsPanel:
	if _settings:
		return _settings
	_build_pause()
	_pause_panel.visible = false
	_settings = SettingsPanel.new()
	_root.add_child(SettingsPanel.centered(_settings))
	UiJuice.pop_in(_settings)
	_settings.quality_changed.connect(func(q: int) -> void: _game.set_quality(VisualQuality.resolve(q)))
	_settings.closed.connect(func() -> void:
		_settings = null
		if _pause_dim.visible:
			_pause_panel.visible = true)
	return _settings


func _notification(what: int) -> void:
	# Mise en pause automatique quand l'appli passe en arrière-plan (sauf
	# pendant une pub, qui gère elle-même pause et reprise, ou la visée).
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _game and not _game.is_over \
			and not AdsManager.is_showing() and not (_game.powerups and _game.powerups.aiming):
		open_pause()


# ---------------------------------------------------------------- Infos de partie

func set_next(rank: int, def: FruitDef) -> void:
	if _next == null:
		return
	Loc.set_text(_next, "%s", [Loc.fruit_name_key(def.id)])
	if _next_thumb.current_rank() != rank:
		_next_thumb.set_fruit(rank)
		_next_thumb.pop()


func set_danger(ratio: float) -> void:
	if _danger == null:
		return
	_danger.visible = ratio > 0.01
	_danger.value = ratio


## Objectif visible : le prochain fruit jamais atteint (record + 1).
func _refresh_goal() -> void:
	if _game.is_order() and _game.meta and _game.meta.order_run:
		var run := _game.meta.order_run
		Loc.set_text(_goal_label, "%s", [OrdersPanel.progress_text.bind(run)])
		var n := run.order.objective_count()
		var done := 0
		for i in n:
			if run.objective_done(i):
				done += 1
		_goal_bar.max_value = float(maxi(n, 1))
		_goal_bar.value = float(done)
		return
	var cat := _game.catalog
	var best := maxi(SaveManager.best_rank, _game.max_rank_reached)
	var target := mini(best + 1, cat.max_rank())
	_goal_rank = target
	if best >= cat.max_rank():
		Loc.set_text(_goal_label, "HUD_GOAL_BAOBAB")
	else:
		Loc.set_text(_goal_label, "HUD_GOAL_REACH",
			[Loc.data_key("FRUIT", cat.get_def(target).id, "GOAL")])
	_goal_bar.max_value = float(target)
	_goal_bar.value = float(_game.max_rank_reached)



## Score affiché = valeur qui roule vers le vrai score (interpolation).
func displayed_score() -> int:
	return int(round(_shown_score))


func _on_score(s: int) -> void:
	_target_score = s
	_roll_speed = maxf((s - _shown_score) / maxf(_cfg.score_roll_time, 0.01), 1.0)
	Loc.set_text(_best, "HUD_RECORD", [maxi(_game.best_score(), s)])
	_goal_bar.value = float(_game.max_rank_reached)
	# Pulse à chaque gain
	if _pulse_tween:
		_pulse_tween.kill()
	_score.pivot_offset = _score.size * 0.5
	_score.scale = Vector2.ONE * _cfg.score_pulse_scale
	_star.scale = Vector2.ONE * (_cfg.score_pulse_scale + 0.1)
	_star.rotation = -0.35
	_pulse_tween = create_tween().set_ignore_time_scale(true).set_parallel()
	_pulse_tween.tween_property(_score, "scale", Vector2.ONE, _cfg.score_pulse_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pulse_tween.tween_property(_star, "scale", Vector2.ONE, _cfg.score_pulse_time * 2.5) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_pulse_tween.tween_property(_star, "rotation", 0.0, _cfg.score_pulse_time * 2.5) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _cfg == null:
		return
	# Temps réel : le compteur ne ralentit pas pendant hit-stop / ralentis.
	var dt := delta / maxf(Engine.time_scale, 0.01)
	if _shown_score < _target_score:
		_shown_score = minf(_shown_score + _roll_speed * dt, _target_score)
		_score.text = str(displayed_score())
	if not _game.is_over and not get_tree().paused:
		play_time += delta


func _on_game_over(score: int, max_rank: int, is_record: bool) -> void:
	if _game.is_order():
		_show_order_result()
		return
	_build_game_over()
	_target_score = score
	_shown_score = score
	_score.text = str(score)
	_danger.visible = false
	_pause_button.visible = false
	if powerup_bar:
		powerup_bar.refresh()
	_share_record = is_record
	_over.show_results(score, max_rank, _game.catalog.get_def(max_rank), is_record,
		_game.best_score(), merges, best_combo, play_time)
	if _game.is_rush() and _game.rush.time_left <= 0.0:
		_over.set_ribbon("RUSH_TIME_UP")
	if _game.meta and _game.meta.can_continue():
		AdsManager.offer(AdsConfig.CONTINUE)
		_over.show_continue_offer(AdsManager.config.continue_offer_seconds)
	else:
		_finalize_and_show()


# ---------------------------------------------------------------- M4 : Continuer, récompenses

func _on_continue_accepted() -> void:
	var cfg := AdsManager.config
	var started := AdsManager.show_rewarded(AdsConfig.CONTINUE, func() -> void:
		_game.continue_game(cfg.continue_remove_count, cfg.continue_max_per_game),
		func(rewarded: bool) -> void:
			if not rewarded:
				_finalize_and_show())
	if not started:
		_finalize_and_show()


func _on_revived() -> void:
	if _over:
		_over.visible = false
	_pause_button.visible = true
	if powerup_bar:
		powerup_bar.refresh()


## Clôture de la partie (pièces, XP, missions) et affichage des récompenses.
func _finalize_and_show() -> void:
	if _game.meta == null or _over == null:
		return
	var summary := _game.meta.finalize(&"overflow")
	if _game.is_challenge():
		_show_challenge_result(summary)
		return
	var can_double := AdsManager.is_rewarded_ready(AdsConfig.DOUBLE_COINS)
	if can_double and int(summary.get("coins", 0)) > 0:
		AdsManager.offer(AdsConfig.DOUBLE_COINS)
	_over.show_rewards(summary, can_double)
	var levels: Array = summary.get("levels", [])
	if not levels.is_empty():
		var unlocks: Array[StringName] = []
		for lv in levels:
			unlocks.append_array(Progression.core.unlocks_at(lv))
		get_tree().create_timer(0.9, true, false, true).timeout.connect(func() -> void:
			if is_inside_tree():
				show_level_up(levels.back(), int(summary.get("level_coins", 0)), unlocks))


## V2-1 : Défi du jour — pièces / XP sur l'écran de fin (sans « Doubler »),
## puis écran de résultat dédié (meilleur du jour, essais, historique).
var challenge_result: ChallengeResultPanel


func _show_challenge_result(summary: Dictionary) -> void:
	_over.show_rewards(summary, false)
	_over.replay_button.visible = false
	challenge_result = ChallengeResultPanel.new(summary)
	challenge_result.replay_requested.connect(func() -> void: _game.restart())
	challenge_result.share_requested.connect(open_share)
	challenge_result.menu_requested.connect(func() -> void: menu_requested.emit())
	challenge_result.closed.connect(func() -> void: challenge_result = null)
	get_tree().create_timer(0.6, true, false, true).timeout.connect(func() -> void:
		if is_inside_tree() and challenge_result and not challenge_result.is_inside_tree():
			modal_root.add_child(challenge_result))


## V2-6 : image (et clip) de la partie. Sans feuille de partage (iPhone) :
## WhatsApp s'ouvre directement avec le texte.
var share_panel: SharePanel
var _share_record: bool = false


func open_share() -> void:
	if share_panel:
		return
	var moment := ShareText.moment(_game.mode, _game.top_merges, _share_record)
	if not ShareService.sends_files():
		ShareService.share_text(ShareText.message(moment, _game.score), "game_" + moment.to_lower())
		return
	share_panel = SharePanel.new(_game, moment)
	share_panel.closed.connect(func() -> void: share_panel = null)
	modal_root.add_child(share_panel)


## V2-1 : Commande — écran de résultat dédié (étoiles, objectifs, pièces).
var order_result: OrderResultPanel


func _show_order_result() -> void:
	_danger.visible = false
	_pause_button.visible = false
	if powerup_bar:
		powerup_bar.refresh()
	var summary := _game.meta.finalize(&"order_end")
	order_result = OrderResultPanel.new(summary, _game.meta.order_run, _game.order_index)
	order_result.replay_requested.connect(func() -> void: _game.restart())
	order_result.next_requested.connect(func() -> void: next_order_requested.emit())
	order_result.menu_requested.connect(func() -> void: menu_requested.emit())
	modal_root.add_child(order_result)
	var levels: Array = summary.get("levels", [])
	if not levels.is_empty():
		var unlocks: Array[StringName] = []
		for lv in levels:
			unlocks.append_array(Progression.core.unlocks_at(lv))
		get_tree().create_timer(0.9, true, false, true).timeout.connect(func() -> void:
			if is_inside_tree():
				show_level_up(levels.back(), int(summary.get("level_coins", 0)), unlocks))


func show_level_up(level: int, coins: int, unlocks: Array[StringName]) -> LevelUpPopup:
	level_popup = LevelUpPopup.new(level, coins, unlocks)
	modal_root.add_child(level_popup)
	return level_popup


func _on_double_pressed() -> void:
	AdsManager.show_rewarded(AdsConfig.DOUBLE_COINS, func() -> void:
		var extra := _game.meta.grant_double_coins()
		_over.show_doubled(int(_game.meta.summary.get("coins", 0)) + extra))
