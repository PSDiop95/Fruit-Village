extends GutTest
## V2-3 : adaptateurs Google et Apple de bout en bout, face à de faux plugins
## enregistrés sous le nom des vrais singletons (mêmes méthodes, signaux et
## dictionnaires que godot-google-play-billing 3.3.0 et godot_ios_plugin_iap 0.4.0).

const SAVE := "user://test_iap_stores_save.json"
const JSON_TX := '{"originalTransactionId":"%s"}'


class FakePlay extends Object:
	signal connected
	signal disconnected
	signal connect_error(code: int, message: String)
	signal query_product_details_response(r: Dictionary)
	signal query_purchases_response(r: Dictionary)
	signal on_purchase_updated(r: Dictionary)
	var ready := false
	var purchases: Array = []
	var log: Array[String] = []
	var code := 0

	func initPlugin() -> void: log.append("init")
	func isReady() -> bool: return ready
	func startConnection() -> void:
		ready = true
		connected.emit()
	func queryProductDetails(ids: PackedStringArray, type: String) -> void:
		var l := []
		for id in ids:
			l.append({"product_id": id, "one_time_purchase_offer_details_list": [{"formatted_price": "1 €"}]})
		query_product_details_response.emit({"response_code": 0, "product_details": l, "type": type})
	func queryPurchases(_type: String, _s: bool) -> void:
		query_purchases_response.emit({"response_code": 0, "purchases": purchases})
	func purchase(id: String, _o: String, _f: String, _p: bool) -> Dictionary:
		log.append("purchase:" + id)
		return {"response_code": code}
	func consumePurchase(token: String) -> void:
		log.append("consume:" + token)
		purchases.clear()
	func acknowledgePurchase(token: String) -> void: log.append("ack:" + token)


class FakeApple extends Object:
	signal response(name: String, data: Dictionary)
	var log: Array[String] = []
	var entitlements: Array = []
	var sync_ok := true

	func request(name: String, data: Dictionary) -> int:
		log.append(name)
		match name:
			"products":
				var l := []
				for id in data["productIDs"]:
					l.append({"id": id, "displayPrice": "1 €"})
				response.emit("products", {"result": "success", "products": l})
			"transactionCurrentEntitlements":
				response.emit(name, {"result": "success", "transactions": entitlements})
			"appStoreSync":
				response.emit(name, {"result": "success" if sync_ok else "error"})
		return 0


var fake: Object
var fake_name: String


func before_each() -> void:
	SaveManager.erase_files(SAVE)
	SaveManager.use_path(SAVE)


func after_each() -> void:
	IAP.use_provider(MockIap.new(), false)
	await wait_process_frames(2)
	Engine.unregister_singleton(fake_name)
	fake.free()
	SaveManager.erase_files(SAVE)


func after_all() -> void:
	SaveManager.use_path(SaveManager.DEFAULT_SAVE_PATH)


func _install(f: Object, singleton: String, p: IapProvider) -> void:
	fake = f
	fake_name = singleton
	Engine.register_singleton(singleton, f)
	IAP.use_provider(p)
	await wait_process_frames(3)


func _bought(id: String, token: String, state: int = 1, acknowledged: bool = false) -> Dictionary:
	return {"purchase_token": token, "purchase_state": state, "is_acknowledged": acknowledged,
		"quantity": 1, "product_ids": [id]}


func test_google_full_cycle() -> void:
	var f := FakePlay.new()
	await _install(f, GoogleBillingIap.SINGLETON, GoogleBillingIap.new())
	assert_true(IAP.store_ready)
	assert_eq(IAP.price_of(&"fv_no_ads"), "1 €")
	var start := Wallet.coins()
	assert_true(IAP.buy(&"fv_coins_s"))
	f.on_purchase_updated.emit({"response_code": 0, "purchases": [_bought("fv_coins_s", "A")]})
	assert_eq(Wallet.coins(), start + IAP.config.get_def(&"fv_coins_s").coins)
	assert_has(f.log, "consume:A")
	assert_true(IAP.buy(&"fv_no_ads"))
	f.on_purchase_updated.emit({"response_code": 0, "purchases": [_bought("fv_no_ads", "B")]})
	assert_has(f.log, "ack:B", "sans accusé de réception, Google rembourse sous 3 jours")
	assert_does_not_have(f.log, "consume:B")
	assert_true(IAP.has_no_ads())


func test_google_pending_then_validated_outside_the_game() -> void:
	var f := FakePlay.new()
	await _install(f, GoogleBillingIap.SINGLETON, GoogleBillingIap.new())
	watch_signals(IAP)
	IAP.buy(&"fv_no_ads")
	f.on_purchase_updated.emit({"response_code": 0, "purchases": [_bought("fv_no_ads", "P", 2)]})
	assert_signal_emitted_with_parameters(IAP, "purchase_finished", [&"fv_no_ads", &"pending"])
	assert_false(IAP.has_no_ads())
	assert_does_not_have(f.log, "ack:P")
	f.purchases = [_bought("fv_no_ads", "P", 1)]
	IAP._sync()
	assert_true(IAP.has_no_ads())
	assert_has(f.log, "ack:P")


func test_google_cancel_and_already_owned() -> void:
	var f := FakePlay.new()
	await _install(f, GoogleBillingIap.SINGLETON, GoogleBillingIap.new())
	watch_signals(IAP)
	IAP.buy(&"fv_coins_s")
	f.on_purchase_updated.emit({"response_code": 1})
	assert_signal_emitted_with_parameters(IAP, "purchase_finished", [&"fv_coins_s", &"cancelled"])
	# Payé puis coupure : Google répond « déjà possédé », la relecture livre.
	var start := Wallet.coins()
	f.purchases = [_bought("fv_coins_s", "L")]
	f.code = 7
	IAP.buy(&"fv_coins_s")
	assert_eq(Wallet.coins(), start + IAP.config.get_def(&"fv_coins_s").coins)
	assert_has(f.log, "consume:L")
	assert_eq(IAP.buying, &"")


func test_apple_full_cycle() -> void:
	var f := FakeApple.new()
	await _install(f, StoreKitIap.SINGLETON, StoreKitIap.new())
	assert_has(f.log, "startUpdateTask")
	assert_lte(f.log.count("products"), 2, "pas de requêtes en boucle")
	assert_true(IAP.store_ready)
	var start := Wallet.coins()
	assert_true(IAP.buy(&"fv_starter"))
	var d := {"result": "success", "productID": "fv_starter", "purchasedQuantity": "1", "json": JSON_TX % "77"}
	f.response.emit("purchase", d)
	f.response.emit("purchase", d)
	await wait_process_frames(2)
	assert_eq(Wallet.coins(), start + IAP.config.get_def(&"fv_starter").coins, "une seule livraison")
	assert_true(IAP.is_owned(&"fv_starter"))
	IAP.buy(&"fv_no_ads")
	watch_signals(IAP)
	f.response.emit("purchase", {"result": "userCancelled", "productID": "fv_no_ads"})
	await wait_process_frames(2)
	assert_signal_emitted_with_parameters(IAP, "purchase_finished", [&"fv_no_ads", &"cancelled"])


func test_apple_restore() -> void:
	var f := FakeApple.new()
	await _install(f, StoreKitIap.SINGLETON, StoreKitIap.new())
	f.entitlements = [{"productID": "fv_no_ads", "json": JSON_TX % "88"}]
	watch_signals(IAP)
	assert_true(IAP.restore())
	await wait_process_frames(4)
	assert_has(f.log, "appStoreSync")
	assert_signal_emitted_with_parameters(IAP, "restored", [true, 1])
	assert_true(IAP.has_no_ads())
	f.sync_ok = false
	IAP.restore()
	await wait_process_frames(4)
	assert_true(IAP.has_no_ads(), "store injoignable : droit gardé")
