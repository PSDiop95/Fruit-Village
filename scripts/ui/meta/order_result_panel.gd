class_name OrderResultPanel
extends MetaModal
## V2-1.2 : résultat d'une Commande (écran dédié) : réussite / échec, étoiles,
## objectifs, score, pièces des étoiles nouvelles ; Rejouer / Suivante / Menu.

signal replay_requested
signal next_requested
signal menu_requested

var summary: Dictionary
var run: OrderRun
var index: int
var stars: Control
var reward_label: Label
var replay_button: Button
var next_button: Button
var menu_button: Button


func _init(p_summary: Dictionary, p_run: OrderRun, p_index: int) -> void:
	super("FEATURE_ORDERS", 960.0)
	summary = p_summary
	run = p_run
	index = p_index
	close_button.visible = false


func _ready() -> void:
	super()
	var res: Dictionary = summary.get("order", {})
	var got := int(res.get("stars", 0))
	var head := MetaUi.tlabel("ORDER_RESULT_SUCCESS" if got > 0 else "ORDER_RESULT_FAILED", [index + 1], 56,
		UiTheme.WAX_GREEN if got > 0 else UiTheme.WAX_RED, true)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(head)
	var holder := CenterContainer.new()
	stars = OrdersPanel.star_row(got, 90.0)
	holder.add_child(stars)
	body.add_child(holder)
	var score := MetaUi.tlabel("CHALLENGE_RESULT_SCORE", [int(summary.get("score", 0))], 50)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(score)
	if run:
		var o := run.order
		for i in o.objective_count():
			var l := MetaUi.label("", 38, UiTheme.INK)
			Loc.set_text(l, "%s %s", ["✓" if run.objective_done(i) else "–",
				OrdersPanel.objective_text.bind(o, i)])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			body.add_child(l)
		if run.failed_constraint():
			var d := MetaUi.tlabel("ORDER_DANGER_FAILED", [], 38, UiTheme.WAX_RED)
			d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			body.add_child(d)
		var thr := MetaUi.tlabel("ORDER_STAR_THRESHOLDS", [o.star2_score, o.star3_score], 34, UiTheme.INK_SOFT)
		thr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(thr)
	var coins := int(res.get("coins", 0))
	if coins > 0:
		reward_label = MetaUi.tlabel("ORDER_REWARD", [coins], 48, UiTheme.WAX_ORANGE, true)
	else:
		reward_label = MetaUi.tlabel("ORDER_NO_NEW_STAR", [], 38, UiTheme.INK_SOFT)
	reward_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(reward_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	body.add_child(row)
	replay_button = MetaUi.button("ORDER_REPLAY", &"ButtonCream", Vector2(380, 120),
		func() -> void: replay_requested.emit(), 44)
	row.add_child(replay_button)
	if Orders.can_play(index + 1):
		next_button = MetaUi.button("ORDER_NEXT", &"ButtonGreen", Vector2(380, 120),
			func() -> void: next_requested.emit(), 44)
		row.add_child(next_button)
	menu_button = MetaUi.button("GAMEOVER_MENU", &"ButtonCream", Vector2(400, 112),
		func() -> void: menu_requested.emit(), 44)
	body.add_child(menu_button)
