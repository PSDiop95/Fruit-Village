extends Node
## Autoload Collection : album des fruits (logique : CollectionCore).
## Album complet : thème doré du panier débloqué et appliqué.

signal fruit_unlocked(rank: int)
signal album_completed
## V2-1 : entrée spéciale (Baobab) ou tampon de commande découvert.
signal item_unlocked(family: StringName, id: StringName)

const BAOBAB := &"baobab"

const GOLD_SKIN := "gold"

var catalog: FruitCatalog = preload("res://data/fruits.tres")
var lore: FruitsLore = preload("res://data/fruits_lore.tres")
var core: CollectionCore


func _ready() -> void:
	core = CollectionCore.new(catalog.count())
	SaveManager.register_system("collection", self)


func save_state() -> Dictionary:
	return core.to_dict()


func load_state(d: Dictionary) -> void:
	core.from_dict(d)


func has(rank: int) -> bool:
	return core.has(rank)


func count() -> int:
	return core.count()


func is_complete() -> bool:
	return core.is_complete()


func gold_unlocked() -> bool:
	return core.completion_claimed


## Première création d'un fruit (lâcher ou fusion).
func discover(rank: int) -> bool:
	if not core.discover(rank):
		return false
	Analytics.log_event(&"new_fruit_discovered", {"rank": rank + 1,
		"fruit": String(catalog.get_def(rank).id)})
	Analytics.log_event(&"collection_item_unlocked", {"family": "fruits",
		"item_id": String(catalog.get_def(rank).id)})
	SaveManager.request_save()
	fruit_unlocked.emit(rank)
	if core.claim_completion():
		SaveManager.set_setting(&"basket_skin", GOLD_SKIN)
		album_completed.emit()
	return true


## V2-1 : entrée spéciale de l'album (Moment Baobab). Hors complétion V1.
func discover_special(id: StringName) -> bool:
	if not core.discover_special(id, int(Time.get_unix_time_from_system())):
		return false
	Analytics.log_event(&"collection_item_unlocked", {"family": "specials", "item_id": String(id)})
	SaveManager.request_save()
	item_unlocked.emit(&"specials", id)
	return true


func has_special(id: StringName) -> bool:
	return core.has_special(id)


## V2-1 : tampon du marché = commande livrée (≥ 1 étoile). Lu dans Orders,
## pas de donnée dupliquée ; doré à 3 étoiles.
func stamp_count() -> int:
	return Orders.core.orders_done()


## Appelé par Orders à la première livraison d'une commande.
func on_stamp_unlocked(order_id: StringName) -> void:
	Analytics.log_event(&"collection_item_unlocked", {"family": "stamps", "item_id": String(order_id)})
	item_unlocked.emit(&"stamps", order_id)
