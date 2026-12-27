extends Node
## Autoload RemoteConfig (V2-7) : réglages à distance et tests A/B.
## - Les valeurs reçues sont gardées sur l'appareil et posées au lancement
##   SUIVANT, avant tout le reste : rien ne change pendant une session.
## - Hors ligne, sans module ou sans consentement : valeurs de data/.
## - Statistiques refusées : aucune demande, valeurs gardées effacées.

## Réponse reçue et enregistrée (`changed` : différente de la précédente).
signal received(changed: bool)

const CACHE := "user://remote_config.dat"

var catalog: RemoteCatalog = preload("res://data/remote.tres")
var core: RemoteCore
var provider: RemoteProvider
var cache_path: String = CACHE
var _asked: bool = false


func _ready() -> void:
	core = RemoteCore.new(catalog)
	load_cache()
	use_provider(FirebaseRemote.new() if FirebaseRemote.available() else RemoteProvider.new())
	Analytics.consent_resolved.connect(_on_consent)


## Change de service (tests) ; remet la demande à zéro.
func use_provider(p: RemoteProvider) -> void:
	if provider and provider.fetched.is_connected(_on_fetched):
		provider.fetched.disconnect(_on_fetched)
	provider = p
	provider.fetched.connect(_on_fetched)
	_asked = false


## Lancement : pose les valeurs gardées. Fichier abîmé ou modifié : ignoré.
func load_cache() -> void:
	core.reset()
	if not FileAccess.file_exists(cache_path):
		return
	if not catalog.enabled or not bool(SaveManager.get_setting(&"analytics_on")):
		forget()
		return
	core.apply(_read())


## Efface les valeurs gardées ; celles de la session en cours restent en place.
func forget() -> void:
	if FileAccess.file_exists(cache_path):
		DirAccess.remove_absolute(cache_path)
		if provider:
			provider.clear()


func _on_consent(allowed: bool) -> void:
	if not allowed:
		forget()
	elif catalog.enabled and provider.is_supported() and not _asked:
		_asked = true
		get_tree().create_timer(catalog.start_delay).timeout.connect(_ask.bind(provider))


func _ask(asked: RemoteProvider) -> void:
	if asked != provider:
		return
	if Analytics.is_allowed():
		provider.fetch(int(catalog.fetch_interval_hours * 3600.0))
	else:
		_asked = false


func _on_fetched(ok: bool, raw: Dictionary) -> void:
	# Refus arrivé pendant la demande : on n'enregistre rien.
	if not ok or not Analytics.is_allowed():
		return
	var values := core.filter(raw)
	var changed := core.filter(_read()) != values
	if changed:
		SaveCodec.write_atomic(cache_path, SaveCodec.encode({"values": values}))
	Analytics.log_event(&"remote_config", {"result": "new" if changed else "same",
		"count": values.size(), "rejected": raw.size() - values.size()})
	received.emit(changed)


func _read() -> Dictionary:
	if not FileAccess.file_exists(cache_path):
		return {}
	var d := SaveCodec.decode(FileAccess.get_file_as_string(cache_path))
	var values: Variant = d["data"].get("values", {}) if d["status"] == SaveCodec.Status.OK else {}
	return values if values is Dictionary else {}
