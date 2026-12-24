class_name AccountPanel
extends MetaModal
## V2-4 : sauvegarde en ligne. Connexion facultative, état clair, et choix
## explicite quand deux appareils ont chacun leur partie.

const WIDTH := 960.0
const STATE_TEXT := {
	CloudSave.State.OFF: "CLOUD_OFFLINE",
	CloudSave.State.WORKING: "CLOUD_WORKING",
	CloudSave.State.NEWER: "CLOUD_NEWER",
	CloudSave.State.DAMAGED: "CLOUD_DAMAGED",
	CloudSave.State.FAILED: "CLOUD_FAILED",
}

var link_button: Button
var sync_button: Button
var unlink_button: Button
var replace_button: Button
var local_button: Button
var online_button: Button
## Ouvert juste après la récupération d'une partie en ligne.
var just_restored: bool = false


func _init(p_just_restored: bool = false) -> void:
	super("CLOUD_TITLE", WIDTH)
	just_restored = p_just_restored


func _ready() -> void:
	super()
	CloudSave.changed.connect(_rebuild)
	Social.changed.connect(_rebuild)
	_rebuild()


func _rebuild() -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	link_button = null
	sync_button = null
	unlink_button = null
	replace_button = null
	local_button = null
	online_button = null
	if not Social.linked or Social.connecting:
		body.add_child(RankingPanel._wrapped("CLOUD_INFO"))
		link_button = RankingPanel.connect_button()
		body.add_child(link_button)
		body.add_child(_small("CLOUD_OPTIONAL"))
		return
	if CloudSave.state == CloudSave.State.CONFLICT:
		_add_choice()
		return
	if CloudSave.state == CloudSave.State.IDLE:
		body.add_child(RankingPanel._wrapped("CLOUD_RESTORED" if just_restored else "CLOUD_OK"))
	else:
		body.add_child(RankingPanel._wrapped(STATE_TEXT[CloudSave.state]))
	if CloudSave.last_sync() > 0:
		body.add_child(_small("CLOUD_LAST", [when(CloudSave.last_sync())]))
	if CloudSave.state == CloudSave.State.DAMAGED:
		replace_button = MetaUi.button("CLOUD_REPLACE", &"ButtonOrange", Vector2(720, 120),
			func() -> void: CloudSave.overwrite_damaged(), 40)
		body.add_child(replace_button)
	sync_button = MetaUi.button("CLOUD_SYNC_NOW", &"ButtonGreen", Vector2(640, 124),
		func() -> void:
			just_restored = false
			CloudSave.sync(), 42)
	sync_button.disabled = CloudSave.state in [CloudSave.State.WORKING, CloudSave.State.OFF]
	body.add_child(sync_button)
	unlink_button = MetaUi.button("ACCOUNT_DISCONNECT", &"ButtonCream", Vector2(480, 100),
		func() -> void: Social.sign_out(), 36)
	body.add_child(unlink_button)


func _add_choice() -> void:
	body.add_child(RankingPanel._wrapped("CLOUD_CHOICE"))
	var mine := SaveMerge.summary(SaveManager.export_data())
	var theirs := SaveMerge.summary(CloudSave.remote)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	body.add_child(row)
	local_button = _choice(row, "CLOUD_THIS_DEVICE", mine, true)
	online_button = _choice(row, "CLOUD_ONLINE", theirs, false)
	body.add_child(_small("CLOUD_CHOICE_NOTE"))


func _choice(row: Container, title: String, s: Dictionary, keep_local: bool) -> Button:
	var p := PanelContainer.new()
	p.theme_type_variation = &"PanelSection"
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var t := MetaUi.tlabel(title, [], 40, UiTheme.INK, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var date := MetaUi.label("", 30, UiTheme.INK_SOFT)
	Loc.set_text(date, "%s", [when(s["time"]) if s["time"] > 0 else StringName("CLOUD_NOW")])
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(date)
	for line in [["META_LEVEL", Progression.core.level_for_xp(s["xp"])], ["CLOUD_COINS", s["coins"]],
			["CLOUD_VILLAGE", s["village"]], ["CLOUD_BEST", s["best"]]]:
		var arg: Variant = line[1] if line[0] == "META_LEVEL" else MetaUi.format_int(line[1])
		var l := MetaUi.tlabel(line[0], [arg], 38, UiTheme.INK)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var b := MetaUi.button("CLOUD_KEEP", &"ButtonGreen", Vector2(380, 116),
		func() -> void: CloudSave.resolve(keep_local), 38)
	v.add_child(b)
	return b


## Date et heure locales, « 23/12 à 18:05 ».
static func when(unix: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(unix + MetaClock.new().utc_offset())
	return Loc.f("DATE_AT", [RankingPanel.week_date(d), "%02d:%02d" % [d["hour"], d["minute"]]])


static func _small(key: String, args: Array = []) -> Label:
	var l := RankingPanel._wrapped(key, args)
	l.add_theme_font_size_override("font_size", 32)
	l.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	return l
