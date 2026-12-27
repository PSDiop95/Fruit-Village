class_name GameOverScreen
extends Control
## Écran de fin : voile flou, carte de résultats (ruban titre, mascotte qui
## réagit à côté du plus gros fruit, sur rayons tournants, gros score qui défile, tampon « NOUVEAU RECORD »,
## pastilles de stats), puis Rejouer (respire) et Menu.
## Chorégraphie en temps réel : carte → ruban → fruit → score → tampon → stats → boutons.

signal replay_pressed
signal menu_pressed
## V2-6 : image ou clip de la partie.
signal share_pressed
## V2-2 : « Construire … » (Mon Village).
signal village_pressed
## M4 : offre « Continuer » acceptée / refusée (ou expirée).
signal continue_accepted
signal continue_declined
## M4 : « Doubler les pièces » demandé.
signal double_pressed

const CARD_WIDTH := 900.0
const SHOWCASE_H := 250.0
const SHOWCASE_MIN := 110.0
const RIBBON_ROOM := 78.0
const MISSIONS_MAX := 2
const SCORE_GOLD := Color("ffc93a")

var cfg: JuiceConfig
var _box: VBoxContainer
var card: PanelContainer
var _showcase: Control
var replay_button: Button
var menu_button: Button
var share_button: Button
var score_label: Label
var stamp: Label

var _blur: BlurBackdrop
var _ribbon: PanelContainer
var _ribbon_label: Label
var _thumb: FruitThumb
var _mascot: MascotThumb
var _stats: HBoxContainer
var _rays: Control
var _fruit_name: Label
var _best_label: Label
var _chips: Array[PanelContainer] = []
var _chip_values: Array[Label] = []
var _score: int = 0
var _roll: float = -1.0
var _record: bool = false
## M4 : offre « Continuer », récompenses (pièces, XP, missions).
var continue_box: VBoxContainer
var continue_button: Button
var decline_button: Button
var rewards_box: VBoxContainer
## V2-2 : raccourci vers Mon Village (prochaine construction).
var village_button: Button
var _ribbon_key: String = "GAMEOVER_RIBBON_OVER"
var double_button: Button
var coins_pill: PanelContainer
var _offer_bar: ProgressBar
var _offer_left: float = 0.0
var _offer_total: float = 1.0


func setup(p_cfg: JuiceConfig) -> void:
	cfg = p_cfg
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_blur = BlurBackdrop.new()
	add_child(_blur)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	card = PanelContainer.new()
	card.theme_type_variation = &"PanelCard"
	Awning.attach(card, Awning.RED, 48.0)
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	card.add_child(box)
	_box = box

	var under_awning := Control.new()
	under_awning.custom_minimum_size = Vector2(0, 14)
	box.add_child(under_awning)
	# Vitrine : rayons + plus gros fruit + nom
	var show := Control.new()
	show.custom_minimum_size = Vector2(0, SHOWCASE_H)
	_showcase = show
	show.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(show)
	_rays = Control.new()
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.draw.connect(_draw_rays)
	show.add_child(_rays)
	_thumb = FruitThumb.new()
	_thumb.size = Vector2(SHOWCASE_H, SHOWCASE_H)
	show.add_child(_thumb)
	_mascot = MascotThumb.new()
	show.add_child(_mascot)
	show.resized.connect(func() -> void:
		var c := show.size * 0.5 + Vector2(0, 14)
		_mascot.size = Vector2.ONE * show.size.y * 1.12
		_mascot.position = c + Vector2(-show.size.y * 0.95, -_mascot.size.y * 0.5)
		_thumb.size = Vector2.ONE * show.size.y * 0.8
		_thumb.position = c + Vector2(show.size.y * 0.12, -_thumb.size.y * 0.5)
		_rays.size = Vector2(560, 560)
		_rays.pivot_offset = _rays.size * 0.5
		_rays.position = c - _rays.size * 0.5)
	var cap := Label.new()
	Loc.set_text(cap, "GAMEOVER_BIGGEST_FRUIT")
	cap.theme_type_variation = &"LabelCaption"
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# « PLUS GROS FRUIT  Papaye » sur une ligne.
	var name_row := HBoxContainer.new()
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	name_row.add_theme_constant_override("separation", 18)
	box.add_child(name_row)
	name_row.add_child(cap)
	_fruit_name = Label.new()
	_fruit_name.add_theme_font_override("font", UiTheme.display_font())
	_fruit_name.add_theme_font_size_override("font_size", 54)
	name_row.add_child(_fruit_name)

	# Score
	var score_box := Control.new()
	score_box.custom_minimum_size = Vector2(0, 170)
	score_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(score_box)
	score_label = _big_label(150, SCORE_GOLD, 26)
	score_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	score_box.add_child(score_label)
	stamp = _big_label(44, Color.WHITE, 12)
	Loc.set_text(stamp, "GAMEOVER_NEW_RECORD")
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.WAX_RED
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(5)
	sb.border_color = Color.WHITE
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 4
	sb.content_margin_bottom = 8
	stamp.add_theme_stylebox_override("normal", sb)
	stamp.visible = false
	score_box.add_child(stamp)
	score_box.resized.connect(func() -> void:
		stamp.size = stamp.get_combined_minimum_size()
		stamp.pivot_offset = stamp.size * 0.5
		stamp.position = Vector2(score_box.size.x - stamp.size.x + 10, -28))
	_best_label = Label.new()
	_best_label.theme_type_variation = &"LabelCaption"
	_best_label.add_theme_font_size_override("font_size", 36)
	_best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_best_label)

	# Stats
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 16)
	box.add_child(stats)
	_stats = stats
	for title in ["GAMEOVER_STAT_MERGES", "GAMEOVER_STAT_COMBO", "GAMEOVER_STAT_TIME"]:
		var chip := PanelContainer.new()
		chip.theme_type_variation = &"PanelSection"
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats.add_child(chip)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -6)
		chip.add_child(v)
		var t := Label.new()
		Loc.set_text(t, title)
		t.theme_type_variation = &"LabelCaption"
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		var val := Label.new()
		val.add_theme_font_override("font", UiTheme.display_font())
		val.add_theme_font_size_override("font_size", 54)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(val)
		_chips.append(chip)
		_chip_values.append(val)

	# M4 : récompenses, dans une section M3 (remplie à la clôture de la partie).
	var rewards_sec := PanelContainer.new()
	rewards_sec.theme_type_variation = &"PanelSection"
	rewards_sec.visible = false
	box.add_child(rewards_sec)
	rewards_box = VBoxContainer.new()
	rewards_box.add_theme_constant_override("separation", 8)
	rewards_sec.add_child(rewards_box)
	rewards_box.visibility_changed.connect(func() -> void: rewards_sec.visible = rewards_box.visible)
	rewards_box.visible = false
	# M4 : offre « Continuer » (à la place de Rejouer / Menu tant qu'elle court).
	continue_box = VBoxContainer.new()
	continue_box.add_theme_constant_override("separation", 12)
	continue_box.visible = false
	box.add_child(continue_box)
	continue_button = MetaUi.ad_button("", Vector2(600, 180), func() -> void:
		_close_offer()
		continue_accepted.emit(), 72)
	MetaUi.set_ad_text(continue_button, "GAMEOVER_CONTINUE")
	continue_box.add_child(continue_button)
	var hint := Label.new()
	Loc.set_text(hint, "GAMEOVER_CONTINUE_HINT", [AdsManager.config.continue_remove_count])
	hint.theme_type_variation = &"LabelCaption"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	continue_box.add_child(hint)
	_offer_bar = MetaUi.progress_bar(24, UiTheme.WAX_ORANGE)
	_offer_bar.max_value = 1.0
	continue_box.add_child(_offer_bar)
	decline_button = MetaUi.button("", &"ButtonCream", Vector2(340, 112), func() -> void:
		_close_offer()
		continue_declined.emit())
	Loc.set_text(decline_button, "GAMEOVER_NO_THANKS")
	continue_box.add_child(decline_button)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 4)
	box.add_child(spacer)
	replay_button = Button.new()
	Loc.set_text(replay_button, "GAMEOVER_REPLAY")
	replay_button.theme_type_variation = &"ButtonGreenBig"
	replay_button.add_theme_font_size_override("font_size", 84)
	replay_button.custom_minimum_size = Vector2(600, 180)
	replay_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	replay_button.pressed.connect(func() -> void: replay_pressed.emit())
	box.add_child(replay_button)
	menu_button = Button.new()
	Loc.set_text(menu_button, "GAMEOVER_MENU")
	menu_button.theme_type_variation = &"ButtonCream"
	menu_button.custom_minimum_size = Vector2(290, 112)
	menu_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu_button.pressed.connect(func() -> void: menu_pressed.emit())
	share_button = Button.new()
	Loc.set_text(share_button, "SHARE_BUTTON")
	share_button.theme_type_variation = &"Button"
	share_button.custom_minimum_size = Vector2(290, 112)
	share_button.pressed.connect(func() -> void: share_pressed.emit())
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	row.add_child(menu_button)
	row.add_child(share_button)
	box.add_child(row)
	menu_button.visibility_changed.connect(_sync_share)

	# Ruban : à cheval sur le haut de la carte (placé à chaque redimensionnement).
	_ribbon = PanelContainer.new()
	_ribbon.theme_type_variation = &"PanelRibbon"
	_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ribbon)
	_ribbon_label = _big_label(64, UiTheme.BUTTON_TEXT, 16)
	_ribbon.add_child(_ribbon_label)
	card.minimum_size_changed.connect(_fit_showcase)
	card.resized.connect(_place_ribbon)
	card.item_rect_changed.connect(_place_ribbon)
	replay_button.set_meta(UiJuice.META, true)
	continue_button.set_meta(UiJuice.META, true)
	UiJuice.bounce_all(self)
	UiJuice.breathe(continue_button, 0.04, 1.0)
	visible = false


## « Partager » suit « Menu » (masqués pendant l'offre « Continuer »).
func _sync_share() -> void:
	share_button.visible = menu_button.visible and _score > 0


func _big_label(size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = UiTheme.display_font()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = UiTheme.INK
	ls.shadow_size = 0
	ls.shadow_color = Color(0, 0, 0, 0.3)
	ls.shadow_offset = Vector2(0, size * 0.05)
	l.label_settings = ls
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Écran court (16:9) et bilan bien rempli : la vitrine se réduit pour que le
## ruban et les boutons restent à l'écran.
func _fit_showcase() -> void:
	var base := card.get_combined_minimum_size().y - _showcase.custom_minimum_size.y + SHOWCASE_H
	var h := clampf(SHOWCASE_H - (base + RIBBON_ROOM * 2.0 - size.y), SHOWCASE_MIN, SHOWCASE_H)
	# Encore trop haut : interlignes resserrés (une seule fois, sans retour).
	if base - SHOWCASE_H + SHOWCASE_MIN + RIBBON_ROOM * 2.0 > size.y:
		_box.add_theme_constant_override("separation", 6)
	if not is_equal_approx(h, _showcase.custom_minimum_size.y):
		_showcase.custom_minimum_size.y = h


func _place_ribbon() -> void:
	_ribbon.size = _ribbon.get_combined_minimum_size()
	_ribbon.pivot_offset = _ribbon.size * 0.5
	var r := card.get_global_rect()
	_ribbon.global_position = Vector2(r.get_center().x - _ribbon.size.x * 0.5, r.position.y - _ribbon.size.y * 0.55)


## Ruban particulier (Rush : « Temps écoulé ! »), sauf record.
func set_ribbon(key: String) -> void:
	if not _record:
		_ribbon_key = key
		Loc.set_text(_ribbon_label, key)


## Affiche les résultats et lance la chorégraphie.
func show_results(score: int, rank: int, def: FruitDef, is_record: bool, best: int,
		merges: int, best_combo: int, seconds: float) -> void:
	_score = score
	_record = is_record
	_ribbon_key = "GAMEOVER_RIBBON_RECORD" if is_record else "GAMEOVER_RIBBON_OVER"
	Loc.set_text(_ribbon_label, _ribbon_key)
	(_ribbon.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = \
		Color("e8a800") if is_record else UiTheme.WAX_ORANGE
	_thumb.set_fruit(rank)
	Loc.set_text(_fruit_name, "%s", [Loc.fruit_name_key(def.id)])
	# Presque ! À moins de near_record_gap du record : l'écart donne envie de rejouer.
	var gap := best - score
	if not is_record and gap > 0 and score > 0 and gap <= best * cfg.near_record_gap:
		Loc.set_text(_best_label, "OVER_NEAR_RECORD", [MetaUi.format_int(gap)])
		_best_label.add_theme_color_override("font_color", UiTheme.WAX_RED)
	else:
		Loc.set_text(_best_label, "HUD_RECORD", [maxi(best, score)])
		_best_label.remove_theme_color_override("font_color")
	_chip_values[0].text = str(merges)
	_chip_values[1].text = "x%d" % maxi(best_combo, 1)
	_chip_values[2].text = "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]
	score_label.text = "0"
	stamp.visible = false
	rewards_box.visible = false
	continue_box.visible = false
	replay_button.visible = true
	menu_button.visible = true
	_sync_share()
	visible = true
	_play_intro()


# ---------------------------------------------------------------- M4

## Offre « Continuer » : remplace Rejouer / Menu pendant `seconds`, puis se
## retire d'elle-même (= refus).
func show_continue_offer(seconds: float) -> void:
	_offer_total = maxf(seconds, 0.5)
	_offer_left = _offer_total
	Loc.set_text(_ribbon_label, "GAMEOVER_RIBBON_CONTINUE")
	continue_box.visible = true
	_stats.visible = false
	replay_button.visible = false
	menu_button.visible = false


func offer_active() -> bool:
	return continue_box.visible


func _close_offer() -> void:
	_offer_left = 0.0
	continue_box.visible = false
	_stats.visible = true


## Récompenses de la partie (après clôture) : pièces (+ « ▶ Doubler »), XP,
## missions du jour. `can_double` faux : bouton absent (aucune pub prête).
func show_rewards(summary: Dictionary, can_double: bool) -> void:
	_close_offer()
	Loc.set_text(_ribbon_label, _ribbon_key)
	replay_button.visible = true
	menu_button.visible = true
	for c in rewards_box.get_children():
		c.queue_free()
	double_button = null
	if summary.is_empty():
		return
	rewards_box.visible = true
	var coins := int(summary.get("coins", 0))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	rewards_box.add_child(row)
	coins_pill = MetaUi.coin_pill(coins, 52)
	(coins_pill.find_child("Amount", true, false) as Label).text = "+%d" % coins
	row.add_child(coins_pill)
	if can_double and coins > 0:
		double_button = MetaUi.ad_button("", Vector2(330, 112), func() -> void:
			double_pressed.emit(), 44)
		MetaUi.set_ad_text(double_button, "GAMEOVER_DOUBLE")
		row.add_child(double_button)
	for extra in [["OVER_GOLD", "gold_coins"], ["OVER_VILLAGE_BONUS", "market_bonus"]]:
		var n := int(summary.get(extra[1], 0))
		if n > 0:
			var el := MetaUi.tlabel(extra[0], [n], 32, UiTheme.INK_SOFT)
			el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rewards_box.add_child(el)
	var fruits := int(summary.get("season_fruits", 0))
	if fruits > 0:
		var sl := MetaUi.tlabel("OVER_SEASON", [StringName(Seasons.key(StringName(summary["season"]), "FRUIT")), fruits],
			36, UiTheme.WAX_GREEN, true)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rewards_box.add_child(sl)
	if summary.get("week_best", false):
		var wk := MetaUi.tlabel("OVER_WEEK_BEST", [], 38, UiTheme.WAX_GREEN, true)
		wk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rewards_box.add_child(wk)
	_add_village_goal()
	var xp := Label.new()
	Loc.set_text(xp, "GAMEOVER_XP_LINE", [int(summary.get("xp", 0)), Progression.level()])
	xp.theme_type_variation = &"LabelCaption"
	xp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rewards_box.add_child(xp)
	var bar := MetaUi.progress_bar(22, UiTheme.WAX_YELLOW)
	bar.max_value = 1.0
	bar.value = Progression.core.progress_ratio()
	rewards_box.add_child(bar)
	var active := Missions.active()
	for i in missions_shown(active):
		var m: Dictionary = active[i]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		rewards_box.add_child(line)
		var t := Label.new()
		var done := int(m["progress"]) >= int(m["target"])
		Loc.set_text(t, "MISSION_LINE_DONE" if done else "%s", [Missions.describe.bind(i)])
		t.theme_type_variation = &"LabelSmall"
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.clip_text = true
		line.add_child(t)
		var mb := MetaUi.progress_bar(22)
		mb.custom_minimum_size = Vector2(150, 22)
		mb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mb.max_value = int(m["target"])
		mb.value = int(m["progress"])
		line.add_child(mb)
	UiJuice.pop_in(rewards_box)
	UiJuice.bounce_all(rewards_box)


## Missions utiles ici (deux au plus) : les plus proches du but d'abord, une
## mission tout juste réussie en tête. La liste complète est dans Missions.
static func missions_shown(active: Array) -> Array[int]:
	var order: Array[int] = []
	for i in active.size():
		order.append(i)
	var ratio := func(i: int) -> float:
		return minf(float(active[i]["progress"]) / maxf(float(active[i]["target"]), 1.0), 1.0)
	order.sort_custom(func(a: int, b: int) -> bool:
		var ra: float = ratio.call(a)
		var rb: float = ratio.call(b)
		return a < b if is_equal_approx(ra, rb) else ra > rb)
	return order.slice(0, MISSIONS_MAX)


## Prochaine construction : bouton si elle est payable, sinon ce qui manque.
func _add_village_goal() -> void:
	village_button = null
	var goal := Village.core.affordable(Wallet.coins())
	if goal:
		village_button = MetaUi.button("", &"ButtonOrange", Vector2(620, 112), func() -> void:
			village_pressed.emit(), 40)
		village_button.icon = load("res://assets/ui/icons/village.png")
		village_button.add_theme_constant_override("icon_max_width", 80)
		Loc.set_text(village_button, "OVER_CAN_BUILD", [StringName(VillageScreen.name_key(goal.id))])
		rewards_box.add_child(village_button)
		return
	goal = Village.core.next_goal()
	if goal == null:
		return
	var cost := Village.core.next_cost(goal)
	var l := MetaUi.tlabel("OVER_VILLAGE_GOAL", [StringName(VillageScreen.name_key(goal.id)),
		MetaUi.format_int(cost - Wallet.coins())], 32, UiTheme.INK_SOFT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rewards_box.add_child(l)
	var bar := MetaUi.progress_bar(22, UiTheme.WAX_ORANGE)
	bar.max_value = 1.0
	bar.value = clampf(float(Wallet.coins()) / maxf(cost, 1.0), 0.0, 1.0)
	rewards_box.add_child(bar)


## Après le callback rewarded « Doubler ».
func show_doubled(total: int) -> void:
	if coins_pill:
		(coins_pill.find_child("Amount", true, false) as Label).text = "+%d" % total
		UiJuice.pop_in(coins_pill)
	hide_double()


func hide_double() -> void:
	if double_button:
		double_button.queue_free()
		double_button = null


func _play_intro() -> void:
	var d := cfg.game_over_panel_delay
	_blur.set_amount(0.0)
	_blur.visible = true
	card.modulate.a = 0.0
	_ribbon.modulate.a = 0.0
	_rays.modulate.a = 0.0
	for c in _chips:
		c.modulate.a = 0.0
	replay_button.modulate.a = 0.0
	menu_button.modulate.a = 0.0
	share_button.modulate.a = 0.0
	await get_tree().process_frame
	_place_ribbon()
	var rest := card.position.y
	card.position.y = rest + 500.0
	card.scale = Vector2.ONE * 0.9
	card.pivot_offset = card.size * 0.5
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_interval(d)
	tw.tween_callback(func() -> void: _blur.fade_in(0.35))
	# Carte qui monte et se pose
	tw.tween_property(card, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(card, "position:y", rest, cfg.game_over_panel_slide_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, cfg.game_over_panel_slide_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Ruban qui tombe et rebondit
	tw.tween_callback(func() -> void:
		_place_ribbon()
		_ribbon.scale = Vector2.ONE * 1.6
		_ribbon.rotation = -0.12)
	tw.tween_property(_ribbon, "modulate:a", 1.0, 0.08)
	tw.parallel().tween_property(_ribbon, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_ribbon, "rotation", 0.0, 0.35).set_trans(Tween.TRANS_ELASTIC) \
		.set_ease(Tween.EASE_OUT)
	# Fruit : pop + rayons
	tw.tween_callback(func() -> void:
		_thumb.pop()
		_mascot.react(Mascot.Mood.PARTY if _record else Mascot.Mood.WAVE))
	tw.parallel().tween_property(_rays, "modulate:a", 1.0, 0.3)
	# Score qui défile (dans _process), puis tampon record
	tw.tween_callback(func() -> void: _roll = 0.0)
	tw.tween_interval(cfg.game_over_score_roll_time)
	tw.tween_callback(_stamp_record)
	# Stats en cascade, puis boutons
	for c in _chips:
		tw.tween_callback(func() -> void:
			c.pivot_offset = c.size * 0.5
			c.scale = Vector2.ONE * 0.6)
		tw.tween_property(c, "modulate:a", 1.0, 0.1)
		tw.parallel().tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
	tw.tween_property(replay_button, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(menu_button, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(share_button, "modulate:a", 1.0, 0.15)
	# Une seule respiration (M4 : un 2e game over arrive après « Continuer »).
	tw.tween_callback(func() -> void:
		if not replay_button.has_meta(&"breathing"):
			replay_button.set_meta(&"breathing", true)
			UiJuice.breathe(replay_button, 0.04, 1.2))


func _stamp_record() -> void:
	if not _record:
		return
	stamp.visible = true
	stamp.scale = Vector2.ONE * 2.4
	stamp.rotation = 0.0
	stamp.modulate.a = 0.0
	var tw := create_tween().set_ignore_time_scale(true).set_parallel()
	tw.tween_property(stamp, "modulate:a", 1.0, 0.08)
	tw.tween_property(stamp, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(stamp, "rotation", deg_to_rad(-10.0), 0.25).set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)


func displayed_score() -> int:
	return int(score_label.text) if score_label.text.is_valid_int() else 0


func _process(delta: float) -> void:
	if not visible:
		return
	var dt := clampf(delta / maxf(Engine.time_scale, 0.0001), 0.0, 0.1)
	_rays.rotation += dt * 0.35
	# Offre « Continuer » : se retire d'elle-même (pas pendant la pub).
	if _offer_left > 0.0 and not AdsManager.is_showing():
		_offer_left = maxf(_offer_left - dt, 0.0)
		_offer_bar.value = _offer_left / _offer_total
		if _offer_left <= 0.0 and continue_box.visible:
			_close_offer()
			continue_declined.emit()
	if _roll >= 0.0 and _roll < 1.0:
		_roll = minf(_roll + dt / maxf(cfg.game_over_score_roll_time, 0.01), 1.0)
		var k := 1.0 - pow(1.0 - _roll, 3.0)
		score_label.text = str(int(round(_score * k)))
		score_label.scale = Vector2.ONE * (1.0 + 0.06 * sin(_roll * PI))
		score_label.pivot_offset = score_label.size * 0.5


## Rayons de soleil doux derrière le fruit (triangles dégradés).
func _draw_rays() -> void:
	var c := _rays.size * 0.5
	var n := 16
	var col := Color(1.0, 0.78, 0.3, 0.55)
	var clear := Color(col, 0.0)
	for i in n:
		var a := TAU * i / n
		var half := PI / n * 0.5
		var length := c.x
		_rays.draw_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - half) * length,
			c + Vector2.from_angle(a + half) * length]), PackedColorArray([col, clear, clear]))
	_rays.draw_circle(c, 130.0, Color(1.0, 0.92, 0.7, 0.6))
