class_name SpecialsCore
extends RefCounted
## Tirage des fruits magiques (logique pure, à graine). Ne touche jamais la
## file du Spawner : carambole et piment sont des lâchers EN PLUS, le fruit
## doré est le fruit prévu, simplement doré.

const NONE := &""
const GOLD := &"gold"
const JOKER := &"joker"
const BOMB := &"bomb"

var config: SpecialsConfig
var enabled: bool = false
## Bonus du village.
var gold_bonus: float = 0.0
var joker_every_bonus: int = 0
## Nature du fruit tenu.
var piece: StringName = NONE
var pending_jokers: int = 0
var combos: int = 0
var drops: int = 0
var last_bomb_drop: int = -1000

var _rng := RandomNumberGenerator.new()


func _init(cfg: SpecialsConfig = null, seed_value: int = 0) -> void:
	config = cfg if cfg else SpecialsConfig.new()
	_rng.seed = hash([seed_value, "specials"])


func joker_every() -> int:
	return maxi(config.joker_every - joker_every_bonus, config.joker_every_min)


## Le fruit tenu vient d'être lâché : choisit la nature du suivant.
## `fill` : hauteur du tas / ligne de danger. Deux tirages à chaque appel :
## la séquence ne dépend pas de la branche prise.
func next_piece(fill: float) -> StringName:
	drops += 1
	var roll_bomb := _rng.randf()
	var roll_gold := _rng.randf()
	piece = NONE
	if not enabled:
		return piece
	if pending_jokers > 0:
		pending_jokers -= 1
		piece = JOKER
	elif drops < config.min_drops:
		pass
	elif config.bomb_def and fill >= config.bomb_fill \
			and drops - last_bomb_drop >= config.bomb_min_gap and roll_bomb < config.bomb_chance:
		last_bomb_drop = drops
		piece = BOMB
	elif roll_gold < config.gold_chance + gold_bonus:
		piece = GOLD
	return piece


## Fusion au niveau de combo `level`. true : une carambole est gagnée.
func on_combo(level: int) -> bool:
	if not enabled or config.joker_def == null or level < 2:
		return false
	var won := level == config.joker_combo
	if level == 2:
		combos += 1
		if combos >= joker_every():
			combos = 0
			won = true
	if not won or pending_jokers >= config.joker_max_pending:
		return false
	pending_jokers += 1
	return true


## Carambole ou piment : lâcher en plus, hors file du Spawner.
func is_extra() -> bool:
	return piece == JOKER or piece == BOMB


func gold_coins(rank_created: int, gold_fruits: int) -> int:
	if gold_fruits <= 0:
		return 0
	return gold_fruits * int(round(config.gold_coins_base + config.gold_coins_per_rank * maxi(rank_created, 0)))
