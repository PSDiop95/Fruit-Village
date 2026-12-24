class_name AppleSocial
extends SocialProvider
## iOS : classement Game Center et sauvegarde iCloud (stockage clé-valeur), par
## les plugins « GameCenter » et « ICloud » de godot-ios-plugins. Chacun est
## facultatif. Ces plugins n'envoient pas de signaux : on relève leurs messages.
## Game Center ne donne pas la liste des scores : sa fenêtre l'affiche.

const GAME_CENTER := "GameCenter"
const ICLOUD := "ICloud"

var _config: SocialConfig
var _gc: Object
var _cloud: Object
var _started_at: int = 0


static func available() -> bool:
	return Engine.has_singleton(GAME_CENTER) or Engine.has_singleton(ICLOUD)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func provider_name() -> String:
	return "apple"


func label_key() -> String:
	return "ACCOUNT_APPLE"


func has_board() -> bool:
	return Engine.has_singleton(GAME_CENTER) and not Social.config.game_center_board.is_empty()


func has_cloud() -> bool:
	return Engine.has_singleton(ICLOUD)


func start(config: SocialConfig) -> void:
	_config = config
	if _started_at == 0:
		_started_at = maxi(Time.get_ticks_msec(), 1)
		set_process(true)
		if has_cloud():
			_cloud = Engine.get_singleton(ICLOUD)
			_cloud.synchronize_key_values()
			cloud_ready = true
	if has_board():
		_gc = Engine.get_singleton(GAME_CENTER)
		_gc.authenticate()  # répond par un message « authentication »
	else:
		account_changed.emit.call_deferred()


func sign_in(config: SocialConfig) -> void:
	start(config)


func _process(_delta: float) -> void:
	for p in [_gc, _cloud]:
		while p and p.get_pending_event_count() > 0:
			var e: Variant = p.pop_pending_event()
			if e is Dictionary:
				_on_event(e)


func _on_event(e: Dictionary) -> void:
	var ok := str(e.get("result", "")) == "ok"
	match str(e.get("type", "")):
		"authentication":
			board_ready = ok
			account_changed.emit()
		"post_score":
			score_sent.emit(ok)
		"key_value_changed":
			var v: Variant = e.get("changed_values", {})
			if v is Dictionary and v.has(_config.cloud_slot):
				save_changed.emit()


func send_score(score: int) -> void:
	if _gc == null or _gc.post_score({"score": score, "category": _config.game_center_board}) != OK:
		score_sent.emit(false)


func show_board() -> void:
	if _gc:
		_gc.show_game_center({"view": "leaderboards", "leaderboard_name": _config.game_center_board})


## Juste après l'installation, iCloud n'a pas encore copié ses données : on
## attend un peu avant de répondre « rien en ligne ».
func read_save() -> void:
	if _cloud == null:
		save_read.emit(Read.ERROR, "")
		return
	var v: Variant = _cloud.get_key_value(_config.cloud_slot)
	var left := _config.icloud_first_wait - (Time.get_ticks_msec() - _started_at) / 1000.0
	if v == null and left > 0.0:
		get_tree().create_timer(left, true, false, true).timeout.connect(_read_now)
	else:
		_read_now()


func _read_now() -> void:
	var v: Variant = _cloud.get_key_value(_config.cloud_slot)
	if v is String and not (v as String).is_empty():
		save_read.emit(Read.FOUND, v)
	else:
		save_read.emit(Read.ABSENT, "")


func write_save(text: String, _progress: int, _description: String) -> void:
	if _cloud == null:
		save_written.emit(false)
		return
	var refused: Array = _cloud.set_key_values({_config.cloud_slot: text})
	_cloud.synchronize_key_values()
	save_written.emit(refused.is_empty())
