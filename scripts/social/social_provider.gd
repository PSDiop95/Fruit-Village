class_name SocialProvider
extends Node
## Interface du service de jeux du téléphone (V2-4) : compte, classement,
## sauvegarde en ligne. Implémentations : MockSocial (éditeur, tests),
## PlayGamesSocial (Android), AppleSocial (iOS).
## Cette classe de base = « pas de service » : tout reste hors ligne.

enum Read { FOUND, ABSENT, ERROR }

## `board_ready` ou `cloud_ready` a changé (ou une connexion vient d'échouer).
signal account_changed
signal score_sent(ok: bool)
## entries : [{"rank": int, "name": String, "score": int, "me": bool}]
signal board_loaded(ok: bool, entries: Array[Dictionary])
signal save_read(result: Read, text: String)
signal save_written(ok: bool)
## La sauvegarde en ligne a été modifiée par un autre appareil.
signal save_changed

var board_ready: bool = false
var cloud_ready: bool = false


func provider_name() -> String:
	return "none"


## Clé du nom du service, affiché sur le bouton de connexion.
func label_key() -> String:
	return "ACCOUNT_PLAY_GAMES"


func has_board() -> bool:
	return false


func has_cloud() -> bool:
	return false


## Le jeu peut-il lire les scores ? (sinon : fenêtre du service seulement)
func can_list() -> bool:
	return false


## Connexion silencieuse (joueur déjà d'accord). Répond par account_changed.
func start(_config: SocialConfig) -> void:
	account_changed.emit()


## Connexion demandée par le joueur (peut ouvrir une fenêtre du service).
func sign_in(_config: SocialConfig) -> void:
	account_changed.emit()


func send_score(_score: int) -> void:
	score_sent.emit(false)


func load_board(_count: int) -> void:
	board_loaded.emit(false, [] as Array[Dictionary])


## Ouvre le classement du service (monde, amis).
func show_board() -> void:
	pass


func read_save() -> void:
	save_read.emit(Read.ERROR, "")


func write_save(_text: String, _progress: int, _description: String) -> void:
	save_written.emit(false)
