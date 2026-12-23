class_name FeverCore
extends RefCounted
## Fièvre du Sabar : jauge et durée (logique pure, sans nœud).

var config: FeverConfig
## Secondes ajoutées par le village (Case du sabar).
var bonus_time: float = 0.0
var charge: float = 0.0
var time_left: float = 0.0
## Fièvres déclenchées dans la partie.
var count: int = 0


func _init(cfg: FeverConfig = null) -> void:
	config = cfg if cfg else FeverConfig.new()


func is_active() -> bool:
	return time_left > 0.0


func goal() -> float:
	return config.gauge_first * pow(config.gauge_growth, count)


func duration() -> float:
	return config.duration + bonus_time


## Remplissage affiché : charge hors Fièvre, temps restant pendant.
func ratio() -> float:
	if is_active():
		return clampf(time_left / maxf(duration(), 0.01), 0.0, 1.0)
	return clampf(charge / maxf(goal(), 0.01), 0.0, 1.0)


## Une fusion a eu lieu (`rank` créé, `combo` courant). true : la Fièvre démarre.
## Pendant la Fièvre, la jauge ne se remplit pas (pas de Fièvre perpétuelle).
func add_merge(rank: int, combo: int) -> bool:
	if is_active():
		return false
	var k := 1.0 + config.charge_per_combo * maxi(combo - 1, 0)
	charge += (config.charge_base + config.charge_per_rank * maxi(rank, 0)) * k
	if charge < goal():
		return false
	charge = 0.0
	count += 1
	time_left = duration()
	return true


## Avance le temps. true : la Fièvre vient de se terminer.
func tick(dt: float) -> bool:
	if not is_active():
		return false
	time_left = maxf(time_left - dt, 0.0)
	return not is_active()


func stop() -> void:
	time_left = 0.0


## Combo retenu pour une fusion : plafonné pendant la Fièvre.
func combo(mult: int) -> int:
	return mini(mult, config.combo_cap) if is_active() else mult


func points_multiplier() -> int:
	return config.points_multiplier if is_active() else 1
