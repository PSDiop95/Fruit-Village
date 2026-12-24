class_name PlayGamesSocial
extends SocialProvider
## Google Play Games (compte, classement, parties enregistrées), par le plugin
## « GodotPlayGameServices » 3.4 (godot-sdk-integrations). On parle directement à
## son singleton : sans le plugin, le projet compile et tout reste hors ligne.
##
## Limites du plugin, couvertes par SocialConfig.request_timeout : une lecture
## ou une écriture en erreur réseau ne répond pas du tout. `gameLoaded(null)`
## signifie seulement « aucune partie enregistrée ».

const SINGLETON := "GodotPlayGameServices"
const WEEKLY := 1
const PUBLIC := 0

var _config: SocialConfig
var _p: Object
var _me: Dictionary = {}


static func available() -> bool:
	return Engine.has_singleton(SINGLETON)


func provider_name() -> String:
	return "play_games"


func has_board() -> bool:
	return available() and not Social.config.play_games_board.is_empty()


func has_cloud() -> bool:
	return available()


func can_list() -> bool:
	return true


func start(config: SocialConfig) -> void:
	_config = config
	_open()
	_p.isAuthenticated()


func sign_in(config: SocialConfig) -> void:
	_config = config
	_open()
	_p.signIn()


## `initialize` connecte le joueur à Play Games : appelé seulement s'il l'a voulu.
func _open() -> void:
	if _p:
		return
	_p = Engine.get_singleton(SINGLETON)
	_p.initialize()
	_p.connect("userAuthenticated", _on_auth)
	_p.connect("scoreSubmitted", func(ok: bool, _id: String) -> void: score_sent.emit(ok))
	_p.connect("scoreLoaded", _on_my_score)
	_p.connect("topScoresLoaded", _on_top)
	_p.connect("gameLoaded", _on_game)
	_p.connect("gameSaved", func(ok: bool, _n: String, _d: String) -> void: save_written.emit(ok))
	# Conflit que Google n'a pas su trancher : rien n'est écrit, on réessaiera.
	_p.connect("conflictEmitted", func(_json: String) -> void: save_read.emit(Read.ERROR, ""))


func _on_auth(ok: bool) -> void:
	board_ready = ok
	cloud_ready = ok
	account_changed.emit()


func send_score(score: int) -> void:
	_p.submitScore(_config.play_games_board, score)


## D'abord la place du joueur, puis la tête du classement.
func load_board(_count: int) -> void:
	_me = {}
	_p.loadPlayerScore(_config.play_games_board, WEEKLY, PUBLIC)


func show_board() -> void:
	if _p:
		_p.showLeaderboardForTimeSpan(_config.play_games_board, WEEKLY)


func _on_my_score(_id: String, json: String) -> void:
	_me = _dict(json)
	_p.loadTopScores(_config.play_games_board, WEEKLY, PUBLIC, _config.top_count, true)


func _on_top(_id: String, json: String) -> void:
	var d := _dict(json)
	board_loaded.emit(not d.is_empty(), parse_board(d, _me))


func read_save() -> void:
	_p.loadGame(_config.cloud_slot, false)


func write_save(text: String, progress: int, description: String) -> void:
	_p.saveGame(_config.cloud_slot, description, text.to_utf8_buffer(), 0, progress)


func _on_game(json: String) -> void:
	var j := JSON.new()
	if j.parse(json) != OK:
		save_read.emit(Read.ERROR, "")
	elif j.data == null:
		save_read.emit(Read.ABSENT, "")
	else:
		var text := parse_content(j.data)
		# Partie ouverte mais jamais écrite : contenu vide.
		save_read.emit(Read.ABSENT if text.is_empty() else Read.FOUND, text)


## Octets Java signés (-128..127) écrits par Gson.
static func parse_content(d: Variant) -> String:
	var out := PackedByteArray()
	if d is Dictionary and d.get("content") is Array:
		for v in d["content"]:
			out.append(int(v) & 0xFF)
	return out.get_string_from_utf8()


static func parse_board(top: Dictionary, me: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var found := false
	var list: Variant = top.get("scores", [])
	for s in (list if list is Array else []):
		if s is Dictionary:
			var e := _entry(s)
			e["me"] = not me.is_empty() and e["rank"] == int(me.get("rank", -1)) \
				and e["name"] == str(me.get("scoreHolderDisplayName", ""))
			found = found or e["me"]
			out.append(e)
	if not found and int(me.get("rank", 0)) > 0:
		var e := _entry(me)
		e["me"] = true
		out.append(e)
	return out


static func _entry(s: Dictionary) -> Dictionary:
	return {"rank": int(s.get("rank", 0)), "name": str(s.get("scoreHolderDisplayName", "")),
		"score": int(s.get("rawScore", 0)), "me": false}


static func _dict(json: String) -> Dictionary:
	var j := JSON.new()
	return j.data if j.parse(json) == OK and j.data is Dictionary else {}
