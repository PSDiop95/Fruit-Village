class_name ChallengePanel
extends MetaModal
## V2-1 : Défi du jour (écran titre). Règles, essais restants, meilleur score
## du jour, récompense, historique ; Jouer / Essai bonus (rewarded) / compte à
## rebours jusqu'au prochain défi (minuit UTC).

signal play_requested

var play_button: Button
var extra_button: Button
var countdown_label: Label
var history_box: VBoxContainer


func _init() -> void:
	super("FEATURE_CHALLENGE", 960.0)


func _ready() -> void:
	super()
	Challenge.changed.connect(_rebuild)
	AdsManager.availability_changed.connect(_rebuild)
	_rebuild()


func _process(_delta: float) -> void:
	if countdown_label and is_instance_valid(countdown_label):
		Loc.set_text(countdown_label, "CHALLENGE_NEXT", [ChallengePanel.hms(Challenge.seconds_until_next())])


func _rebuild() -> void:
	for c in body.get_children():
		c.queue_free()
	play_button = null
	extra_button = null
	countdown_label = null
	var info := MetaUi.tlabel("CHALLENGE_INFO", [], 40, UiTheme.INK_SOFT)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(info)
	var cfg := Challenge.config
	var max_reward := cfg.reward_for(1 << 30)
	var rw := MetaUi.tlabel("CHALLENGE_REWARD_INFO", [cfg.base_coins, max_reward], 40, UiTheme.WAX_ORANGE, true)
	rw.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(rw)
	var core := Challenge.core
	var best := MetaUi.tlabel("CHALLENGE_BEST_TODAY", [core.best_today], 44, UiTheme.INK, true)
	best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(best)
	var left := MetaUi.tlabel("CHALLENGE_ATTEMPTS", [Challenge.attempts_left()], 44)
	left.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(left)
	if Challenge.can_play():
		play_button = MetaUi.button("CHALLENGE_PLAY", &"ButtonGreen", Vector2(600, 130),
			func() -> void: play_requested.emit(), 52)
		body.add_child(play_button)
		UiJuice.breathe(play_button, 0.04, 1.2)
	else:
		if Challenge.can_offer_extra():
			AdsManager.offer(AdsConfig.CHALLENGE_RETRY)
			extra_button = MetaUi.ad_button("CHALLENGE_EXTRA", Vector2(600, 120),
				func() -> void: Challenge.request_extra(), 46)
			body.add_child(extra_button)
		var done := MetaUi.tlabel("CHALLENGE_DONE_TODAY", [], 40, UiTheme.INK_SOFT)
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(done)
	countdown_label = MetaUi.label("", 38, UiTheme.INK_SOFT)
	countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(countdown_label)
	history_box = ChallengePanel.history_list(Challenge.core.full_history(), 5)
	body.add_child(history_box)


## Historique : jours les plus récents d'abord (date UTC, meilleur score, récompense).
static func history_list(history: Array[Dictionary], count: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var head := MetaUi.tlabel("CHALLENGE_HISTORY", [], 40, UiTheme.INK, true)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	if history.is_empty():
		var e := MetaUi.tlabel("CHALLENGE_HISTORY_EMPTY", [], 36, UiTheme.INK_SOFT)
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(e)
		return box
	for i in mini(count, history.size()):
		var h: Dictionary = history[history.size() - 1 - i]
		var date := Time.get_date_string_from_unix_time(int(h["day"]) * ChallengeCore.DAY)
		var row := MetaUi.tlabel("CHALLENGE_HISTORY_ROW", [date, int(h["best"]), int(h["reward"])], 36)
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(row)
	return box


static func hms(seconds: int) -> String:
	seconds = maxi(seconds, 0)
	return "%02d:%02d:%02d" % [seconds / 3600, (seconds / 60) % 60, seconds % 60]
