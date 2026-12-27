extends GutTest
## V2-7 : réglages à distance. Liste blanche et limites, valeurs posées au
## lancement suivant, consentement, hors ligne, adaptateur Firebase.

const CACHE := "user://test_v27_remote.dat"
const SAVE := "user://test_v27_save.json"

var mock: MockRemote
var analytics: MemoryAnalytics
var ads: AdsConfig = load("res://data/ads.tres")
var _delay: float


## Imite le module Java FruitRemote.
class FakeNative extends Object:
	signal remote_fetched(ok: bool, json: String)
	var calls: Array = []

	func fetch(seconds: int) -> void:
		calls.append(seconds)

	func clear() -> void:
		calls.append("clear")


func before_each() -> void:
	SaveManager.erase_files(SAVE)
	SaveManager.use_path(SAVE)
	analytics = MemoryAnalytics.new()
	Analytics.use_backend(analytics)
	Analytics.consent_granted = false
	_delay = RemoteConfig.catalog.start_delay
	RemoteConfig.catalog.start_delay = 0.01
	RemoteConfig.cache_path = CACHE
	DirAccess.remove_absolute(CACHE)
	mock = MockRemote.new()
	RemoteConfig.use_provider(mock)


func after_each() -> void:
	RemoteConfig.core.reset()
	RemoteConfig.catalog.start_delay = _delay
	RemoteConfig.use_provider(RemoteProvider.new())
	DirAccess.remove_absolute(CACHE)
	RemoteConfig.cache_path = RemoteConfig.CACHE
	SaveManager.erase_files(SAVE)


func after_all() -> void:
	SaveManager.use_path(SaveManager.DEFAULT_SAVE_PATH)


func _consent(ok: bool = true) -> void:
	Analytics.set_consent(ok)
	await wait_seconds(0.2)
	if ok and mock.is_supported():
		await wait_until(func() -> bool: return not mock.fetches.is_empty(), 2.0)


# ---------------------------------------------------------------- Liste blanche

func test_every_entry_targets_a_real_value_inside_its_limits() -> void:
	var c := RemoteConfig.core
	assert_eq(c.keys().size(), RemoteConfig.catalog.params.size(), "aucune entrée invalide ni en double")
	var rx := RegEx.create_from_string("^[a-z][a-z0-9_]{2,39}$")
	for p in RemoteConfig.catalog.params:
		assert_not_null(rx.search(p.key), p.key)
		var d: Variant = c.default_of(p.key)
		if typeof(d) in [TYPE_INT, TYPE_FLOAT]:
			assert_eq(RemoteCore.sanitize(p, d, d), d, "%s : la valeur du jeu est permise" % p.key)
		elif typeof(d) == TYPE_STRING:
			assert_ne(p.prefix, "", "%s : texte limité à une adresse" % p.key)


## Cahier §7.2 : 3 parties ET 3 minutes, jamais avant la 5e partie.
func test_remote_can_space_ads_but_never_tighten_them() -> void:
	var c := RemoteConfig.core
	assert_eq(c.filter({"ads_games_between": "2", "ads_seconds_between": "179", "ads_lifetime_games": "4"}), {})
	assert_eq(c.filter({"ads_games_between": "3", "ads_seconds_between": "180", "ads_lifetime_games": "5"}).size(), 3)
	for p in RemoteConfig.catalog.params:
		if p.config == "ads" and p.max_value > 0.0:
			assert_eq(p.min_value, float(c.default_of(p.key)), "%s : jamais sous la valeur du jeu" % p.key)


## Classement et Défi équitables : mêmes règles de jeu pour tous.
func test_gameplay_rules_stay_out_of_reach() -> void:
	for p in RemoteConfig.catalog.params:
		assert_false(p.config in ["game_config", "fruits", "fever", "rush", "specials", "challenge", "orders",
			"juice", "seasons"], p.key)


func test_bad_values_are_ignored() -> void:
	var c := RemoteConfig.core
	var bad := {"coins_score_divisor": "0", "price_shake": "150.5", "price_swap": "gratuit", "xp_per_game": "nan",
		"level_up_coins": "inf", "price_grow": "", "shop_enabled": "peut-être", "inconnue": "1",
		"app_store_url": "https://exemple.com/app"}
	assert_eq(c.filter(bad), {})
	var good := c.filter({"coins_score_divisor": "120", "price_shake": 150.0, "shop_enabled": "FALSE",
		"app_store_url": "https://apps.apple.com/app/id1"})
	assert_eq(good.size(), 4)
	assert_eq(typeof(good["coins_score_divisor"]), TYPE_FLOAT)
	assert_eq(typeof(good["price_shake"]), TYPE_INT)
	assert_eq(good["shop_enabled"], false)


func test_apply_then_reset_restores_the_game_values() -> void:
	var c := RemoteConfig.core
	var shake := Wallet.powerups.powerups[0]
	var price := shake.price
	c.apply({"price_shake": "333", "ads_interstitial_enabled": "false"})
	assert_eq(shake.price, 333, "vu par la boutique de power-ups")
	assert_false(ads.interstitial_enabled)
	c.apply({"ads_games_between": "7"})
	assert_eq(shake.price, price, "clé retirée de la console : valeur du jeu")
	assert_true(ads.interstitial_enabled)
	assert_eq(AdsManager.policy.config.interstitial_min_games_between, 7)
	c.reset()
	assert_eq(ads.interstitial_min_games_between, 3)


# ---------------------------------------------------------------- Parcours

func test_values_wait_for_the_next_launch() -> void:
	await _consent()
	assert_eq(mock.fetches, [12 * 3600])
	mock.answer({"ads_games_between": "6", "ads_seconds_between": "5"})
	assert_eq(ads.interstitial_min_games_between, 3, "rien ne change pendant la session")
	assert_eq(analytics.last(&"remote_config"), {"result": "new", "count": 1, "rejected": 1})
	RemoteConfig.load_cache()
	assert_eq(ads.interstitial_min_games_between, 6, "posé au lancement suivant")
	mock.answer({"ads_games_between": "6"})
	assert_eq(analytics.last(&"remote_config")["result"], "same")
	mock.answer({})
	RemoteConfig.load_cache()
	assert_eq(ads.interstitial_min_games_between, 3, "console vidée : valeur du jeu")


func test_one_request_per_session_and_none_without_module() -> void:
	await _consent()
	await _consent()
	assert_eq(mock.fetches.size(), 1)
	var none := RemoteProvider.new()
	RemoteConfig.use_provider(none)
	watch_signals(none)
	await _consent()
	assert_signal_not_emitted(none, "fetched")


func test_offline_keeps_the_last_values() -> void:
	await _consent()
	mock.answer({"ads_games_between": "6"})
	mock.answer({}, false)
	RemoteConfig.load_cache()
	assert_eq(ads.interstitial_min_games_between, 6)


func test_refusal_means_no_request_and_forgets_everything() -> void:
	await _consent(false)
	assert_eq(mock.fetches.size(), 0)
	await _consent()
	mock.answer({"ads_games_between": "6"})
	assert_true(FileAccess.file_exists(CACHE))
	SaveManager.set_setting(&"analytics_on", false)
	assert_false(FileAccess.file_exists(CACHE), "effacé dès le refus")
	assert_eq(mock.clears, 1)
	mock.answer({"ads_games_between": "8"})
	assert_false(FileAccess.file_exists(CACHE), "réponse arrivée après le refus : ignorée")


func test_refusal_before_the_request_leaves() -> void:
	RemoteConfig.catalog.start_delay = 0.1
	Analytics.set_consent(true)
	Analytics.set_consent(false)
	await wait_seconds(0.25)
	assert_eq(mock.fetches.size(), 0)


func test_damaged_or_edited_cache_is_ignored() -> void:
	for text in ["", "n'importe quoi", "FV2 000\n{\"values\":{\"ads_games_between\":6}}"]:
		var f := FileAccess.open(CACHE, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		RemoteConfig.load_cache()
		assert_eq(ads.interstitial_min_games_between, 3, text)


func test_master_switch_turns_everything_off() -> void:
	await _consent()
	mock.answer({"ads_games_between": "6"})
	RemoteConfig.catalog.enabled = false
	RemoteConfig.load_cache()
	assert_eq(ads.interstitial_min_games_between, 3)
	RemoteConfig.catalog.enabled = true


## Lu avant les systèmes qui utilisent ces valeurs.
func test_autoload_runs_before_its_users() -> void:
	var names := get_tree().root.get_children().map(func(n: Node) -> String: return n.name)
	assert_gt(names.find("RemoteConfig"), names.find("Analytics"))
	for n in ["Wallet", "Progression", "DailyRewards", "Village", "IAP", "Social", "AdsManager"]:
		assert_lt(names.find("RemoteConfig"), names.find(n), n)


# ---------------------------------------------------------------- Firebase

func test_firebase_adapter_reads_the_native_answer() -> void:
	var state := FirebaseBoot.state
	var native := FakeNative.new()
	FirebaseRemote.override = native
	FirebaseBoot.core_override = native
	FirebaseBoot.state = FirebaseBoot.State.READY
	assert_true(FirebaseRemote.available())
	var p := FirebaseRemote.new()
	var got: Array = []
	p.fetched.connect(func(ok: bool, v: Dictionary) -> void: got.append([ok, v]))
	p.fetch(60)
	p.clear()
	assert_eq(native.calls, [60, "clear"])
	native.remote_fetched.emit(true, "{\"price_shake\":\"150\"}")
	native.remote_fetched.emit(true, "cassé")
	native.remote_fetched.emit(false, "{}")
	await wait_process_frames(2)
	assert_eq(got, [[true, {"price_shake": "150"}], [false, {}], [false, {}]])
	FirebaseRemote.override = null
	FirebaseBoot.reset()
	FirebaseBoot.state = state
	native.free()


func test_android_module_is_shipped_without_permission() -> void:
	var enabled: PackedStringArray = ProjectSettings.get_setting("editor_plugins/enabled")
	assert_true(enabled.has("res://addons/fruit_remote/plugin.cfg"))
	var zip := ZIPReader.new()
	assert_eq(zip.open("res://addons/fruit_remote/bin/FruitRemote.aar"), OK)
	var manifest := zip.read_file("AndroidManifest.xml").get_string_from_utf8()
	assert_true(zip.file_exists("classes.jar"))
	zip.close()
	assert_true(manifest.contains("org.godotengine.plugin.v2.FruitRemote"))
	assert_false(manifest.contains("uses-permission"))
	assert_eq(manifest, FileAccess.get_file_as_string("res://addons/fruit_remote/android/AndroidManifest.xml"),
		"AAR recompilé après la dernière modification du manifeste")


## Modèle à importer dans la console : mêmes clés, aucun changement de valeur.
func test_console_template_matches_the_whitelist() -> void:
	var t: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://docs/phase_v2/v2_7/remote_config_template.json"))
	var params: Dictionary = t["parameters"]
	var keys := params.keys()
	var mine := RemoteConfig.core.keys()
	keys.sort()
	mine.sort()
	assert_eq(keys, mine)
	for k in params:
		assert_eq(params[k]["defaultValue"], {"useInAppDefault": true}, k)
