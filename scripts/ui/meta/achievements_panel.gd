class_name AchievementsPanel
extends MetaModal
## V2-1.3 : Succès par catégorie. Chaque ligne : nom, description, barre de
## progression, récompense ; « Récupérer » si débloqué, ✓ + date si réclamé.

var claim_buttons: Dictionary = {}  # id -> Button
var count_label: Label


func _init() -> void:
	super("FEATURE_ACHIEVEMENTS", 1000.0)


func _ready() -> void:
	super()
	Achievements.changed.connect(_rebuild)
	_rebuild()


func _rebuild() -> void:
	for c in body.get_children():
		c.queue_free()
	claim_buttons.clear()
	var core := Achievements.core
	count_label = MetaUi.tlabel("ACH_PROGRESS", [core.unlocked.size(), Achievements.config.achievements.size()],
		42, UiTheme.WAX_ORANGE, true)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(count_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(920, 1150)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var ext := Achievements.external_stats()
	for cat in AchievementsConfig.CATEGORIES:
		var head := MetaUi.tlabel("ACH_CAT_%s" % String(cat).to_upper(), [], 44, UiTheme.INK, true)
		list.add_child(head)
		for a in Achievements.config.achievements:
			if a.category == cat:
				list.add_child(_row(a, core, ext))


func _row(a: AchievementDef, core: AchievementsCore, ext: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = &"PanelSection"
	p.custom_minimum_size = Vector2(880, 0)
	if not core.is_unlocked(a.id):
		p.modulate = Color(1, 1, 1, 0.75)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	v.add_child(MetaUi.tlabel(a.name_key(), [], 38, UiTheme.INK, true))
	var desc := MetaUi.tlabel(a.desc_key(), [a.target] if Loc.t(a.desc_key()).contains("%") else [], 30,
		UiTheme.INK_SOFT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)
	var bar := MetaUi.progress_bar(16, UiTheme.WAX_GREEN)
	bar.max_value = float(a.target)
	bar.value = float(core.progress(a, ext))
	v.add_child(bar)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.custom_minimum_size = Vector2(230, 0)
	h.add_child(right)
	if core.is_claimed(a.id):
		var date := Time.get_date_string_from_unix_time(int(core.unlocked[String(a.id)]))
		var done := MetaUi.label("✓ " + date, 30, UiTheme.WAX_GREEN, true)
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		right.add_child(done)
	elif core.can_claim(a.id):
		var b := MetaUi.button("ACH_CLAIM", &"ButtonGreen", Vector2(220, 96),
			func() -> void: Achievements.claim(a.id), 34)
		right.add_child(b)
		claim_buttons[a.id] = b
		UiJuice.breathe(b, 0.04, 1.2)
	var reward := HBoxContainer.new()
	reward.alignment = BoxContainer.ALIGNMENT_CENTER
	reward.add_theme_constant_override("separation", 6)
	reward.add_child(MetaUi.coin_icon(34))
	reward.add_child(MetaUi.label(str(a.reward), 34, UiTheme.INK, true))
	right.add_child(reward)
	return p
