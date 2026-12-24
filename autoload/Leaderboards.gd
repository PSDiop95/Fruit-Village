extends Node
## Autoload Leaderboards (V2-4) : meilleur score de la semaine (toujours, même
## hors ligne) et classement du service de jeux quand le joueur est connecté.
## Seules les parties classiques comptent. Aucune récompense.

signal changed

var core: LeaderboardCore
var clock := MetaClock.new()
## Classement reçu : [{"rank", "name", "score", "me"}].
var entries: Array[Dictionary] = []
var loading: bool = false
var failed: bool = false

var _sending: int = 0
var _sending_week: int = -1
var _serial: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	core = LeaderboardCore.new(Social.config)
	SaveManager.register_system("leaderboard_queue", self)
	Social.changed.connect(_on_social)


func save_state() -> Dictionary:
	return core.to_dict()


func load_state(d: Dictionary) -> void:
	core.from_dict(d)
	refresh_week()
	changed.emit()


func use_clock(c: MetaClock) -> void:
	clock = c
	refresh_week()
	changed.emit()


## Nouvelle semaine ? (horloge incohérente : on ne touche à rien)
func refresh_week() -> void:
	if DailyRewards.coherent() and core.roll(clock.now()):
		entries.clear()


## Fin d'une partie classique. true : meilleur score de la semaine.
func record(score: int) -> bool:
	if not DailyRewards.coherent():
		return false
	var better := core.record(score, clock.now())
	SaveManager.request_save()
	_flush()
	changed.emit()
	return better


func seconds_left() -> int:
	return core.seconds_left(clock.now())


func _on_social() -> void:
	if Social.board_ready():
		_flush()
	else:
		entries.clear()
		loading = false
	changed.emit()


## Envoie le meilleur score s'il n'est pas encore reconnu par le service.
func _flush() -> void:
	if _sending > 0 or not Social.board_ready() or not DailyRewards.coherent():
		return
	var score := core.pending(clock.now())
	if score <= 0:
		return
	_sending = score
	_sending_week = core.week
	_timeout(func() -> void:
		if _sending == score:
			_sending = 0)
	Social.provider.send_score(score)


func on_score_sent(ok: bool) -> void:
	var score := _sending
	_sending = 0
	if not ok or score <= 0:
		return
	core.mark_sent(score, _sending_week)
	SaveManager.request_save()
	Analytics.log_event(&"leaderboard_submit", {"score": score})
	_flush()  # un meilleur score a pu tomber entre-temps
	if not entries.is_empty() and not loading:
		reload()
	changed.emit()


## Recharge le classement (fenêtre ouverte par le joueur).
func reload() -> void:
	if loading or not Social.board_ready() or not Social.provider.can_list():
		return
	loading = true
	failed = false
	_serial += 1
	var serial := _serial
	_timeout(func() -> void:
		if loading and serial == _serial:
			on_board(false, [] as Array[Dictionary]))
	_flush()
	Social.provider.load_board(Social.config.top_count)
	changed.emit()


func on_board(ok: bool, list: Array[Dictionary]) -> void:
	if not loading:
		return
	loading = false
	failed = not ok
	if ok:
		entries = list
	changed.emit()


func _timeout(cb: Callable) -> void:
	get_tree().create_timer(Social.config.request_timeout, true, false, true).timeout.connect(cb)
