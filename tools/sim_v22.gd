extends SceneTree
## Équilibrage V2-2 : un robot joue de vraies parties (physique réelle, sans
## effets) et mesure scores, pièces, Fièvres. Une ligne CSV par partie.
## Usage : Godot --headless --fixed-fps 60 --path . -s tools/sim_v22.gd -- <mode> <graine> <extras 0|1> <secondes>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var mode := StringName(a[0])
	var seed_v := int(a[1])
	var extras := int(a[2]) == 1
	var budget := float(a[3])
	var save := root.get_node("SaveManager")
	var path := "user://sim_%s_%d_%s.json" % [mode, seed_v, a[2]]
	save.erase_files(path)
	save.use_path(path)
	save.games_played = 5
	var t0 := Time.get_ticks_msec()
	var game_script: GDScript = load("res://scripts/game.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	while (Time.get_ticks_msec() - t0) / 1000.0 < budget:
		seed_v += 1000
		var g: Node3D = game_script.new()
		g.mode = mode
		g.seed_value = seed_v
		g.juice_enabled = false
		root.add_child(g)
		if not extras:
			g.specials.enabled = false
			g.fever.config = g.fever.config.duplicate()
			g.fever.config.gauge_first = 1e12
		var time := 0.0
		var wait := 0.5
		var fever_time := 0.0
		while not g.is_over and time < 1500.0 and g.meta.drops < 180:
			await physics_frame
			time += 1.0 / 60.0
			wait -= 1.0 / 60.0
			if g.fever.is_active():
				fever_time += 1.0 / 60.0
			if wait <= 0.0 and g._cooldown <= 0.0:
				g.drop(_aim(g, rng))
				# Rythme humain : plus vif pendant la Fièvre et en Rush.
				wait = rng.randf_range(0.35, 0.6) if g.fever.is_active() else \
					(rng.randf_range(0.6, 0.9) if mode == &"rush" else rng.randf_range(0.8, 1.5))
			if (Time.get_ticks_msec() - t0) / 1000.0 > budget:
				break
		if true:
			print(("SIM" if g.is_over else "PART") + ",%s,%d,%d,%d,%d,%d,%d,%.0f,%.0f" % [mode, int(extras), g.score, g.max_rank_reached,
				g.meta.drops, g.fever.count, g.gold_coins, time, fever_time])
		g.queue_free()
		await process_frame
	save.erase_files(path)
	quit()


## Vise le fruit identique le plus haut et dégagé, sinon la colonne la plus basse.
func _aim(g: Node3D, rng: RandomNumberGenerator) -> float:
	var rank: int = g.spawner.current()
	var best := NAN
	var best_y := -1.0
	var tops: Array[float] = [0, 0, 0, 0, 0, 0, 0, 0]
	var half: float = g.config.basket_inner_width * 0.5
	for f in g.fruits():
		var c := clampi(int((f.position.x + half) / (half * 2.0) * 8.0), 0, 7)
		tops[c] = maxf(tops[c], f.top_y())
	for f in g.fruits():
		if f.kind != &"":
			continue
		var c := clampi(int((f.position.x + half) / (half * 2.0) * 8.0), 0, 7)
		var clear: bool = f.top_y() >= tops[c] - 0.25
		var wanted: bool = f.rank == rank or (g.specials.piece == &"joker" and f.rank >= 4)
		if wanted and clear and f.position.y > best_y:
			best = f.position.x
			best_y = f.position.y
	if is_nan(best):
		var c := tops.find(tops.min())
		best = -half + (c + 0.5) * half * 2.0 / 8.0
	return best + rng.randf_range(-0.12, 0.12)
