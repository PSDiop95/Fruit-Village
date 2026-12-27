extends GutTest
## V2-3 : achats intégrés. Règles pures, façade IAP avec store simulé,
## lecture des réponses Google et Apple, pubs, boutique.

const SAVE := "user://test_iap_save.json"
const NO_ADS := &"fv_no_ads"
const STARTER := &"fv_starter"
const COINS := &"fv_coins_s"

var m: MockIap


func before_each() -> void:
	SaveManager.erase_files(SAVE)
	SaveManager.use_path(SAVE)
	var ads := MockAds.new()
	ads.manual = true
	ads.interactive = false
	AdsManager.use_provider(ads)
	m = MockIap.new()
	m.manual = true
	IAP.use_provider(m)
	await wait_process_frames(3)


func after_each() -> void:
	SaveManager.erase_files(SAVE)


func after_all() -> void:
	SaveManager.use_path(SaveManager.DEFAULT_SAVE_PATH)
	IAP.use_provider(MockIap.new(), false)


func _core() -> IapCore:
	return IapCore.new(IAP.config)


func _buy(id: StringName, o: MockIap.Outcome = MockIap.Outcome.SUCCESS) -> IapPurchase:
	assert_true(IAP.buy(id), "achat lancé : %s" % id)
	return m.answer(o)


# ---------------------------------------------------------------- Données

func test_catalog_is_valid() -> void:
	var seen := {}
	for p in IAP.config.products:
		assert_false(seen.has(p.id), "identifiant unique")
		seen[p.id] = true
		assert_not_null(p.icon)
		assert_true(p.coins > 0 or p.no_ads)
		assert_false(p.consumable and (p.no_ads or p.basket_skin != &""), "un droit durable n'est pas consommable")
		assert_ne(Loc.t(p.name_key()), p.name_key())
		for id in p.powerups:
			assert_true(Wallet.stock_of(id) >= 0, "power-up connu : %s" % id)
		if not p.consumable:
			assert_ne(Loc.t(p.desc_key()), p.desc_key())


# ---------------------------------------------------------------- Règles pures

func test_core_credits_a_transaction_once() -> void:
	var c := _core()
	var p := IapPurchase.make(COINS, "t1")
	assert_eq(c.apply(p)["result"], IapCore.GRANTED)
	var again := c.apply(p)
	assert_eq(again["result"], IapCore.DUPLICATE)
	assert_eq(again["coins"], 0)
	assert_true(again["finalize"], "déjà livré : à clore quand même")
	assert_eq(c.apply(IapPurchase.make(COINS, "t2"))["result"], IapCore.GRANTED)


func test_core_pending_unknown_and_revoked() -> void:
	var c := _core()
	var pend := c.apply(IapPurchase.make(NO_ADS, "t1", IapPurchase.State.PENDING))
	assert_eq(pend["result"], IapCore.PENDING)
	assert_false(pend["finalize"])
	assert_false(c.has_no_ads())
	assert_eq(c.apply(IapPurchase.make(&"inconnu", "t2"))["result"], IapCore.INVALID)
	assert_eq(c.apply(IapPurchase.make(COINS, ""))["result"], IapCore.INVALID, "sans transaction : rien")
	c.apply(IapPurchase.make(NO_ADS, "t1"))
	assert_true(c.has_no_ads(), "validé plus tard : livré")
	c.apply(IapPurchase.make(NO_ADS, "t1", IapPurchase.State.REVOKED))
	assert_false(c.has_no_ads())


func test_core_restored_starter_gives_right_but_no_coins() -> void:
	var c := _core()
	var r := c.apply(IapPurchase.make(STARTER, "old", IapPurchase.State.PURCHASED, false))
	assert_eq(r["result"], IapCore.OWNED)
	assert_eq(r["coins"], 0)
	assert_true(c.is_owned(STARTER))


func test_core_quantity_and_bad_save() -> void:
	var c := _core()
	var one := IAP.config.get_def(COINS).coins
	assert_eq(c.apply(IapPurchase.make(COINS, "q", IapPurchase.State.PURCHASED, true, "", 3))["coins"], one * 3)
	c.from_dict({"owned": "x", "credited": [1, null, "a", "a"]})
	assert_true(c.owned.is_empty())
	assert_eq(c.credited, ["a"] as Array[String])


# ---------------------------------------------------------------- Façade

func test_100_purchases_with_replays_never_double_credit() -> void:
	var start := Wallet.coins()
	var one := IAP.config.get_def(COINS).coins
	for i in 100:
		var p := _buy(COINS)
		m.purchase_updated.emit(p)
		if i % 10 == 0:
			SaveManager.load_data()
			m.purchase_updated.emit(p)
	assert_eq(Wallet.coins(), start + 100 * one)


func test_credit_is_saved_before_the_store_is_told() -> void:
	var p := _buy(COINS)
	assert_eq(m.finalized, [p.transaction] as Array[String])
	var saved := Wallet.coins()
	SaveManager.load_data()
	assert_eq(Wallet.coins(), saved, "les pièces étaient déjà sur le disque")


func test_failed_write_keeps_the_purchase_open_then_closes_it() -> void:
	var start := Wallet.coins()
	assert_true(IAP.buy(COINS))
	SaveManager.writes_blocked = true
	m.answer(MockIap.Outcome.SUCCESS)
	assert_true(m.finalized.is_empty(), "pas de clôture sans sauvegarde")
	SaveManager.writes_blocked = false
	IAP._sync()
	await wait_process_frames(3)
	assert_eq(m.finalized.size(), 1)
	assert_eq(Wallet.coins(), start + IAP.config.get_def(COINS).coins, "crédité une seule fois")


func test_crash_before_delivery_is_delivered_at_next_launch() -> void:
	var start := Wallet.coins()
	m.store["lost"] = IapPurchase.make(COINS, "lost")
	watch_signals(IAP)
	IAP._sync()
	await wait_process_frames(3)
	assert_eq(Wallet.coins(), start + IAP.config.get_def(COINS).coins)
	assert_signal_emitted(IAP, "delivered")
	assert_false(m.store.has("lost"), "consommé")


func test_cancel_fail_and_pending_give_nothing() -> void:
	var start := Wallet.coins()
	watch_signals(IAP)
	for o: Array in [[MockIap.Outcome.CANCEL, &"cancelled"], [MockIap.Outcome.FAIL, &"failed"],
			[MockIap.Outcome.PENDING, &"pending"]]:
		_buy(COINS, o[0])
		assert_eq(get_signal_parameters(IAP, "purchase_finished"), [COINS, o[1]])
		assert_eq(IAP.buying, &"")
	assert_eq(Wallet.coins(), start)
	assert_true(m.finalized.is_empty())


func test_starter_pack_content_and_single_purchase() -> void:
	var def := IAP.config.get_def(STARTER)
	var start := Wallet.coins()
	var stock: int = Wallet.stock_of(&"shake")
	_buy(STARTER)
	assert_eq(Wallet.coins(), start + def.coins)
	assert_eq(Wallet.stock_of(&"shake"), stock + int(def.powerups[&"shake"]))
	assert_eq(SaveManager.get_setting(&"basket_skin"), "indigo")
	assert_false(IAP.can_buy(STARTER))
	assert_false(IAP.buy(STARTER))


func test_restore_after_reinstall_and_refund() -> void:
	_buy(NO_ADS)
	SaveManager.erase_files(SAVE)
	SaveManager.load_data()
	assert_false(IAP.has_no_ads(), "téléphone neuf")
	watch_signals(IAP)
	assert_true(IAP.restore())
	await wait_process_frames(3)
	assert_true(IAP.has_no_ads())
	assert_signal_emitted_with_parameters(IAP, "restored", [true, 1])
	m.store.clear()
	IAP._sync()
	await wait_process_frames(3)
	assert_false(IAP.has_no_ads(), "remboursé : le store fait foi")


func test_offline_keeps_rights() -> void:
	_buy(NO_ADS)
	m.online = false
	watch_signals(IAP)
	IAP.restore()
	await wait_process_frames(3)
	assert_true(IAP.has_no_ads())
	assert_signal_emitted_with_parameters(IAP, "restored", [false, 1])


func test_stale_sync_does_not_remove_a_new_right() -> void:
	IAP._sync()  # Liste vide déjà partie…
	_buy(NO_ADS)  # …l'achat arrive avant elle.
	m.purchases_synced.emit(true, [] as Array[IapPurchase])
	assert_true(IAP.has_no_ads())


func test_full_wallet_refuses_before_payment() -> void:
	Wallet.earn(Wallet.core.max_balance, &"test")
	assert_false(IAP.can_buy(COINS))
	assert_true(IAP.can_buy(NO_ADS))


func test_no_ads_blocks_interstitials_only() -> void:
	_buy(NO_ADS)
	assert_eq(AdsManager.policy.block_reason(1.0e9), "no_ads")
	(AdsManager.provider as MockAds).complete_load(AdProvider.REWARDED)
	assert_true(AdsManager.is_rewarded_ready(AdsConfig.DOUBLE_COINS), "les vidéos avec cadeau restent proposées")
	SaveManager.load_data()
	assert_true(AdsManager.policy.no_ads, "conservé après relance, même hors ligne")


func test_no_store_keeps_the_coin_shop_only() -> void:
	IAP.use_provider(IapProvider.new())
	assert_false(IAP.is_available())
	assert_false(IAP.buy(COINS))
	assert_false(IAP.restore())
	var t := TitleScreen.new()
	add_child_autofree(t)
	await wait_process_frames(2)
	assert_null(t.coins_pill.find_child("Plus", true, false), "pas de « + » sans boutique")
	assert_not_null(t.shop_tab, "l'onglet Boutique reste visible")
	var shop := t.open_shop() as ShopPanel
	await wait_process_frames(1)
	assert_true(shop.buy_buttons.is_empty(), "aucun produit en argent réel")
	assert_false(shop.restore_button.visible)
	assert_not_null(shop.open_companions(), "compagnons et tenues, en pièces")


# ---------------------------------------------------------------- Réponses des stores

func test_google_parsing() -> void:
	var r := {"response_code": 0, "purchases": [
		{"purchase_token": "tk", "purchase_state": 1, "is_acknowledged": false, "quantity": 2,
			"product_ids": PackedStringArray(["fv_coins_s"])},
		{"purchase_token": "tp", "purchase_state": 2, "product_ids": ["fv_no_ads"]},
		{"purchase_token": "tu", "purchase_state": 0, "product_ids": ["fv_no_ads"]}]}
	var l := GoogleBillingIap.parse_purchases(r)
	assert_eq(l.size(), 2, "état inconnu ignoré")
	assert_eq(l[0].product, COINS)
	assert_eq(l[0].token, "tk")
	assert_eq(l[0].quantity, 2)
	assert_true(l[0].fresh)
	assert_eq(l[1].state, IapPurchase.State.PENDING)
	assert_eq(GoogleBillingIap.parse_purchases({"response_code": 6}).size(), 0)
	var d := {"product_details": [{"product_id": "fv_no_ads",
		"one_time_purchase_offer_details_list": [{"formatted_price": "1 900 F CFA"}]},
		{"product_id": "x", "one_time_purchase_offer_details_list": null}]}
	assert_eq(GoogleBillingIap.parse_prices(d), {"fv_no_ads": "1 900 F CFA"})


func test_apple_parsing() -> void:
	var json := '{"transactionId":"2000000123456789","originalTransactionId":"2000000123456789"}'
	var p := StoreKitIap.parse_purchase({"result": "success", "productID": "fv_no_ads",
		"purchasedQuantity": "1", "json": json})
	assert_eq(p.transaction, "2000000123456789")
	assert_eq(p.state, IapPurchase.State.PURCHASED)
	assert_eq(StoreKitIap.parse_purchase({"result": "revoked", "productID": "fv_no_ads",
		"json": json}).state, IapPurchase.State.REVOKED)
	var l := StoreKitIap.parse_entitlements({"transactions": [
		{"productID": "fv_no_ads", "json": json, "originalID": "2000000123456789"},
		{"productID": "fv_starter", "json": json, "error": "signature"},
		{"productID": "fv_starter", "json": json, "revocationDate": "2026-01-01"}]})
	assert_eq(l.size(), 1)
	assert_eq(l[0].transaction, p.transaction, "même transaction : jamais livrée deux fois")
	assert_false(l[0].fresh)
	assert_eq(StoreKitIap.parse_prices({"products": [{"id": "a", "displayPrice": "2,99 €"}]}), {"a": "2,99 €"})


# ---------------------------------------------------------------- Boutique

func test_shop_buys_and_updates() -> void:
	var s := ShopPanel.new()
	add_child_autofree(s)
	await wait_process_frames(2)
	assert_eq(s.buy_buttons.size(), IAP.config.products.size())
	assert_false((s.buy_buttons[STARTER] as Button).disabled)
	(s.buy_buttons[STARTER] as Button).pressed.emit()
	assert_true((s.buy_buttons[COINS] as Button).disabled, "un seul achat à la fois")
	m.answer(MockIap.Outcome.SUCCESS)
	assert_false((s.buy_buttons[STARTER] as Button).visible)
	assert_eq(s.status.get_meta(&"key"), "SHOP_GRANTED")
	s.skin_button.pressed.emit()
	assert_eq(SaveManager.get_setting(&"basket_skin"), "")
	assert_lt(s.card.size.y, 1920.0, "la carte tient en 9:16")
	assert_lte(s.card.size.x, 1080.0)


func test_shop_without_prices_sells_nothing() -> void:
	m.online = false
	m.ready_changed.emit(false)
	var s := ShopPanel.new()
	add_child_autofree(s)
	await wait_process_frames(2)
	for id in s.buy_buttons:
		assert_true((s.buy_buttons[id] as Button).disabled)
	assert_eq(s.status.get_meta(&"key"), "SHOP_CONNECTING")


func test_village_opens_the_shop_and_back_closes_it_first() -> void:
	var v := VillageScreen.new()
	add_child_autofree(v)
	await wait_process_frames(2)
	assert_not_null(v.coins_pill.find_child("Plus", true, false))
	watch_signals(v)
	v.open_shop()
	assert_not_null(v.shop)
	v._on_back()
	assert_null(v.shop)
	assert_signal_not_emitted(v, "back_pressed")
