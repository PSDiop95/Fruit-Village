extends GutTest
## V2-5, logique pure : calendrier des saisons, récolte, bâtiments souvenirs,
## sauvegarde et fusion de sauvegardes.

const CONFIG := preload("res://data/seasons.tres")


func _core() -> SeasonCore:
	return SeasonCore.new(CONFIG)


func _day(d: String) -> int:
	return SeasonCore.day_number(d)


func _id_on(date: String) -> StringName:
	var s := _core().active(_day(date))
	return s.id if s else &""


# ---------------------------------------------------------------- Calendrier

func test_day_number_matches_the_shared_clock() -> void:
	assert_eq(_day("1970-01-01"), 0)
	assert_eq(_day("2027-05-16"), floori(Time.get_unix_time_from_datetime_string("2027-05-16T12:00:00") / 86400.0))
	for bad in ["", "2027-05", "abc", "2027-13-01", "2027-01-40", "x-y-z"]:
		assert_eq(_day(bad), -1, bad)


func test_season_bounds_are_inclusive() -> void:
	assert_eq(_id_on("2027-05-06"), &"")
	assert_eq(_id_on("2027-05-07"), &"tabaski")
	assert_eq(_id_on("2027-05-20"), &"tabaski")
	assert_eq(_id_on("2027-05-21"), &"")
	var def := CONFIG.get_def(&"tabaski")
	assert_eq(SeasonCore.days_left(def, _day("2027-05-20")), 1, "dernier jour")
	assert_eq(SeasonCore.days_left(def, _day("2027-05-07")), 14)
	assert_eq(SeasonCore.days_left(def, _day("2027-05-21")), 0)


## Dates estimées (la lune décide) : la fenêtre couvre un jour d'écart.
func test_lunar_feasts_fall_inside_their_window() -> void:
	for d in ["2027-05-16", "2028-05-05", "2029-04-24", "2030-04-13", "2031-04-02"]:
		var day := _day(d)
		for shift in [-1, 0, 1, 2]:
			var s := _core().active(day + shift)
			assert_true(s != null and s.id == &"tabaski", "Tabaski %s %+d" % [d, shift])
		# 18 Safar : 67 ou 68 jours après la Tabaski.
		for shift in [66, 67, 68, 69]:
			var s := _core().active(day + shift)
			assert_true(s != null and s.id == &"magal", "Magal %s +%d" % [d, shift])


func test_mango_season_returns_every_year_and_yields_to_magal() -> void:
	for y in [2026, 2027, 2035]:
		assert_eq(_id_on("%d-06-05" % y), &"mangues", str(y))
		assert_eq(_id_on("%d-08-01" % y), &"", str(y))
	assert_eq(_id_on("2027-07-13"), &"mangues")
	assert_eq(_id_on("2027-07-18"), &"magal")
	assert_eq(_id_on("2027-07-26"), &"mangues")


func test_edition_changes_every_year() -> void:
	var def := CONFIG.get_def(&"mangues")
	assert_eq(SeasonCore.edition(def, _day("2027-06-02")), SeasonCore.edition(def, _day("2027-06-30")))
	assert_ne(SeasonCore.edition(def, _day("2027-06-02")), SeasonCore.edition(def, _day("2028-06-02")))


# ---------------------------------------------------------------- Données

func test_data_is_consistent() -> void:
	var joker: FruitDef = (load("res://data/specials.tres") as SpecialsConfig).joker_def
	for s in CONFIG.seasons:
		assert_not_null(s.icon, String(s.id))
		assert_gt(s.costs.size(), 0)
		for c in s.costs:
			assert_gt(c, 0)
		assert_eq(s.fruit.radius, joker.radius, "%s : même taille que la carambole" % s.id)
		assert_not_null(FruitModels.get_model(s.fruit.id), "modèle %s" % s.fruit.id)
		assert_true(s.windows.size() > 0 or s.yearly != "", "dates %s" % s.id)
		for w in s.windows:
			var a := _day(w.get_slice(":", 0))
			var b := _day(w.get_slice(":", 1))
			assert_between(b - a, 7, 21, w)
		for lv in s.max_level():
			assert_not_null(SeasonModels.mesh("%s_%d" % [s.id, lv + 1]), "bâtiment %s %d" % [s.id, lv + 1])
		assert_not_null(SeasonModels.mesh("prop_%s" % s.id))
		for field in ["NAME", "DESC", "FRUIT", "BUILDING"]:
			var k := String(Loc.data_key("SEASON", s.id, field))
			for lang in ["fr", "en"]:
				var tr_obj := TranslationServer.get_translation_object(lang)
				assert_ne(String(tr_obj.get_message(k)), "", "%s %s" % [lang, k])


# ---------------------------------------------------------------- Récolte

func test_harvest_builds_level_by_level_and_never_goes_negative() -> void:
	var c := _core()
	var def := CONFIG.get_def(&"tabaski")
	assert_false(c.can_build(def))
	c.add(def, def.costs[0] - 1)
	assert_false(c.build(def))
	c.add(def, 1)
	assert_true(c.build(def))
	assert_eq(c.level(def.id), 1)
	assert_eq(c.available(def), 0)
	assert_false(c.build(def))
	c.add(def, 1000)
	while c.can_build(def):
		c.build(def)
	assert_true(c.is_max(def))
	assert_eq(c.next_cost(def), -1)
	assert_eq(c.level(&"magal"), 0, "les saisons sont indépendantes")


func test_save_roundtrip_and_sanitize() -> void:
	var c := _core()
	var def := CONFIG.get_def(&"magal")
	c.add(def, 5)
	c.build(def)
	c.seen = "magal:1"
	var json: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	var d := _core()
	d.from_dict(json)
	assert_eq(d.to_dict(), c.to_dict())
	d.from_dict({"earned": {"magal": -4, "futur": 7, "tabaski": "x"}, "levels": {"magal": 99, "futur": 2}, "seen": 3})
	assert_eq(d.level(&"magal"), def.max_level(), "niveau borné")
	assert_eq(d.to_dict()["earned"], {"futur": 7}, "saison inconnue gardée, valeurs abîmées écartées")
	assert_eq(d.to_dict()["levels"]["futur"], 2)
	assert_eq(d.available(def), 0)
	d.from_dict({"earned": [], "levels": 4})
	assert_eq(d.earned, {})


## Deux téléphones : on garde le meilleur des deux, sans fabriquer de fruits.
func test_cloud_merge_keeps_the_best_without_creating_fruits() -> void:
	var def := CONFIG.get_def(&"tabaski")
	var a := _core()
	a.add(def, 3)
	a.build(def)
	var b := _core()
	b.add(def, 3)
	var out := SaveMerge.combine({"systems": {"seasons": a.to_dict()}}, {"systems": {"seasons": b.to_dict()}}, IapConfig.new())
	var m := _core()
	m.from_dict(out["systems"]["seasons"])
	assert_eq(m.level(def.id), 1)
	assert_eq(m.available(def), 0, "3 récoltés, 3 dépensés")


func test_fingerprint_unchanged_for_saves_without_season() -> void:
	var p := {"core": {"games_played": 3}, "systems": {"wallet": {"coins": 5}}}
	var before := SaveMerge.fingerprint(p)
	p["systems"]["seasons"] = _core().to_dict()
	assert_eq(SaveMerge.fingerprint(p), before, "section vide : même empreinte")
	p["systems"]["seasons"]["earned"] = {"magal": 1}
	assert_ne(SaveMerge.fingerprint(p), before, "un fruit de saison est une progression")
