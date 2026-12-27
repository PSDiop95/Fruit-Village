extends Node
## Autoload Companions : animaux fétiches et tenues. Logique : CompanionsCore.
## Ici : paiement (Wallet), sauvegarde IMMÉDIATE (achat + solde dans la même
## écriture), analytics.

signal changed
signal bought(id: StringName)

var config: CompanionsConfig = preload("res://data/companions.tres")
var core: CompanionsCore


func _ready() -> void:
	core = CompanionsCore.new(config)
	SaveManager.register_system("companions", self)


func save_state() -> Dictionary:
	return core.to_dict()


func load_state(d: Dictionary) -> void:
	core = CompanionsCore.new(config)
	core.from_dict(d)
	changed.emit()


func companion() -> CompanionDef:
	return core.companion()


func outfit() -> OutfitDef:
	return core.outfit()


func has_action() -> bool:
	return core.affordable(Wallet.coins())


func select(id: StringName) -> void:
	if core.select(id):
		_chosen()


func select_outfit(id: StringName) -> void:
	if core.select_outfit(id):
		_chosen()


func buy(id: StringName) -> bool:
	var d := config.get_companion(id)
	if d == null or core.owns(id) or not Wallet.spend(d.price, &"companion"):
		return false
	core.grant(id)
	return _paid(id, "companion", d.price)


func buy_outfit(id: StringName) -> bool:
	var d := config.get_outfit(id)
	if d == null or core.owns_outfit(id) or not Wallet.spend(d.price, &"outfit"):
		return false
	core.grant_outfit(id)
	return _paid(id, "outfit", d.price)


func _paid(id: StringName, kind: String, cost: int) -> bool:
	SaveManager.save_data()
	Analytics.log_event(&"companion_bought", {"item": String(id), "kind": kind, "cost": cost})
	bought.emit(id)
	changed.emit()
	return true


func _chosen() -> void:
	SaveManager.request_save()
	changed.emit()
