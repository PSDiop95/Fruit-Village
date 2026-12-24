extends GutTest
## V2-4, règles pures : semaine du classement, plan de synchronisation, fusion.

const SUNDAY := 1_766_300_400  # dimanche 21/12/2025 07:00 UTC = minuit UTC-7

var shop: IapConfig = preload("res://data/iap.tres")


func _board() -> LeaderboardCore:
	return LeaderboardCore.new(preload("res://data/social.tres"))


# ---------------------------------------------------------------- Semaine

func test_week_starts_on_sunday_midnight_utc_minus_7() -> void:
	var c := _board()
	var d := Time.get_datetime_dict_from_unix_time(SUNDAY)
	assert_eq([d["weekday"], d["hour"]], [0, 7])
	assert_eq(c.week_of(SUNDAY), c.week_of(SUNDAY - 1) + 1, "change exactement à cette seconde")
	assert_eq(c.week_of(SUNDAY + LeaderboardCore.WEEK - 1), c.week_of(SUNDAY))
	assert_eq(c.week_start(c.week_of(SUNDAY + 1000)), SUNDAY)
	assert_eq(c.seconds_left(SUNDAY + 10), LeaderboardCore.WEEK - 10)


func test_record_keeps_best_and_queue() -> void:
	var c := _board()
	assert_true(c.record(500, SUNDAY))
	assert_false(c.record(300, SUNDAY + 60))
	assert_eq(c.pending(SUNDAY + 60), 500)
	c.mark_sent(500, c.week)
	assert_eq(c.pending(SUNDAY + 60), 0, "rien à renvoyer")
	assert_true(c.record(900, SUNDAY + 120))
	assert_eq(c.pending(SUNDAY + 120), 900)
	assert_eq(c.games, 3)


func test_finished_week_goes_to_history_and_is_never_sent() -> void:
	var c := _board()
	c.record(500, SUNDAY)
	var next := SUNDAY + LeaderboardCore.WEEK
	assert_eq(c.pending(next), 0, "score périmé : pas envoyé dans la nouvelle semaine")
	assert_true(c.roll(next))
	assert_eq([c.best, c.games, c.sent], [0, 0, 0])
	assert_eq(c.history[0], {"w": c.week - 1, "s": 500})
	assert_false(c.roll(SUNDAY), "jamais en arrière")
	for i in 20:
		c.record(10 + i, next + i * LeaderboardCore.WEEK)
	assert_eq(c.history.size(), c.config.history_weeks)


func test_late_answer_from_last_week_is_ignored() -> void:
	var c := _board()
	c.record(500, SUNDAY)
	var old := c.week
	c.record(100, SUNDAY + LeaderboardCore.WEEK)
	c.mark_sent(500, old)
	assert_eq(c.sent, 0)


func test_board_survives_json_and_garbage() -> void:
	var c := _board()
	c.record(500, SUNDAY)
	c.record(700, SUNDAY + LeaderboardCore.WEEK)
	var d := _board()
	d.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(d.to_dict(), c.to_dict())
	d.from_dict({"week": -9, "best": -5, "sent": 99, "history": "?"})
	assert_eq([d.week, d.best, d.sent], [-1, 0, 0])
	d.from_dict({})
	assert_true(d.record(1, SUNDAY))


# ---------------------------------------------------------------- Plan

func _save(coins: int, earned: int, games: int = 3, extra: Dictionary = {}) -> Dictionary:
	var sys := {"wallet": {"coins": coins, "earned": earned, "spent": earned - coins, "stock": {}},
		"progression": {"xp": games * 100}}
	sys.merge(extra, true)
	return {"version": 2, "core": {"best_score": games * 50, "best_rank": 2, "games_played": games,
		"settings": {"language": "fr", "quality": 1, "basket_skin": ""}}, "systems": sys}


func _json(p: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(p))


func _online(p: Dictionary, rev: String, seen: Array) -> Dictionary:
	return _json(SaveMerge.outgoing(p, rev, seen, 1000))


func test_plan_matrix() -> void:
	var a := _save(100, 100)
	var b := _save(300, 300, 5)
	var blank := {"core": {"games_played": 0}, "systems": {"wallet": {"coins": 100}}}
	var none := {}
	var st := {"rev": "r1", "print": SaveMerge.fingerprint(a), "seen": ["r1"]}
	assert_eq(SaveMerge.plan(blank, _online(b, "r1", ["r1"]), none), SaveMerge.Plan.TAKE_REMOTE, "réinstallation")
	assert_eq(SaveMerge.plan(blank, _online(blank, "r1", ["r1"]), none), SaveMerge.Plan.NOTHING)
	assert_eq(SaveMerge.plan(a, _online(a, "r9", ["r9"]), none), SaveMerge.Plan.NOTHING, "même partie")
	assert_eq(SaveMerge.plan(b, _online(a, "r1", ["r1"]), st), SaveMerge.Plan.UPLOAD, "joué ici seulement")
	assert_eq(SaveMerge.plan(a, _online(b, "r2", ["r1", "r2"]), st), SaveMerge.Plan.TAKE_REMOTE, "joué ailleurs seulement")
	assert_eq(SaveMerge.plan(_save(120, 120, 4), _online(b, "r2", ["r1", "r2"]), st), SaveMerge.Plan.CONFLICT, "joué des deux côtés")
	assert_eq(SaveMerge.plan(a, _online(b, "r7", ["r7"]), none), SaveMerge.Plan.CONFLICT, "premier lien, deux parties")


## Envoi annoncé réussi mais jamais arrivé (le plugin répond avant la fin) :
## l'autre appareil ne descend pas de notre version, on ne doit rien écraser.
func test_lost_upload_is_never_mistaken_for_a_fast_forward() -> void:
	var a := _save(100, 100)
	var st := {"rev": "perdu", "print": SaveMerge.fingerprint(a), "seen": ["r1", "perdu"]}
	assert_eq(SaveMerge.plan(a, _online(_save(50, 50, 2), "r1", ["r1"]), st), SaveMerge.Plan.UPLOAD, "on renvoie")
	assert_eq(SaveMerge.plan(a, _online(_save(300, 300, 5), "r2", ["r1", "r2"]), st), SaveMerge.Plan.CONFLICT)


## Deux téléphones, chacun un premier achat identique : pas la même partie.
func test_same_looking_games_with_different_purchases_differ() -> void:
	var a := IapCore.new(shop)
	var b := IapCore.new(shop)
	a.apply(IapPurchase.make(&"fv_coins_s", "a"))
	b.apply(IapPurchase.make(&"fv_coins_s", "b"))
	var x := _save(1200, 1200, 0, {"iap": a.to_dict()})
	var y := _save(1200, 1200, 0, {"iap": b.to_dict()})
	assert_eq(SaveMerge.plan(x, _online(y, "r1", ["r1"]), {}), SaveMerge.Plan.CONFLICT)
	assert_eq(SaveMerge.combine(x, _json(y), shop)["systems"]["wallet"]["coins"], 2400)


func test_fingerprint_ignores_time_and_json_types() -> void:
	var a := _save(100, 100, 3, {"village": {"levels": {"well": 1}, "chest": 1.5, "last_time": 5}, "ads": {"n": 1}})
	var f := SaveMerge.fingerprint(a)
	assert_eq(SaveMerge.fingerprint(_json(a)), f)
	a["systems"]["village"]["chest"] = 9.0
	a["systems"]["village"]["last_time"] = 99
	a["systems"]["ads"]["n"] = 7
	assert_eq(SaveMerge.fingerprint(a), f, "le temps qui passe n'est pas une progression")
	a["systems"]["village"]["levels"]["well"] = 2
	assert_ne(SaveMerge.fingerprint(a), f)


# ---------------------------------------------------------------- Fusion

func test_combine_keeps_coins_of_base_only_and_best_of_the_rest() -> void:
	var a := _save(100, 400, 3, {"village": {"levels": {"well": 2}}, "collection": {"found": [0, 1, 4]},
		"orders": {"stars": {"o1": 1, "o2": 3}}, "achievements": {"unlocked": {"x": 5}, "claimed": ["x"]},
		"rush": {"best": 10}})
	var b := _save(900, 900, 8, {"village": {"levels": {"well": 1}}, "collection": {"found": [0, 2]},
		"orders": {"stars": {"o1": 2}}, "achievements": {"unlocked": {"x": 6, "y": 7}, "claimed": ["x", "y"]},
		"rush": {"best": 90}, "futur": {"v": 1}})
	var before := a.duplicate(true)
	var m := SaveMerge.combine(a, _json(b), shop)
	assert_eq(a, before, "l'original n'est pas modifié")
	assert_eq(m["systems"]["wallet"], a["systems"]["wallet"], "aucune pièce ajoutée")
	assert_eq(m["systems"]["village"], a["systems"]["village"], "le village suit le porte-monnaie")
	assert_eq([m["core"]["best_score"], m["core"]["games_played"]], [400, 8])
	assert_eq(m["systems"]["progression"]["xp"], 800)
	assert_eq(m["systems"]["collection"]["found"], [0, 1, 2, 4])
	assert_eq(m["systems"]["orders"]["stars"], {"o1": 2, "o2": 3})
	assert_eq(m["systems"]["achievements"]["unlocked"].keys(), ["x", "y"])
	assert_eq(m["systems"]["achievements"]["claimed"], ["x"], "récompense non versée : encore à prendre")
	assert_eq(m["systems"]["rush"]["best"], 90)
	assert_true(m["systems"].has("futur"), "section inconnue conservée")


func test_paid_purchases_of_the_other_side_are_never_lost_nor_doubled() -> void:
	var core := IapCore.new(shop)
	core.apply(IapPurchase.make(&"fv_coins_m", "t1"))
	core.apply(IapPurchase.make(&"fv_starter", "t2"))
	core.apply(IapPurchase.make(&"fv_coins_s", "t3", IapPurchase.State.PURCHASED, true, "", 2))
	var b := _save(0, 0, 8, {"iap": core.to_dict()})
	var a := _save(100, 100, 3)
	var m := SaveMerge.combine(a, _json(b), shop)
	assert_eq(m["systems"]["wallet"]["coins"], 100 + 4000 + 1500 + 2400)
	assert_eq(m["systems"]["wallet"]["stock"]["shake"], 2)
	assert_eq(m["systems"]["iap"]["owned"], ["fv_starter"])
	assert_true(SaveRecovery.wallet_consistent(m["systems"]["wallet"], 0))
	var again := SaveMerge.combine(m, _json(b), shop)
	assert_eq(again["systems"]["wallet"]["coins"], m["systems"]["wallet"]["coins"], "une seule fois")
	assert_eq(SaveMerge.combine(a, _json(b), shop, 5000)["systems"]["wallet"]["coins"], 5000, "plafond respecté")


func test_iap_journal_reads_old_and_new_format() -> void:
	var c := IapCore.new(shop)
	c.from_dict({"owned": ["fv_no_ads"], "credited": ["k1"]})
	assert_eq(c.to_dict(), {"owned": ["fv_no_ads"], "credited": ["k1"], "paid": {}})
	for i in IapCore.MAX_CREDITED + 5:
		c.apply(IapPurchase.make(&"fv_coins_s", "t%d" % i))
	assert_eq(c.paid.size(), IapCore.MAX_CREDITED, "le détail suit le journal")


func test_incoming_keeps_device_settings_and_state() -> void:
	var local := _save(1, 1, 1, {"social": {"linked": true}, "ads": {"n": 4}, "cloud": {"rev": "x"}})
	local["core"]["settings"]["language"] = "en"
	var remote := _online(_save(5, 5, 9), "r", ["r"])
	remote["core"]["settings"]["basket_skin"] = "gold"
	var d := SaveMerge.incoming(remote, local)
	assert_eq(d["core"]["settings"], {"language": "en", "quality": 1, "basket_skin": "gold"})
	assert_eq(d["systems"]["social"], {"linked": true})
	assert_eq(d["systems"]["ads"], {"n": 4})
	assert_eq(d["systems"]["wallet"]["coins"], 5.0)
	assert_false(SaveMerge.outgoing(local, "r", [], 1)["systems"].has("social"), "rien d'intime en ligne")


func test_week_merge() -> void:
	var a := _save(1, 1, 1, {"leaderboard_queue": {"week": 5, "best": 10, "sent": 10, "history": []}})
	var b := _save(1, 1, 1, {"leaderboard_queue": {"week": 5, "best": 30, "sent": 0, "history": []}})
	var m: Dictionary = SaveMerge.combine(a, b, shop)["systems"]["leaderboard_queue"]
	assert_eq([m["best"], m["sent"]], [30, 10], "le meilleur score reste à envoyer")
	b["systems"]["leaderboard_queue"]["week"] = 6
	assert_eq(SaveMerge.combine(a, b, shop)["systems"]["leaderboard_queue"]["week"], 6)


## Deux appareils, 600 histoires au hasard (parties, dépenses, achats, envois
## perdus) : jamais de pièce créée, jamais d'achat perdu, records conservés.
func test_random_two_device_stories() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 24
	var bad := 0
	for story in 600:
		var dev := [_save(0, 0, 0), _save(0, 0, 0)]
		var st := [{"rev": "", "print": "", "seen": []}, {"rev": "", "print": "", "seen": []}]
		var cloud := {}
		var minted := 0  # pièces réellement gagnées ou achetées, tous appareils
		var bought := 0
		var best := 0
		for step in 30:
			var i := rng.randi() % 2
			var w: Dictionary = dev[i]["systems"]["wallet"]
			match rng.randi() % 5:
				0, 1:  # une partie
					var gain := rng.randi_range(1, 200)
					w["coins"] = int(w["coins"]) + gain
					w["earned"] = int(w["earned"]) + gain
					minted += gain
					dev[i]["core"]["games_played"] = int(dev[i]["core"]["games_played"]) + 1
					var s := rng.randi_range(1, 9999)
					best = maxi(best, s)
					dev[i]["core"]["best_score"] = maxi(int(dev[i]["core"]["best_score"]), s)
				2:  # une dépense
					var pay := mini(int(w["coins"]), rng.randi_range(1, 300))
					w["coins"] = int(w["coins"]) - pay
					w["spent"] = int(w["spent"]) + pay
				3:  # un achat
					if rng.randf() < 0.3:
						var c := IapCore.new(shop)
						c.from_dict(SaveMerge.section(dev[i], "iap"))
						c.apply(IapPurchase.make(&"fv_coins_s", "s%d-%d" % [story, step]))
						dev[i]["systems"]["iap"] = c.to_dict()
						w["coins"] = int(w["coins"]) + 1200
						w["earned"] = int(w["earned"]) + 1200
						minted += 1200
						bought += 1
				4:  # synchronisation
					cloud = _sync(dev, st, i, cloud, "v%d" % step, rng)
		# Réunion finale : les deux appareils se synchronisent sans perte.
		for i in [0, 1, 0, 1]:
			cloud = _sync(dev, st, i, cloud, "f%d%d" % [i, rng.randi()], null)
		for i in 2:
			var w: Dictionary = dev[i]["systems"]["wallet"]
			var ok: bool = int(w["earned"]) <= minted and SaveRecovery.wallet_consistent(w, 0) \
				and SaveMerge._list(SaveMerge.section(dev[i], "iap").get("credited")).size() == bought \
				and int(w["earned"]) >= bought * 1200 and int(dev[i]["core"]["best_score"]) == best
			if not ok:
				bad += 1
		if SaveMerge.fingerprint(dev[0]) != SaveMerge.fingerprint(dev[1]):
			bad += 1
	assert_eq(bad, 0, "histoires incohérentes")


func _sync(dev: Array, st: Array, i: int, cloud: Dictionary, rev: String, rng: RandomNumberGenerator) -> Dictionary:
	if not cloud.is_empty():
		var p := SaveMerge.plan(dev[i], cloud, st[i])
		if p == SaveMerge.Plan.NOTHING:
			_adopt(st, i, cloud)
			return cloud
		if p != SaveMerge.Plan.UPLOAD:
			var mine: bool = p == SaveMerge.Plan.CONFLICT and rng != null and rng.randf() < 0.5
			dev[i] = SaveMerge.combine(dev[i] if mine else cloud, cloud if mine else dev[i], shop)
			_adopt(st, i, cloud)
			if SaveMerge.fingerprint(dev[i]) == SaveMerge.fingerprint(cloud):
				return cloud
	elif SaveMerge.is_blank(dev[i]):
		return cloud
	st[i]["seen"] = SaveMerge.push_all(st[i]["seen"], [rev])
	var out := _online(dev[i], rev, st[i]["seen"])
	# Le plugin annonce toujours « envoyé », même quand l'envoi s'est perdu.
	st[i]["rev"] = rev
	st[i]["print"] = SaveMerge.fingerprint(dev[i])
	return cloud if rng != null and rng.randf() < 0.2 else out


func _adopt(st: Array, i: int, cloud: Dictionary) -> void:
	st[i] = {"rev": SaveMerge.section(cloud, "cloud")["rev"], "print": SaveMerge.fingerprint(cloud),
		"seen": SaveMerge.ancestors(st[i]["seen"], cloud)}
