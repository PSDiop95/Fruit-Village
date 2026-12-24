class_name MockSocial
extends SocialProvider
## Service simulé (éditeur, PC, tests) : aucun réseau. `manual` (tests) : la
## réponse à la lecture et à l'écriture attend answer_read() / answer_write().

const NAMES := ["Awa", "Moussa", "Fatou", "Ibrahima", "Aminata", "Cheikh", "Ndeye", "Ousmane", "Mariama"]

var online: bool = true
var manual: bool = false
var accept_sign_in: bool = true
var signed_in: bool = false
## Contenu en ligne ("" : rien).
var cloud_text: String = ""
var my_score: int = 0
var others: Array[int] = [5200, 4100, 3650, 2900, 2300, 1750, 1200, 800, 450]
var sent: Array[int] = []
var writes: int = 0
var shown: int = 0
var _config: SocialConfig
var _to_write: String = ""


func provider_name() -> String:
	return "mock"


func has_board() -> bool:
	return true


func has_cloud() -> bool:
	return true


func can_list() -> bool:
	return true


func start(config: SocialConfig) -> void:
	_config = config
	_answer_account.call_deferred()


func sign_in(config: SocialConfig) -> void:
	_config = config
	signed_in = accept_sign_in
	_answer_account.call_deferred()


func _answer_account() -> void:
	board_ready = signed_in and online
	cloud_ready = board_ready
	account_changed.emit()


func send_score(score: int) -> void:
	if online:
		sent.append(score)
		my_score = maxi(my_score, score)
	score_sent.emit.call_deferred(online)


func load_board(count: int) -> void:
	var list: Array[Dictionary] = []
	if online:
		var all := []
		for i in others.size():
			all.append({"name": NAMES[i % NAMES.size()], "score": others[i], "me": false})
		if my_score > 0:
			all.append({"name": "Toi", "score": my_score, "me": true})
		all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
		for i in all.size():
			all[i]["rank"] = i + 1
			if i < count or all[i]["me"]:
				list.append(all[i])
	board_loaded.emit.call_deferred(online, list)


func show_board() -> void:
	shown += 1


func read_save() -> void:
	if not manual:
		answer_read.call_deferred()


func answer_read() -> void:
	if not online:
		save_read.emit(Read.ERROR, "")
	elif cloud_text.is_empty():
		save_read.emit(Read.ABSENT, "")
	else:
		save_read.emit(Read.FOUND, cloud_text)


func write_save(text: String, _progress: int, _description: String) -> void:
	_to_write = text
	if not manual:
		answer_write.call_deferred(online)


func answer_write(ok: bool) -> void:
	if ok:
		cloud_text = _to_write
		writes += 1
	save_written.emit(ok)
