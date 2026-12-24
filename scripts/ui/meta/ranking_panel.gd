class_name RankingPanel
extends MetaModal
## V2-4 : classement de la semaine. Le meilleur score du joueur et ses semaines
## passées sont là même hors ligne ; la liste des joueurs apparaît une fois
## connecté. Aucune récompense, aucune obligation de se connecter.

signal account_requested

const WIDTH := 960.0
const HISTORY_ROWS := 5

var link_button: Button
var native_button: Button
var cloud_button: Button
var rows: Array[Control] = []


func _init() -> void:
	super("FEATURE_RANKING", WIDTH)


func _ready() -> void:
	super()
	Leaderboards.refresh_week()
	Leaderboards.changed.connect(_rebuild)
	Social.changed.connect(_rebuild)
	Leaderboards.reload()
	Analytics.log_event(&"ranking_opened", {"online": Social.board_ready()})
	_rebuild()


func _rebuild() -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	rows.clear()
	link_button = null
	native_button = null
	cloud_button = null
	body.add_child(_centered(_ends_label()))
	body.add_child(_my_week())
	var online := Social.board_ready()
	if online and Social.provider.can_list():
		_add_board()
	else:
		_add_history()
	if online:
		native_button = MetaUi.button("RANK_SEE_ALL", &"ButtonOrange", Vector2(640, 116),
			func() -> void: Social.provider.show_board(), 42)
		body.add_child(native_button)
	elif Social.has_board():
		body.add_child(_centered(_wrapped("RANK_LINK_INFO")))
		link_button = connect_button()
		body.add_child(link_button)
	if Social.has_cloud():
		cloud_button = MetaUi.button("CLOUD_TITLE", &"ButtonCream", Vector2(560, 100),
			func() -> void: account_requested.emit(), 38)
		body.add_child(cloud_button)


## Bouton « Se connecter à … » (ou « Connexion… »).
static func connect_button() -> Button:
	var b := MetaUi.button("", &"ButtonGreen", Vector2(640, 130), func() -> void: Social.sign_in(), 42)
	b.disabled = Social.connecting
	if Social.connecting:
		Loc.set_text(b, "ACCOUNT_CONNECTING")
	else:
		Loc.set_text(b, "ACCOUNT_CONNECT", [StringName(Social.provider.label_key())])
	return b


func _ends_label() -> Label:
	var left := Leaderboards.seconds_left()
	var days := left / 86400
	var hours := (left % 86400) / 3600
	if days > 0:
		return MetaUi.tlabel("RANK_ENDS_DAYS", [days, hours], 38, UiTheme.INK_SOFT)
	return MetaUi.tlabel("RANK_ENDS_HOURS", [hours, (left % 3600) / 60], 38, UiTheme.INK_SOFT)


func _my_week() -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = &"PanelSection"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	p.add_child(h)
	var icon := TextureRect.new()
	icon.texture = load("res://assets/ui/icons/ranking.png")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(170, 170)
	h.add_child(icon)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", -4)
	h.add_child(v)
	var core := Leaderboards.core
	v.add_child(MetaUi.tlabel("RANK_MY_WEEK", [], 38, UiTheme.INK_SOFT))
	if core.best > 0:
		v.add_child(MetaUi.label(MetaUi.format_int(core.best), 76, UiTheme.WAX_ORANGE.darkened(0.2), true))
		var g := MetaUi.label("", 34, UiTheme.INK_SOFT)
		Loc.set_plural(g, "RANK_GAMES", core.games)
		v.add_child(g)
	else:
		var none := _wrapped("RANK_NO_SCORE")
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(none)
	return p


func _add_board() -> void:
	var list := Leaderboards.entries
	if list.is_empty():
		var key := "RANK_LOADING" if Leaderboards.loading else ("RANK_FAILED" if Leaderboards.failed else "RANK_EMPTY")
		body.add_child(_centered(_wrapped(key)))
		return
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	body.add_child(box)
	var last := 0
	for e in list:
		if last > 0 and int(e["rank"]) > last + 1:
			box.add_child(_centered(MetaUi.label("•••", 30, UiTheme.INK_SOFT)))
		last = int(e["rank"])
		var r := _row(str(e["rank"]), str(e["name"]) if not e["me"] else "", int(e["score"]), e["me"], last)
		rows.append(r)
		box.add_child(r)


func _add_history() -> void:
	var h := Leaderboards.core.history
	if h.is_empty():
		return
	body.add_child(MetaUi.tlabel("RANK_HISTORY", [], 38, UiTheme.INK, true))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	body.add_child(box)
	var top := 0
	for e in h:
		top = maxi(top, int(e["s"]))
	for i in mini(h.size(), HISTORY_ROWS):
		var d := Time.get_datetime_dict_from_unix_time(Leaderboards.core.week_start(int(h[i]["w"])))
		var r := _row("", Loc.f("RANK_WEEK_OF", [week_date(d)]), int(h[i]["s"]), int(h[i]["s"]) == top, 0)
		rows.append(r)
		box.add_child(r)


## Jour et mois, dans l'ordre de la langue.
static func week_date(d: Dictionary) -> String:
	return Loc.t("DATE_DAY_MONTH").format({"d": "%02d" % d["day"], "m": "%02d" % d["month"]})


func _row(rank: String, who: String, score: int, highlight: bool, place: int) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", MetaUi.highlight_style(
		UiTheme.WAX_YELLOW.lightened(0.35) if highlight else UiTheme.CREAM))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	if rank.is_empty():
		h.add_child(Control.new())
	else:
		var n := MetaUi.label(rank, 42, UiTheme.WAX_ORANGE.darkened(0.2) if place <= 3 else UiTheme.INK, true)
		n.custom_minimum_size = Vector2(110, 0)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(n)
	var name_label := MetaUi.label(who, 38, UiTheme.INK)
	if who.is_empty():
		Loc.set_text(name_label, "RANK_ME")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(name_label)
	h.add_child(MetaUi.label(MetaUi.format_int(score), 42, UiTheme.INK, true))
	h.add_child(Control.new())
	return p


static func _wrapped(key: String, args: Array = []) -> Label:
	var l := MetaUi.tlabel(key, args, 38, UiTheme.INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func _centered(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
