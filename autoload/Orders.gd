extends Node
## Autoload Orders (V2-1.2) : Commandes du marché. Logique : OrdersCore
## (progression) + OrderRun (une partie). Ici : versement (Wallet), sauvegarde
## IMMÉDIATE (registre d'étoiles + solde dans la même écriture), analytics.

signal changed

var config: OrdersConfig = preload("res://data/orders.tres")
var core: OrdersCore


func _ready() -> void:
	core = OrdersCore.new(config)
	SaveManager.register_system("orders", self)


func save_state() -> Dictionary:
	return core.to_dict()


func load_state(d: Dictionary) -> void:
	core = OrdersCore.new(config)
	core.from_dict(d)
	changed.emit()


func is_unlocked() -> bool:
	return Progression.is_unlocked(ProgressionCore.ORDERS)


func can_play(index: int) -> bool:
	return is_unlocked() and core.is_unlocked(index)


func get_def(index: int) -> OrderDef:
	return config.orders[index] if index >= 0 and index < config.orders.size() else null


func on_started(index: int) -> void:
	var o := get_def(index)
	if o == null:
		return
	Analytics.log_event(&"market_order_started", {"mode": "order", "order_id": String(o.id),
		"tier": o.tier, "level": Progression.level()})


## Fin de partie d'une commande : étoiles, pièces (étoiles nouvelles), sauvegarde.
## Renvoie OrdersCore.record + {"index", "score", "success"}.
func finish(index: int, run: OrderRun) -> Dictionary:
	var o := get_def(index)
	if o == null or run == null:
		return {}
	var got := run.stars()
	var res := core.record(index, got, run.score)
	var coins: int = res["coins"]
	if coins > 0:
		Wallet.earn(coins, &"order")
	if res["first_clear"]:
		Collection.on_stamp_unlocked(o.id)
	SaveManager.save_data()
	res["index"] = index
	res["score"] = run.score
	res["success"] = got > 0
	var params := {"mode": "order", "order_id": String(o.id), "tier": o.tier, "score": run.score,
		"stars": got, "reward": coins, "level": Progression.level()}
	if got > 0:
		params["result"] = "success"
		Analytics.log_event(&"market_order_completed", params)
	else:
		params["result"] = "danger" if run.failed_constraint() else "objectives"
		Analytics.log_event(&"market_order_failed", params)
	changed.emit()
	return res
