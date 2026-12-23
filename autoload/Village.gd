extends Node
## Autoload Village (V2-2) : Mon Village. Logique : VillageCore. Ici : paiement
## (Wallet), sauvegarde IMMÉDIATE (niveaux + solde dans la même écriture),
## horloge gardée par DailyRewards, analytics. 100 % hors ligne.

signal changed
signal built(id: StringName, level: int)
## Palier fêté : `coins` déjà versées.
signal milestone(total: int, coins: int)
signal collected(coins: int)

var config: VillageConfig = preload("res://data/village.tres")
var core: VillageCore


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	core = VillageCore.new(config)
	SaveManager.register_system("village", self)


func save_state() -> Dictionary:
	return core.to_dict()


func load_state(d: Dictionary) -> void:
	core = VillageCore.new(config)
	core.from_dict(d)
	refresh()


## Horloge commune aux récompenses (remplaçable dans les tests).
func clock() -> MetaClock:
	return DailyRewards.clock


func refresh() -> void:
	core.accrue(clock().now(), DailyRewards.coherent())
	changed.emit()


func perks() -> GamePerks:
	return core.perks()


## Quelque chose à faire dans le village ? (pastille du menu)
func has_action() -> bool:
	return core.is_full() or core.affordable(Wallet.coins()) != null


func build(id: StringName) -> bool:
	var def := config.get_def(id)
	if def == null or not core.can_build(def, Wallet.coins()):
		return false
	var cost := core.next_cost(def)
	if not Wallet.spend(cost, &"village"):
		return false
	var gift := core.build(def, clock().now(), DailyRewards.coherent())
	if gift > 0:
		Wallet.earn(gift, &"village_milestone")
	SaveManager.save_data()
	Analytics.log_event(&"village_built", {"building": String(id), "building_level": core.level(id),
		"village_level": core.total(), "cost": cost})
	built.emit(id, core.level(id))
	if gift > 0:
		Analytics.log_event(&"village_milestone", {"village_level": core.total(), "reward": gift})
		milestone.emit(core.total(), gift)
	changed.emit()
	return true


## Vide le coffre. `multiplier` > 1 : seulement depuis le callback rewarded.
func collect(multiplier: int = 1) -> int:
	var n := core.collect(clock().now(), DailyRewards.coherent())
	if n <= 0:
		return 0
	var paid := Wallet.earn(n * maxi(multiplier, 1), &"village")
	SaveManager.save_data()
	Analytics.log_event(&"village_collected", {"coins": paid, "doubled": multiplier > 1,
		"village_level": core.total()})
	collected.emit(paid)
	changed.emit()
	return paid


func can_double() -> bool:
	return core.available() > 0 and AdsManager.is_rewarded_ready(AdsConfig.VILLAGE_CHEST)


func collect_with_ad() -> bool:
	if not can_double():
		return false
	return AdsManager.show_rewarded(AdsConfig.VILLAGE_CHEST, func() -> void: collect(2))
