class_name FirebaseRemote
extends RemoteProvider
## Android : Firebase Remote Config par le module maison addons/fruit_remote
## (singleton FruitRemote). Les tests A/B de la console passent par là :
## Firebase choisit le groupe, le jeu reçoit la valeur de ce groupe.

const SINGLETON := "FruitRemote"
## Singleton de remplacement (tests).
static var override: Object

var _native: Object


static func available() -> bool:
	return FirebaseBoot.available() and (override != null or Engine.has_singleton(SINGLETON))


func _init() -> void:
	if available():
		_native = override if override else Engine.get_singleton(SINGLETON)
		_native.connect(&"remote_fetched", _on_native, CONNECT_DEFERRED)


func is_supported() -> bool:
	return _native != null


func fetch(min_interval_seconds: int) -> void:
	FirebaseBoot.when_ready(func(ok: bool) -> void:
		if ok and _native:
			_native.call("fetch", min_interval_seconds)
		else:
			fetched.emit(false, {}))


func clear() -> void:
	FirebaseBoot.when_ready(func(ok: bool) -> void:
		if ok and _native:
			_native.call("clear"))


func _on_native(ok: bool, json: String) -> void:
	var parser := JSON.new()  # réponse illisible : pas d'erreur dans la console
	var values: Variant = parser.data if ok and parser.parse(json) == OK else null
	fetched.emit(values is Dictionary, values if values is Dictionary else {})
