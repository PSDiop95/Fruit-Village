class_name RushClock
extends RefCounted
## Chrono du mode Rush (logique pure). Démarre au premier lâcher.

var config: RushConfig
var time_left: float = 0.0
var bonus_total: float = 0.0
var running: bool = false


func _init(cfg: RushConfig = null, extra_seconds: float = 0.0) -> void:
	config = cfg if cfg else RushConfig.new()
	time_left = config.seconds + maxf(extra_seconds, 0.0)


func start() -> void:
	running = true


## true : le temps vient de s'écouler.
func tick(dt: float) -> bool:
	if not running or time_left <= 0.0:
		return false
	time_left = maxf(time_left - dt, 0.0)
	return time_left <= 0.0


## Secondes gagnées par une fusion (0 si aucune ou plafond atteint).
func on_merge(rank: int, combo: int) -> float:
	if time_left <= 0.0:
		return 0.0
	var gain := 0.0
	if combo >= config.bonus_min_combo:
		gain += config.bonus_seconds
	if rank >= config.bonus_big_rank or rank < 0:
		gain += config.bonus_big_seconds
	gain = minf(gain, config.bonus_max - bonus_total)
	if gain <= 0.0:
		return 0.0
	bonus_total += gain
	time_left += gain
	return gain


func is_warning() -> bool:
	return running and time_left > 0.0 and time_left <= config.warn_seconds
