class_name FeverFx
extends Node
## Effets V2-2 : Fièvre du marché (lueur dorée, confettis, musique accélérée),
## fruits magiques (carambole, piment, doré), secondes de Rush, record battu.
## N'écoute que les signaux de Game ; réutilise les pools de Juice.

const GOLD := Color("ffc21a")

var juice: Juice
var game: Game
var config: JuiceConfig
var _aura: ColorRect
var _aura_mat: ShaderMaterial
var _aura_level: float = 0.0
var _next_burst: float = 0.0
var _time: float = 0.0
var _side: float = 1.0
var _lit: Fruit
var _told: Dictionary = {}  # textes déjà montrés dans la partie
var _tick_at: int = 0


func bind(j: Juice) -> void:
	juice = j
	game = j.game
	config = j.config
	_aura = ColorRect.new()
	_aura.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aura_mat = ShaderMaterial.new()
	_aura_mat.shader = preload("res://assets/shaders/vignette.gdshader")
	_aura_mat.set_shader_parameter("tint", Color(1.0, 0.66, 0.08))
	_aura_mat.set_shader_parameter("intensity", 0.0)
	_aura.material = _aura_mat
	_aura.visible = false
	_aura_mat.set_shader_parameter("inner", 0.55)
	_aura_mat.set_shader_parameter("outer", 1.15)
	# Sous le HUD (calque 1) : la lueur ne délave ni le score ni les boutons.
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	layer.add_child(_aura)
	game.fever_started.connect(_on_fever_started)
	game.fever_ended.connect(_on_fever_ended)
	game.joker_won.connect(_on_joker_won)
	game.special_ready.connect(_on_special_ready)
	game.gold_merged.connect(_on_gold_merged)
	game.season_merged.connect(_on_season_merged)
	game.bomb_lit.connect(_on_bomb_lit)
	game.exploded.connect(_on_exploded)
	game.time_bonus.connect(_on_time_bonus)
	game.score_changed.connect(_on_score)


func _exit_tree() -> void:
	Audio.set_music_pitch(1.0)


func _on_fever_started() -> void:
	Audio.set_music_pitch(game.fever.config.music_pitch)
	Audio.play(config.sounds.fever_start, config.discover_volume_db)
	juice.play_voice(config.sounds.voice_wooy, true)
	juice.show_big_text(Loc.t("JUICE_FEVER") + "\n" + Loc.t("JUICE_FEVER_SUB"), Color("ff6a00"), 120, 1.1)
	juice.shake.add(config.big_merge_trauma)
	juice.vibrate(config.vibrate_big_merge_ms)
	_aura.visible = true
	_next_burst = 0.0
	for x in [-1.6, 1.6]:
		juice.burst(juice.confetti_pool, Vector3(x, game.config.basket_height + 1.0, Juice.FX_Z))


func _on_fever_ended() -> void:
	Audio.set_music_pitch(1.0)
	Audio.play(config.sounds.fever_end, config.combo_volume_db)


func _on_joker_won() -> void:
	Audio.play(config.sounds.special, config.discover_volume_db)
	var at := game.preview_visual().global_position
	juice.burst(juice.star_pool, Vector3(at.x, at.y, Juice.FX_Z))
	juice.float_text(Vector3(0, game.config.danger_line_y - 0.9, Juice.FX_Z), _joker_title(), GOLD, 0.8)


func _on_special_ready(kind: StringName) -> void:
	var at := game.preview_visual().global_position
	juice.burst(juice.star_pool, Vector3(at.x, at.y, Juice.FX_Z))
	if kind == SpecialsCore.GOLD:
		return
	Audio.play(config.sounds.special, config.combo_volume_db, 1.0 if kind == SpecialsCore.JOKER else 0.7)
	if _told.has(kind):
		return
	_told[kind] = true
	if kind == SpecialsCore.JOKER:
		juice.show_hint(_joker_title(), Loc.t("JUICE_JOKER_SUB"), GOLD)
	else:
		juice.show_hint(Loc.t("JUICE_BOMB"), Loc.t("JUICE_BOMB_SUB"), Color("ee2c1c"))


func _on_gold_merged(pos: Vector3, coins: int) -> void:
	Audio.play(config.sounds.gold, config.combo_volume_db + 3.0)
	var p := Vector3(pos.x, pos.y + 0.5, Juice.FX_Z)
	juice.burst(juice.star_pool, p)
	juice.burst(juice.splash_pool, p, GOLD)
	juice.float_text(p + Vector3(0, 0.35, 0.1), Loc.f("ORDER_REWARD", [coins]), GOLD, 1.15)


## « Carambole magique ! », ou le nom du fruit de saison.
func _joker_title() -> String:
	return Loc.f("JUICE_SEASON", [StringName(Seasons.key(game.season.id, "FRUIT"))]) if game.season \
		else Loc.t("JUICE_JOKER")


func _on_season_merged(pos: Vector3, count: int) -> void:
	Audio.play(config.sounds.gold, config.combo_volume_db + 3.0)
	var p := Vector3(pos.x, pos.y + 0.5, Juice.FX_Z)
	juice.burst(juice.star_pool, p)
	juice.burst(juice.splash_pool, p, game.season.fruit.color)
	juice.float_text(p + Vector3(0, 1.15, 0.1), Loc.f("JUICE_SEASON_PLUS", [count, StringName(Seasons.key(game.season.id, "FRUIT"))]),
		game.season.fruit.color.lerp(Color.WHITE, 0.6), 1.0)


func _on_bomb_lit(f: Fruit) -> void:
	_lit = f
	f.visual().pop(1.0, 1.35, game.specials_config.bomb_fuse)
	Audio.play(config.sounds.tick, 0.0, 1.4)


func _on_exploded(pos: Vector3, points: int) -> void:
	_lit = null
	var p := Vector3(pos.x, pos.y, Juice.FX_Z)
	Audio.play(config.sounds.explosion, config.discover_volume_db)
	juice.shake.add(config.big_merge_trauma * 1.6)
	juice.bump_basket(config.basket_bump_merge * 1.5)
	juice.vibrate(config.vibrate_baobab_ms)
	juice.hit_stop()
	(juice.flash_pool.acquire() as FxItems.Flash).start(p, game.specials_config.bomb_radius * 1.5)
	(juice.ring_pool.acquire() as FxItems.Ring).start(p, game.specials_config.bomb_radius * 0.8, Color("ff7a1a"))
	juice.burst(juice.splash_pool, p, Color("ff5a1a"))
	juice.burst(juice.splash_pool, p, GOLD)
	juice.burst(juice.puff_pool, p, Color("5a4038"))
	if points > 0:
		juice.float_text(p + Vector3(0, 0.6, 0.1), "+%d" % points, Color("ffb03a"), 1.3)


func _on_time_bonus(pos: Vector3, seconds: float) -> void:
	Audio.play(config.sounds.time_bonus, config.combo_volume_db)
	juice.float_text(Vector3(pos.x, pos.y - 0.45, Juice.FX_Z), Loc.f("JUICE_TIME_BONUS", [roundi(seconds)]),
		Color("7be0ff"), 1.0)


## Record : « encore N points » à l'approche, puis fête au passage. Une fois.
func _on_score(score: int) -> void:
	var best := game.start_best
	if best <= 0 or not game.has_extras():
		return
	if score > best and not _told.has(&"record"):
		_told[&"record"] = true
		juice.show_big_text(Loc.t("JUICE_NEW_RECORD"), Color("e8a800"), 100, 1.0)
		Audio.play(config.sounds.discover, config.discover_volume_db)
		for x in [-1.4, 1.4]:
			juice.burst(juice.confetti_pool, Vector3(x, game.config.basket_height + 1.0, Juice.FX_Z))
	elif score >= best * config.near_record_ratio and score < best and not _told.has(&"near"):
		_told[&"near"] = true
		juice.show_hint(Loc.f("JUICE_NEAR_RECORD", [best - score]), "", GOLD)


func _process(delta: float) -> void:
	if game == null:
		return
	var dt := clampf(delta / maxf(Engine.time_scale, 0.0001), 0.0, 0.1)
	_time += dt
	var on := game.fever.is_active()
	_aura_level = move_toward(_aura_level, 1.0 if on else 0.0, dt * 2.5)
	_aura.visible = _aura_level > 0.0
	if _aura.visible:
		var pulse := 0.8 + 0.2 * sin(_time * 9.0)
		_aura_mat.set_shader_parameter("intensity",
			_aura_level * pulse * config.fever_aura_alpha * (0.6 if juice.reduced else 1.0))
	if on and not get_tree().paused:
		_next_burst -= dt
		if _next_burst <= 0.0:
			_next_burst = config.fever_burst_interval * (2.0 if juice.reduced else 1.0)
			_side = -_side
			juice.burst(juice.star_pool, Vector3(_side * game.config.basket_inner_width * 0.5,
				randf_range(1.0, game.config.danger_line_y), Juice.FX_Z))
	if is_instance_valid(_lit) and _lit.fuse >= 0.0:
		if int(_time * 14.0) % 2 == 0:
			_lit.visual().flash(0.12)
	_update_rush_tick()


## Rush : tic-tac des dernières secondes.
func _update_rush_tick() -> void:
	if game.rush == null or game.is_over or not game.rush.is_warning():
		_tick_at = 0
		return
	var s := ceili(game.rush.time_left)
	if s != _tick_at:
		_tick_at = s
		Audio.play(config.sounds.tick, 2.0, 1.0 if s > 3 else 1.3)
