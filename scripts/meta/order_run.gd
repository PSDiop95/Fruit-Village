class_name OrderRun
extends RefCounted
## V2-1.2 : évalue UNE partie de Commande à partir des événements de jeu déjà
## émis (fusions, combos, lâchers, danger) — aucune logique de jeu dupliquée.
## Pur : testable sans scène.

signal progressed
signal objectives_completed

var order: OrderDef
var progress: PackedInt32Array = PackedInt32Array()
var drops: int = 0
var score: int = 0
var danger_hit: bool = false
var completed: bool = false


func _init(p_order: OrderDef) -> void:
	order = p_order
	progress.resize(order.objective_count())


func on_drop() -> void:
	drops += 1
	progressed.emit()


func drops_left() -> int:
	return maxi(order.max_drops - drops, 0) if order.max_drops > 0 else 999


func can_drop() -> bool:
	return order.max_drops <= 0 or drops < order.max_drops


## Même contrat que MissionsCore.on_event (MissionDef.Kind, valeur, rang).
func on_event(kind: int, value: int = 1, rank: int = -1) -> void:
	var changed := false
	for i in order.objective_count():
		if order.objective_kinds[i] != kind:
			continue
		if kind == MissionDef.Kind.CREATE_RANK and order.rank_of(i) != rank:
			continue
		if kind == MissionDef.Kind.SCORE_SINGLE:
			progress[i] = maxi(progress[i], value)
		else:
			progress[i] += value
		changed = true
	if changed:
		_check()
		progressed.emit()


func set_score(s: int) -> void:
	score = maxi(s, 0)
	on_event(MissionDef.Kind.SCORE_SINGLE, score)


func on_danger() -> void:
	if order.no_danger and not danger_hit:
		danger_hit = true
		progressed.emit()


func objective_done(i: int) -> bool:
	return progress[i] >= order.objective_targets[i]


func objectives_met() -> bool:
	for i in order.objective_count():
		if not objective_done(i):
			return false
	return true


func _check() -> void:
	if not completed and objectives_met():
		completed = true
		objectives_completed.emit()


## Contrainte violée (alerte de ligne interdite).
func failed_constraint() -> bool:
	return order.no_danger and danger_hit


## Étoiles finales : 0 = échec ; 1 = objectifs ; 2 / 3 selon le score.
func stars() -> int:
	if not objectives_met() or failed_constraint():
		return 0
	if score >= order.star3_score:
		return 3
	if score >= order.star2_score:
		return 2
	return 1
