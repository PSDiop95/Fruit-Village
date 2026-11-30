extends SceneTree
## Simulation économique V2-1 (headless, outil d'analyse — aucun code de jeu).
## Reprend tools/sim_economy.gd (vraies règles WalletCore, MissionsCore,
## DailyRewardsCore, ProgressionCore + data/*.tres) et AJOUTE, sous forme de
## paramètres de scénario (valeurs PROPOSÉES, non appliquées dans data/) :
## Défi du jour, Commandes du marché, 30 succès.
##
## Usage : Godot --headless --path . -s tools/sim_economy_v21.gd -- [joueurs] [jours] [dossier]
## Sorties : <dossier>/v21_summary.csv, <dossier>/v21_daily.csv
##
## Hypothèses (voir docs/phase_v2/v2_1/05_ECONOMY_BALANCING.md) :
## - joueurs « survivants » : assiduité constante sur toute la durée (borne haute de l'inflation) ;
## - une partie de Défi ou de Commande REMPLACE une partie classique (temps de jeu constant) ;
## - comportements : « depensier » (veut un power-up 90 % des parties) et « modere » (35 %).

const PROFILES := {
	"occasionnel": {"share": 0.5, "p_active": 0.55, "games": [1, 4], "score_k": 0.75, "spread": 0.45,
		"p_challenge": 0.5, "orders": [0, 1]},
	"regulier": {"share": 0.35, "p_active": 0.85, "games": [3, 7], "score_k": 1.0, "spread": 0.40,
		"p_challenge": 0.75, "orders": [1, 2]},
	"accro": {"share": 0.15, "p_active": 0.97, "games": [8, 16], "score_k": 1.3, "spread": 0.35,
		"p_challenge": 0.9, "orders": [2, 3]},
}
const BEHAVIORS := {"depensier": 0.9, "modere": 0.35}
const SCORE_NOVICE := 2200.0
const SCORE_SKILLED := 4500.0
const LEARN_GAMES := 40.0
const POINTS_PER_MERGE := 21.0
const ORDER_COUNT := 20

## Scénarios. v1 = référence actuelle ; v21 = proposition 05 §2-4 ; v21_ajuste = garde-fous.
const SCENARIOS := {
	"v1": {"v21": false},
	"v21": {"v21": true, "challenge_level": 3, "orders_level": 2,
		"ch_base": 30, "ch_tiers": [[3000, 20], [5000, 30]],
		"star_coins": [10, 15, 20, 25], "ach_mult": 1.0, "ch_score_coins": true},
	"v21_ajuste": {"v21": true, "challenge_level": 3, "orders_level": 2,
		"ch_base": 20, "ch_tiers": [[3000, 15], [5000, 20]],
		"star_coins": [10, 15, 20, 25], "ach_mult": 1.0, "ch_score_coins": true},
}

## 30 succès : [id, stat, seuil, récompense]. stat = clé de Player.st.
const ACHIEVEMENTS := [
	["merge_1", "merges", 1, 20], ["merge_1000", "merges", 1000, 40], ["merge_10000", "merges", 10000, 80],
	["combo_4", "best_combo", 4, 40], ["combo_6", "best_combo", 6, 80],
	["score_2500", "best_score", 2500, 20], ["score_5000", "best_score", 5000, 40],
	["score_8000", "best_score", 8000, 80], ["score_12000", "best_score", 12000, 150],
	["score_total_1m", "total_score", 1000000, 80],
	["reach_mango", "best_rank", 6, 20], ["reach_pineapple", "best_rank", 8, 40],
	["reach_coconut", "best_rank", 9, 80], ["baobab_1", "baobabs", 1, 150], ["level_10", "level", 10, 40],
	["challenge_1", "challenges", 1, 20], ["challenge_7", "challenges", 7, 40],
	["challenge_30", "challenges", 30, 80], ["challenge_5000", "challenge_best", 5000, 40],
	["order_1", "orders_done", 1, 20], ["order_10", "orders_done", 10, 40],
	["stars_30", "stars", 30, 80], ["orders_all", "orders_done", 20, 150],
	["album_6", "album", 6, 20], ["album_11", "album", 11, 80], ["stamps_10", "stamps", 10, 40],
	["games_50", "games", 50, 20], ["games_500", "games", 500, 80],
	["streak_7", "best_streak", 7, 40], ["streak_30", "best_streak", 30, 150],
]

var economy: EconomyConfig = load("res://data/economy.tres")
var powerups: PowerupsConfig = load("res://data/powerups.tres")
var missions_cfg: MissionsConfig = load("res://data/missions.tres")
var daily_cfg: DailyRewardsConfig = load("res://data/daily_rewards.tres")
var levels_cfg: LevelsConfig = load("res://data/levels.tres")
var rng := RandomNumberGenerator.new()
var sc: Dictionary
var want_pu: float = 0.9
var days: int = 90


class Player:
	var profile: String
	var wallet: WalletCore
	var prog: ProgressionCore
	var missions: MissionsCore
	var daily: DailyRewardsCore
	var games: int = 0
	var stars: PackedInt32Array = PackedInt32Array()  # étoiles max par commande
	var unlocked: Dictionary = {}  # succès débloqués
	var st: Dictionary = {}
	var streak: int = 0
	var reach_day: Dictionary = {}  # niveau -> jour atteint


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 1000
	days = int(args[1]) if args.size() > 1 else 90
	var out := args[2] if args.size() > 2 else "res://docs/economy"
	var summary := PackedStringArray(["scenario,comportement,profil,fenetre,parties_par_powerup_achete,"
		+ "parties_par_powerup,pieces_par_jour_actif,dont_parties,dont_missions,dont_connexion,dont_niveaux,"
		+ "dont_defi,dont_commandes,dont_succes,depense_par_jour_actif,solde_median_fin,solde_p90_fin,"
		+ "solde_moyen_fin,niveau_moyen_fin"])
	var daily_csv := PackedStringArray(["scenario,comportement,profil,jour,solde_moyen,solde_median,solde_p90,"
		+ "niveau_moyen,parties_par_powerup_achete"])
	var levels_csv := PackedStringArray(["profil,niveau,jour_median,jour_p90,part_atteinte_pct"])
	for sname in SCENARIOS:
		sc = SCENARIOS[sname]
		for bname in BEHAVIORS:
			want_pu = BEHAVIORS[bname]
			var res := _run(n)
			for prof in PROFILES:
				for w in [[1, 7], [8, 30], [31, 90], [1, 30], [1, 90]]:
					if w[1] > days:
						continue
					summary.append(_window_row(sname, bname, prof, w, res))
				for d in days:
					var s: Dictionary = res["stats"][prof][d]
					var bals: Array = s["bals"]
					daily_csv.append("%s,%s,%s,%d,%.1f,%d,%d,%.2f,%.2f" % [sname, bname, prof, d + 1,
						_mean(bals), _pct(bals, 0.5), _pct(bals, 0.9), float(s["level_sum"]) / maxf(s["players"], 1),
						float(s["games"]) / maxf(s["pu_bought"], 1)])
			if sname == "v1" and bname == "depensier":
				for prof in PROFILES:
					for lv in [2, 3, 4, 5]:
						var ds: Array = res["reach"][prof][lv]
						levels_csv.append("%s,%d,%d,%d,%.0f" % [prof, lv, _pct(ds, 0.5), _pct(ds, 0.9),
							100.0 * ds.size() / maxf(res["count"][prof], 1)])
	DirAccess.make_dir_recursive_absolute(out)
	for pair in [["v21_summary.csv", summary], ["v21_daily.csv", daily_csv], ["v21_levels.csv", levels_csv]]:
		var f := FileAccess.open(out.path_join(pair[0]), FileAccess.WRITE)
		f.store_string("\n".join(pair[1]) + "\n")
		f.close()
	print("\n".join(summary))
	print("\n".join(levels_csv))
	quit()


func _run(n: int) -> Dictionary:
	rng.seed = 20261128
	var players: Array[Player] = []
	var count := {}
	for name in PROFILES:
		count[name] = int(round(n * PROFILES[name]["share"]))
		for i in count[name]:
			players.append(_new_player(name, players.size()))
	var stats := {}
	for name in PROFILES:
		stats[name] = []
		for d in days:
			stats[name].append({"players": 0, "active": 0, "games": 0, "earn_game": 0, "earn_missions": 0,
				"earn_daily": 0, "earn_level": 0, "earn_challenge": 0, "earn_orders": 0, "earn_ach": 0,
				"spent": 0, "pu_used": 0, "pu_bought": 0, "bals": [], "level_sum": 0})
	for d in days:
		for p in players:
			var s: Dictionary = stats[p.profile][d]
			s["players"] += 1
			_play_day(p, d, s)
			s["bals"].append(p.wallet.coins)
			s["level_sum"] += p.prog.level
	var reach := {}
	for name in PROFILES:
		reach[name] = {2: [], 3: [], 4: [], 5: []}
	for p in players:
		for lv in [2, 3, 4, 5]:
			if p.reach_day.has(lv):
				reach[p.profile][lv].append(p.reach_day[lv])
	return {"stats": stats, "reach": reach, "count": count}


func _new_player(profile: String, idx: int) -> Player:
	var p := Player.new()
	p.profile = profile
	p.wallet = WalletCore.new(economy.max_balance)
	p.wallet.earn(economy.starting_coins)
	p.prog = ProgressionCore.new(levels_cfg)
	p.missions = MissionsCore.new(missions_cfg, idx * 7919)
	p.daily = DailyRewardsCore.new(daily_cfg)
	p.stars.resize(ORDER_COUNT)
	for k in ["merges", "best_combo", "best_score", "total_score", "best_rank", "baobabs", "challenges",
			"challenge_best", "orders_done", "stars", "album", "stamps", "games", "best_streak"]:
		p.st[k] = 0
	return p


func _play_day(p: Player, d: int, s: Dictionary) -> void:
	var prof: Dictionary = PROFILES[p.profile]
	var day := 20000 + d
	if rng.randf() > prof["p_active"]:
		p.streak = 0
		return
	p.streak += 1
	p.st["best_streak"] = maxi(p.st["best_streak"], p.streak)
	s["active"] += 1
	_claim_daily(p, day, s)
	var n: int = rng.randi_range(prof["games"][0], prof["games"][1])
	var plan: Array[String] = []
	for i in n:
		plan.append("classic")
	if sc["v21"]:
		var slot := 0
		if p.prog.level >= sc["challenge_level"] and rng.randf() < prof["p_challenge"] and slot < n:
			plan[slot] = "challenge"
			slot += 1
		if p.prog.level >= sc["orders_level"]:
			var k: int = rng.randi_range(prof["orders"][0], prof["orders"][1])
			for i in k:
				if slot < n and _next_order(p) >= 0:
					plan[slot] = "order"
					slot += 1
	for mode in plan:
		_play_game(p, day, d, s, mode)
		_claim_missions(p, day, s)
		_check_achievements(p, s)
	_claim_daily(p, day, s)


func _claim_daily(p: Player, day: int, s: Dictionary) -> void:
	if not p.prog.is_unlocked(ProgressionCore.DAILY):
		return
	var r := p.daily.claim(day, true)
	if r == null:
		return
	s["earn_daily"] += p.wallet.earn(r.coins)
	if r.powerup != &"":
		p.wallet.add_stock(r.powerup, r.powerup_count)


func _claim_missions(p: Player, day: int, s: Dictionary) -> void:
	if not p.prog.is_unlocked(ProgressionCore.MISSIONS):
		return
	p.missions.refresh(day, p.prog.level)
	for i in p.missions.active.size():
		var c := p.missions.claim(i)
		if c > 0:
			s["earn_missions"] += p.wallet.earn(c)


## Prochaine commande non terminée (≥ 1 étoile) ou à améliorer ; -1 si tout est à 3 étoiles.
func _next_order(p: Player) -> int:
	for i in ORDER_COUNT:
		if p.stars[i] == 0:
			return i
	for i in ORDER_COUNT:
		if p.stars[i] < 3:
			return i
	return -1


func _play_game(p: Player, day: int, d: int, s: Dictionary, mode: String) -> void:
	var prof: Dictionary = PROFILES[p.profile]
	var learn := 1.0 - exp(-p.games / LEARN_GAMES)
	var median: float = lerpf(SCORE_NOVICE, SCORE_SKILLED, learn) * prof["score_k"]
	var score: int = int(maxf(median * exp(rng.randfn(0.0, prof["spread"])), 50.0))
	var used := false
	if mode != "challenge":  # Défi : aucun power-up
		used = _maybe_use_powerup(p, s)
	if used:
		score = int(score * 1.08)
	p.games += 1
	s["games"] += 1
	var merges := int(score / POINTS_PER_MERGE)
	var combos := rng.randi_range(1, 3) + int(score / 1500)
	var max_rank := clampi(int(log(maxf(score, 1.0) / 20.0) / log(2.0)) + rng.randi_range(-1, 1), 3, 10)
	# Stats de succès
	p.st["games"] += 1
	p.st["merges"] += merges
	p.st["total_score"] += score
	p.st["best_score"] = maxi(p.st["best_score"], score)
	p.st["best_rank"] = maxi(p.st["best_rank"], max_rank)
	p.st["album"] = maxi(p.st["album"], max_rank + 1)
	p.st["best_combo"] = maxi(p.st["best_combo"], clampi(2 + int(score / 3000.0) + rng.randi_range(0, 2), 2, 8))
	if max_rank >= 10 and rng.randf() < 0.05:
		p.st["baobabs"] += 1
	if p.prog.is_unlocked(ProgressionCore.MISSIONS):
		p.missions.refresh(day, p.prog.level)
		p.missions.on_event(MissionDef.Kind.GAMES)
		p.missions.on_event(MissionDef.Kind.SCORE_SINGLE, score)
		p.missions.on_event(MissionDef.Kind.MERGES, merges)
		p.missions.on_event(MissionDef.Kind.COMBOS, combos)
		for r in range(5, max_rank + 1):
			p.missions.on_event(MissionDef.Kind.CREATE_RANK, mini(1 << (max_rank - r), 8), r)
		if used:
			p.missions.on_event(MissionDef.Kind.POWERUPS)
	match mode:
		"classic":
			s["earn_game"] += p.wallet.earn(economy.coins_for_score(score))
		"challenge":
			if sc["ch_score_coins"]:
				s["earn_game"] += p.wallet.earn(economy.coins_for_score(score))
			var bonus: int = sc["ch_base"]
			for t in sc["ch_tiers"]:
				if score >= t[0]:
					bonus += t[1]
			s["earn_challenge"] += p.wallet.earn(bonus)
			p.st["challenges"] += 1
			p.st["challenge_best"] = maxi(p.st["challenge_best"], score)
		"order":
			s["earn_orders"] += _play_order(p, learn, used)
	var before := p.prog.level
	for lv in p.prog.add_xp(levels_cfg.xp_for_game(score, merges)):
		p.reach_day[lv] = d + 1
		s["earn_level"] += p.wallet.earn(levels_cfg.level_up_coins)
		if ProgressionCore.POWERUPS in p.prog.unlocks_at(lv):
			for pd in powerups.powerups:
				p.wallet.add_stock(pd.id, pd.unlock_gift)
	if p.prog.level != before:
		p.missions.refresh(day, p.prog.level)


## Tentative de commande : étoiles obtenues, récompense sur les étoiles NOUVELLES seulement.
func _play_order(p: Player, learn: float, used: bool) -> int:
	var i := _next_order(p)
	if i < 0:
		return 0
	var p_ok := clampf(0.85 - 0.03 * i + 0.25 * learn + (0.05 if used else 0.0), 0.15, 0.97)
	var got := 0
	if rng.randf() < p_ok:
		got = 1
		if rng.randf() < 0.55 + 0.2 * learn:
			got = 2
			if rng.randf() < 0.15 + 0.35 * learn:
				got = 3
	var prev := p.stars[i]
	if got <= prev:
		return 0
	if prev == 0:
		p.st["orders_done"] += 1
	if got == 3:
		p.st["stamps"] += 1
	p.st["stars"] += got - prev
	p.stars[i] = got
	var per: int = sc["star_coins"][mini(i / 5, 3)]
	return p.wallet.earn(per * (got - prev))


func _check_achievements(p: Player, s: Dictionary) -> void:
	if not sc["v21"]:
		return
	p.st["level"] = p.prog.level
	for a in ACHIEVEMENTS:
		if p.unlocked.has(a[0]):
			continue
		if int(p.st.get(a[1], 0)) >= int(a[2]):
			p.unlocked[a[0]] = true  # marqué AVANT le versement : jamais deux fois
			s["earn_ach"] += p.wallet.earn(int(round(a[3] * sc["ach_mult"])))


func _maybe_use_powerup(p: Player, s: Dictionary) -> bool:
	if not p.prog.is_unlocked(ProgressionCore.POWERUPS) or rng.randf() > want_pu:
		return false
	var ids := powerups.ids()
	ids.shuffle()
	for id in ids:
		if p.wallet.use_stock(id):
			s["pu_used"] += 1
			return true
	var by_price := powerups.powerups.duplicate()
	by_price.sort_custom(func(a: PowerupDef, b: PowerupDef) -> bool: return a.price < b.price)
	for pd: PowerupDef in by_price:
		if p.wallet.buy(pd.id, pd.price):
			s["spent"] += pd.price
			p.wallet.use_stock(pd.id)
			s["pu_used"] += 1
			s["pu_bought"] += 1
			return true
	return false


func _window_row(sname: String, bname: String, prof: String, w: Array, res: Dictionary) -> String:
	var t := {}
	for k in ["active", "games", "earn_game", "earn_missions", "earn_daily", "earn_level", "earn_challenge",
			"earn_orders", "earn_ach", "spent", "pu_used", "pu_bought"]:
		t[k] = 0
	for d in range(w[0] - 1, w[1]):
		var s: Dictionary = res["stats"][prof][d]
		for k in t:
			t[k] += s[k]
	var act := maxf(t["active"], 1)
	var earned: int = t["earn_game"] + t["earn_missions"] + t["earn_daily"] + t["earn_level"] \
		+ t["earn_challenge"] + t["earn_orders"] + t["earn_ach"]
	var last: Dictionary = res["stats"][prof][w[1] - 1]
	return "%s,%s,%s,J%d-J%d,%.2f,%.2f,%.1f,%.1f,%.1f,%.1f,%.1f,%.1f,%.1f,%.1f,%.1f,%d,%d,%.1f,%.1f" % [
		sname, bname, prof, w[0], w[1], float(t["games"]) / maxf(t["pu_bought"], 1),
		float(t["games"]) / maxf(t["pu_used"], 1), earned / act, t["earn_game"] / act,
		t["earn_missions"] / act, t["earn_daily"] / act, t["earn_level"] / act, t["earn_challenge"] / act,
		t["earn_orders"] / act, t["earn_ach"] / act, t["spent"] / act, _pct(last["bals"], 0.5),
		_pct(last["bals"], 0.9), _mean(last["bals"]), float(last["level_sum"]) / maxf(last["players"], 1)]


func _mean(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var s := 0.0
	for v in a:
		s += v
	return s / a.size()


func _pct(a: Array, q: float) -> int:
	if a.is_empty():
		return 0
	var b := a.duplicate()
	b.sort()
	return int(b[clampi(int(q * (b.size() - 1)), 0, b.size() - 1)])
