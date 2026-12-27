class_name MockRemote
extends RemoteProvider
## Faux service (tests) : la réponse part quand le test appelle `answer`.

var fetches: Array[int] = []
var clears: int = 0


func is_supported() -> bool:
	return true


func fetch(min_interval_seconds: int) -> void:
	fetches.append(min_interval_seconds)


func clear() -> void:
	clears += 1


func answer(values: Dictionary, ok: bool = true) -> void:
	fetched.emit(ok, values)
