extends GutTest
## V2-2 : logiques pures (Fièvre, fruits magiques, Rush, village).

const HOUR := 3600


# ---------------------------------------------------------------- Fièvre

func test_fever_fills_then_runs_then_ends() -> void:
	var f := FeverCore.new(load("res://data/fever.tres"))
	var n := 0
	while not f.add_merge(2, 1):
		n += 1
		assert_lt(n, 100)
	assert_true(f.is_active())
	assert_eq(f.points_multiplier(), f.config.points_multiplier)
	assert_false(f.add_merge(8, 8), "pas de charge pendant la Fièvre")
	assert_false(f.tick(f.duration() - 0.1))
	assert_true(f.tick(0.2), "fin signalée une fois")
	assert_false(f.tick(1.0))
	assert_eq(f.points_multiplier(), 1)
	assert_eq(f.ratio(), 0.0)


func test_fever_combo_charges_more_and_goal_grows() -> void:
	var a := FeverCore.new()
	var b := FeverCore.new()
	a.add_merge(1, 1)
	b.add_merge(1, 4)
	assert_gt(b.charge, a.charge)
	var g := a.goal()
	a.count = 1
	assert_gt(a.goal(), g, "chaque Fièvre se mérite davantage")
	b.bonus_time = 3.0
	assert_almost_eq(b.duration(), b.config.duration + 3.0, 0.001)


# ---------------------------------------------------------------- Fruits magiques

func _specials(seed_value: int) -> SpecialsCore:
	var s := SpecialsCore.new(load("res://data/specials.tres"), seed_value)
	s.enabled = true
	return s


func test_specials_are_seeded_and_disabled_by_default() -> void:
	var a := _specials(7)
	var b := _specials(7)
	var off := SpecialsCore.new(load("res://data/specials.tres"), 7)
	var golds := 0
	for i in 400:
		var fill := 0.95 if i % 40 > 20 else 0.3
		var k := a.next_piece(fill)
		assert_eq(k, b.next_piece(fill))
		assert_eq(off.next_piece(fill), SpecialsCore.NONE)
		golds += int(k == SpecialsCore.GOLD)
	assert_between(golds, 5, 45, "≈ 5 %% de dorés")


func test_no_special_in_first_drops_and_bomb_only_when_full() -> void:
	var s := _specials(3)
	for i in s.config.min_drops - 1:
		assert_eq(s.next_piece(1.0), SpecialsCore.NONE)
	for i in 300:
		assert_ne(s.next_piece(0.2), SpecialsCore.BOMB, "panier peu rempli")
	var last := -1000
	for i in 300:
		if s.next_piece(1.0) == SpecialsCore.BOMB:
			assert_gte(i - last, s.config.bomb_min_gap)
			last = i
	assert_gt(last, 0)


func test_joker_is_earned_by_combos() -> void:
	var s := _specials(1)
	assert_true(s.on_combo(s.config.joker_combo), "gros combo")
	assert_eq(s.next_piece(0.0), SpecialsCore.JOKER, "servie au lâcher suivant")
	assert_true(s.is_extra())
	s.joker_every_bonus = 100
	assert_eq(s.joker_every(), s.config.joker_every_min, "plancher")
	var won := 0
	for i in s.config.joker_every_min:
		won += int(s.on_combo(2))
	assert_eq(won, 1)
	for i in 10:
		s.on_combo(s.config.joker_combo)
	assert_eq(s.pending_jokers, s.config.joker_max_pending, "réserve plafonnée")


func test_gold_coins() -> void:
	var s := _specials(1)
	assert_eq(s.gold_coins(3, 0), 0)
	assert_eq(s.gold_coins(3, 2), 2 * s.gold_coins(3, 1))
	assert_gt(s.gold_coins(6, 1), s.gold_coins(1, 1))


# ---------------------------------------------------------------- Rush

func test_rush_clock() -> void:
	var c := RushClock.new(load("res://data/rush.tres"), 4.0)
	assert_almost_eq(c.time_left, 94.0, 0.001)
	assert_false(c.tick(5.0), "rien avant le premier lâcher")
	assert_almost_eq(c.time_left, 94.0, 0.001)
	c.start()
	assert_eq(c.on_merge(1, 1), 0.0)
	assert_gt(c.on_merge(1, c.config.bonus_min_combo), 0.0)
	for i in 200:
		c.on_merge(9, 8)
	assert_almost_eq(c.bonus_total, c.config.bonus_max, 0.001, "temps gagné plafonné")
	assert_true(c.tick(10_000.0))
	assert_false(c.tick(1.0), "fin signalée une fois")
	assert_eq(c.on_merge(9, 8), 0.0, "plus de bonus après la fin")


# ---------------------------------------------------------------- Village

func _village() -> VillageCore:
	return VillageCore.new(load("res://data/village.tres"))


func test_village_data_is_consistent() -> void:
	var cfg: VillageConfig = load("res://data/village.tres")
	assert_eq(cfg.buildings.size(), 6)
	assert_eq(cfg.milestones.size(), cfg.milestone_coins.size())
	assert_eq(cfg.milestones[cfg.milestones.size() - 1], cfg.max_total(), "dernier palier = village fini")
	for b in cfg.buildings:
		assert_eq(b.costs.size(), 5, b.id)
		assert_eq(b.income.size(), b.costs.size(), b.id)
		assert_eq(b.perk_values.size(), b.costs.size(), b.id)
		for i in range(1, b.costs.size()):
			assert_gt(b.costs[i], b.costs[i - 1])
			assert_gte(b.income[i], b.income[i - 1])
			assert_gt(b.perk_values[i], b.perk_values[i - 1])


func test_village_production_is_capped_and_collected_once() -> void:
	var v := _village()
	var m := v.config.get_def(&"marche")
	v.build(m, 1000, true)
	assert_eq(v.available(), 0)
	v.accrue(1000 + HOUR, true)
	assert_eq(v.available(), int(m.income[0]))
	v.accrue(1000 + 400 * HOUR, true)
	assert_true(v.is_full())
	var got := v.collect(1000 + 400 * HOUR, true)
	assert_eq(got, v.capacity())
	assert_eq(v.collect(1000 + 400 * HOUR, true), 0, "jamais deux fois")


func test_village_ignores_incoherent_clock() -> void:
	var v := _village()
	v.build(v.config.get_def(&"marche"), 100_000, true)
	v.accrue(100_000 + 50 * HOUR, false)
	assert_eq(v.available(), 0)
	assert_eq(v.last_time, 100_000, "repère inchangé")
	v.accrue(100_000 - HOUR / 10, true)
	assert_eq(v.available(), 0, "petit recul : pas de gain")


func test_village_unlock_order_costs_and_milestones() -> void:
	var v := _village()
	var cfg := v.config
	assert_false(v.is_unlocked(cfg.get_def(&"pirogue")))
	assert_false(v.can_build(cfg.get_def(&"marche"), 19))
	assert_eq(v.affordable(20).id, &"marche")
	assert_null(v.affordable(5))
	var gifts := 0
	var guard := 0
	while not v.is_complete():
		guard += 1
		assert_lt(guard, 60)
		gifts += v.build(v.next_goal(), 0, true)
	var sum := 0
	for g in cfg.milestone_coins:
		sum += g
	assert_eq(gifts, sum, "chaque palier payé une fois")
	assert_null(v.next_goal())
	assert_eq(v.baobab_stage(), cfg.baobab_stages.size())
	var p := v.perks()
	assert_gt(p.coins_pct, 0.0)
	assert_gt(p.gold_chance, 0.0)
	assert_gt(p.fever_time, 0.0)
	assert_gt(p.rush_time, 0.0)
	assert_gt(p.joker_every, 0)
	assert_gt(v.chest_hours(), cfg.chest_hours)


func test_village_save_roundtrip_and_sanitize() -> void:
	var v := _village()
	v.build(v.config.get_def(&"marche"), 5000, true)
	v.accrue(5000 + 2 * HOUR, true)
	var w := _village()
	w.from_dict(JSON.parse_string(JSON.stringify(v.to_dict())))
	assert_eq(w.to_dict(), v.to_dict())
	w.from_dict({"levels": {"marche": 99, "puits": "x", "futur": 2}, "chest": 1e9, "last_time": -5,
		"milestones_done": 50})
	assert_eq(w.level(&"marche"), 5)
	assert_eq(w.level(&"puits"), 0)
	assert_eq(w.level(&"futur"), 2, "bâtiment d'une version future conservé")
	assert_lte(w.available(), w.capacity())
	assert_eq(w.last_time, 0)
	w.from_dict({})
	assert_eq(w.total(), 0)


func test_fence_never_pays_the_chest_twice() -> void:
	var trusted := {"systems": {"village": {"chest": 30.0, "last_time": 1000, "collected_total": 10}}}
	var suspect := {"systems": {"village": {"chest": 0.0, "last_time": 2000, "collected_total": 40}}}
	var out := SaveRecovery.fence(trusted, suspect)
	assert_eq(out["systems"]["village"]["chest"], 0.0)
	assert_eq(out["systems"]["village"]["last_time"], 2000)
