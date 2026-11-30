class_name OrdersConfig
extends Resource
## V2-1.2 : catalogue des Commandes du marché (ordre = ordre de déblocage) et
## barème (validé le 30/11/2026, docs/phase_v2/v2_1/05_ECONOMY_BALANCING.md).

@export var orders: Array[OrderDef] = []
## Pièces par étoile NOUVELLE, par palier (index = palier - 1).
@export var star_coins: PackedInt32Array = PackedInt32Array([10, 15, 20, 25])
## Secondes d'attente après le dernier lâcher autorisé avant la fin (fusions en cours).
@export var settle_seconds: float = 2.5


func coins_per_star(tier: int) -> int:
	if star_coins.is_empty():
		return 0
	return star_coins[clampi(tier - 1, 0, star_coins.size() - 1)]


func index_of(id: StringName) -> int:
	for i in orders.size():
		if orders[i].id == id:
			return i
	return -1
