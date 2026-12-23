class_name IapProvider
extends Node
## Interface d'un store (V2-3). Implémentations : MockIap (éditeur, tests),
## GoogleBillingIap (Android), StoreKitIap (iOS). Seul l'autoload IAP l'utilise.
## Cette classe de base = « pas de store » : la boutique reste masquée.

## Connexion au store établie (true) ou perdue / impossible (false).
signal ready_changed(ok: bool)
## Prix localisés : id (String) -> prix affichable (String).
signal products_loaded(prices: Dictionary)
## Achat nouveau, en attente, livré tardivement ou révoqué.
signal purchase_updated(purchase: IapPurchase)
## Achat non abouti. `reason` : &"cancelled" ou &"failed".
signal purchase_failed(reason: StringName)
## Liste COMPLÈTE des achats encore valables. `ok` false : store injoignable.
signal purchases_synced(ok: bool, purchases: Array[IapPurchase])


func provider_name() -> String:
	return "none"


func is_supported() -> bool:
	return false


func start(_config: IapConfig) -> void:
	pass


func query_products() -> void:
	pass


func buy(_id: StringName) -> void:
	purchase_failed.emit(&"failed")


## Relit les achats ; répond par purchases_synced.
func sync_purchases() -> void:
	purchases_synced.emit(false, [] as Array[IapPurchase])


## Demande explicite du joueur (« Restaurer ») ; répond par purchases_synced.
func restore() -> void:
	sync_purchases()


## Clôt un achat livré ET sauvegardé (consommation ou accusé de réception).
func finalize(_purchase: IapPurchase, _consumable: bool) -> void:
	pass
