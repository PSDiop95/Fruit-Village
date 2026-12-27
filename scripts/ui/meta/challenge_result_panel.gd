class_name ChallengeResultPanel
extends MetaModal
## V2-1 : résultat d'un essai du Défi du jour (écran dédié, en fin de partie).
## Score, meilleur du jour, récompense du défi (ou « déjà reçue »), essais
## restants, historique ; Nouvel essai / Essai bonus (rewarded) / Menu.

signal replay_requested
signal menu_requested
## V2-6 : « même fruits pour tous », le résultat qui se compare le mieux.
signal share_requested

var summary: Dictionary
var replay_button: Button
var extra_button: Button
var menu_button: Button
var share_button: Button
var reward_label: Label


func _init(p_summary: Dictionary) -> void:
	super("FEATURE_CHALLENGE", 960.0)
	summary = p_summary
	close_button.visible = false  # sortie par les boutons (pas de retour à une partie finie)


func _ready() -> void:
	super()
	Challenge.changed.connect(_rebuild)
	AdsManager.availability_changed.connect(_rebuild)
	_rebuild()


func _rebuild() -> void:
	for c in body.get_children():
		c.queue_free()
	replay_button = null
	extra_button = null
	var ch: Dictionary = summary.get("challenge", {})
	var score := int(summary.get("score", 0))
	var s := MetaUi.tlabel("CHALLENGE_RESULT_SCORE", [score], 64, UiTheme.INK, true)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(s)
	if bool(ch.get("best", false)):
		var nb := MetaUi.tlabel("CHALLENGE_NEW_BEST", [], 44, UiTheme.WAX_GREEN, true)
		nb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(nb)
	var best := MetaUi.tlabel("CHALLENGE_BEST_TODAY", [Challenge.core.best_today], 44)
	best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(best)
	var reward := int(ch.get("reward", 0))
	if reward > 0:
		reward_label = MetaUi.tlabel("CHALLENGE_REWARD", [reward], 50, UiTheme.WAX_ORANGE, true)
	else:
		reward_label = MetaUi.tlabel("CHALLENGE_NO_REWARD", [], 40, UiTheme.INK_SOFT)
	reward_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(reward_label)
	var left := MetaUi.tlabel("CHALLENGE_ATTEMPTS", [Challenge.attempts_left()], 42)
	left.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(left)
	if Challenge.can_play():
		replay_button = MetaUi.button("CHALLENGE_REPLAY", &"ButtonGreen", Vector2(600, 124),
			func() -> void: replay_requested.emit(), 50)
		body.add_child(replay_button)
	elif Challenge.can_offer_extra():
		AdsManager.offer(AdsConfig.CHALLENGE_RETRY)
		extra_button = MetaUi.ad_button("CHALLENGE_EXTRA", Vector2(600, 120),
			func() -> void: Challenge.request_extra(), 46)
		body.add_child(extra_button)
	body.add_child(ChallengePanel.history_list(Challenge.core.full_history(), 3))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	body.add_child(row)
	menu_button = MetaUi.button("GAMEOVER_MENU", &"ButtonCream", Vector2(320, 112),
		func() -> void: menu_requested.emit(), 44)
	row.add_child(menu_button)
	share_button = MetaUi.button("SHARE_BUTTON", &"Button", Vector2(320, 112),
		func() -> void: share_requested.emit(), 44)
	share_button.visible = score > 0
	row.add_child(share_button)
