extends Node
## Autoload Social (V2-4) : compte de jeux du téléphone (Play Games, Game
## Center). Connexion seulement si le joueur l'a demandée ; le jeu reste complet
## hors ligne et sans compte. Classement : Leaderboards. Sauvegarde : CloudSave.
## Release sans plugin : entrées en ligne masquées (jamais MockSocial).

signal changed

var config: SocialConfig = preload("res://data/social.tres")
var provider: SocialProvider
## Le joueur a choisi de se connecter (sauvegardé, propre à l'appareil).
var linked: bool = false
## Connexion demandée, réponse attendue.
var connecting: bool = false

var _started: bool = false
var _serial: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveManager.register_system("social", self)
	if PlayGamesSocial.available():
		use_provider(PlayGamesSocial.new())
	elif AppleSocial.available():
		use_provider(AppleSocial.new())
	elif OS.is_debug_build():
		use_provider(MockSocial.new())
	else:
		use_provider(SocialProvider.new())


func save_state() -> Dictionary:
	return {"linked": linked}


func load_state(d: Dictionary) -> void:
	linked = bool(d.get("linked", false))
	changed.emit()


func use_provider(p: SocialProvider) -> void:
	if provider:
		provider.queue_free()
	provider = p
	connecting = false
	_started = false
	add_child(provider)
	provider.account_changed.connect(_on_account)
	provider.score_sent.connect(func(ok: bool) -> void: Leaderboards.on_score_sent(ok))
	provider.board_loaded.connect(func(ok: bool, e: Array[Dictionary]) -> void: Leaderboards.on_board(ok, e))
	provider.save_read.connect(func(r: SocialProvider.Read, t: String) -> void: CloudSave.on_read(r, t))
	provider.save_written.connect(func(ok: bool) -> void: CloudSave.on_written(ok))
	provider.save_changed.connect(func() -> void: CloudSave.sync())
	changed.emit()


## Un service en ligne est-il proposé ? (sinon : aucun bouton de connexion)
func is_available() -> bool:
	return has_board() or has_cloud()


func has_board() -> bool:
	return config.leaderboard_enabled and provider != null and provider.has_board()


func has_cloud() -> bool:
	return config.cloud_enabled and provider != null and provider.has_cloud()


func board_ready() -> bool:
	return linked and has_board() and provider.board_ready


func cloud_ready() -> bool:
	return linked and has_cloud() and provider.cloud_ready


## Écran titre affiché : reconnexion silencieuse d'un joueur déjà connecté.
func begin() -> void:
	if linked and not _started and is_available():
		get_tree().create_timer(config.start_delay, true).timeout.connect(func() -> void:
			if linked and not _started:
				_started = true
				provider.start(config))


## « Se connecter » : demandé par le joueur.
func sign_in() -> void:
	if connecting or not is_available():
		return
	linked = true
	connecting = true
	SaveManager.request_save()
	_started = true
	provider.sign_in(config)
	_serial += 1
	var serial := _serial
	get_tree().create_timer(config.request_timeout * 3.0, true, false, true).timeout.connect(func() -> void:
		if serial == _serial and connecting:
			_on_account())
	changed.emit()


## « Se déconnecter » : le jeu n'utilise plus le service sur cet appareil.
func sign_out() -> void:
	linked = false
	connecting = false
	SaveManager.request_save()
	changed.emit()


func _on_account() -> void:
	var asked := connecting
	connecting = false
	if asked:
		if not board_ready() and not cloud_ready():
			linked = false  # refus ou échec : on ne redemande pas tout seul
			SaveManager.request_save()
		Analytics.log_event(&"account_link", {"ok": linked})
	changed.emit()
