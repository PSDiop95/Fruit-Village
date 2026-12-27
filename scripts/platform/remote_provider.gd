class_name RemoteProvider
extends RefCounted
## Source des réglages à distance. Version vide : pas de module sur cet
## appareil, le jeu garde ses valeurs.

## `values` : clé -> texte, seulement ce que la console a défini.
signal fetched(ok: bool, values: Dictionary)


func is_supported() -> bool:
	return false


func fetch(_min_interval_seconds: int) -> void:
	fetched.emit(false, {})


## Oublie ce que le service a gardé sur l'appareil.
func clear() -> void:
	pass
