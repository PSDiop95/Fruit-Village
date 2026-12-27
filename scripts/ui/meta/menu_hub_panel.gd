class_name MenuHubPanel
extends MetaModal
## Petite liste ouverte depuis le menu principal (« Modes », « Cadeaux ») :
## une grande ligne par destination, avec son icône, un cadenas et le niveau
## requis si elle n'est pas débloquée, une pastille s'il y a du nouveau.

signal entry_pressed(id: StringName)

const RANKING := &"ranking"
const SEASON := &"season"
const MODES: Array[StringName] = [ProgressionCore.CHALLENGE, ProgressionCore.ORDERS, ProgressionCore.RUSH, RANKING]
const GIFTS: Array[StringName] = [ProgressionCore.DAILY, ProgressionCore.MISSIONS, ProgressionCore.ACHIEVEMENTS, SEASON]
const ICONS := {ProgressionCore.CHALLENGE: "challenge", ProgressionCore.ORDERS: "orders",
	ProgressionCore.RUSH: "rush", RANKING: "ranking", ProgressionCore.DAILY: "gift",
	ProgressionCore.MISSIONS: "missions", ProgressionCore.ACHIEVEMENTS: "trophy"}
const ROW := Vector2(820, 150)
const ICON_PX := 104.0

var rows: Dictionary = {}  # id -> Button
var badges: Dictionary = {}  # id -> Control


func _init(title: String, entries: Array[StringName]) -> void:
	super(title, 940.0)
	body.add_theme_constant_override("separation", 24)
	for id in entries:
		if is_available(id):
			body.add_child(_row(id))


## Absente de la liste : saison terminée, classement coupé.
static func is_available(id: StringName) -> bool:
	match id:
		RANKING: return Social.config.leaderboard_enabled
		SEASON: return Seasons.current() != null
	return true


## Niveau requis encore à atteindre (0 : débloqué).
static func locked_until(id: StringName) -> int:
	if id in [RANKING, SEASON] or Progression.is_unlocked(id):
		return 0
	return Progression.unlock_level(id)


static func has_news(id: StringName) -> bool:
	if not is_available(id) or locked_until(id) > 0:
		return false
	match id:
		ProgressionCore.CHALLENGE: return Challenge.can_play()
		ProgressionCore.RUSH: return Rush.plays == 0
		ProgressionCore.DAILY: return DailyRewards.can_claim()
		ProgressionCore.MISSIONS: return Missions.claimable_count() > 0
		ProgressionCore.ACHIEVEMENTS: return Achievements.claimable_count() > 0
		SEASON: return Seasons.has_news()
	return false


static func any_news(entries: Array[StringName]) -> bool:
	return entries.any(has_news)


static func _name_key(id: StringName) -> String:
	match id:
		RANKING: return "FEATURE_RANKING"
		SEASON: return String(Seasons.key(Seasons.current().id, "NAME"))
	return MetaUi.feature_key(id)


func _row(id: StringName) -> Button:
	var season := id == SEASON
	var b := MetaUi.button("", &"ButtonCream", ROW, func() -> void: entry_pressed.emit(id))
	var pic := TextureRect.new()
	pic.texture = load("res://assets/ui/icons/%s.png" % ("season_%s" % Seasons.current().id if season else ICONS[id]))
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.position = Vector2(36, (ROW.y - ICON_PX) * 0.5 - 6.0)
	pic.size = Vector2(ICON_PX, ICON_PX)
	b.add_child(pic)
	var name_label := MetaUi.tlabel(_name_key(id), [], 48, UiTheme.INK, true)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.position = Vector2(168, -6)
	name_label.size = Vector2(ROW.x - 168 - 40, ROW.y)
	b.add_child(name_label)
	var level := locked_until(id)
	if level > 0:
		pic.modulate = Color(1, 1, 1, 0.5)
		name_label.modulate = Color(1, 1, 1, 0.55)
		var lock := MetaUi.tlabel("META_LEVEL_SHORT", [level], 40, UiTheme.INK, true)
		lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lock.position = Vector2(ROW.x - 240, -6)
		lock.size = Vector2(200, ROW.y)
		b.add_child(lock)
	var badge := MetaUi.badge("!")
	badge.position = Vector2(ROW.x - 50, -14)
	badge.visible = has_news(id)
	b.add_child(badge)
	badges[id] = badge
	rows[id] = b
	return b
