extends Node
## Autoload IAP (V2-3) : seule porte d'entrée du jeu vers les achats intégrés.
## Règles : IapCore. Store : IapProvider (Google, Apple, simulé).
## Ordre d'une livraison : droits et pièces → sauvegarde vérifiée → clôture
## auprès du store. Une coupure avant la clôture relivre l'achat au lancement
## suivant, et le journal des transactions empêche tout double crédit.
## Release sans plugin de store : boutique masquée (jamais MockIap).

## Prix, disponibilité ou droits modifiés : la boutique se redessine.
signal changed
## « Retirer les pubs » acquis ou perdu.
signal no_ads_changed(on: bool)
## Fin d'un achat demandé par le joueur : &"granted", &"owned", &"pending",
## &"cancelled" ou &"failed".
signal purchase_finished(id: StringName, result: StringName)
## Achat livré hors de la boutique (paiement en attente validé plus tard).
signal delivered(id: StringName)
## Fin de « Restaurer » : store joignable ? nombre de droits définitifs.
signal restored(ok: bool, count: int)

var config: IapConfig = preload("res://data/iap.tres")
var core: IapCore
var provider: IapProvider
## Produit en cours d'achat (&"" sinon).
var buying: StringName = &""
var store_ready: bool = false
var prices: Dictionary = {}  # String -> prix affichable

var _started: bool = false
var _restoring: bool = false
var _retries: int = 0
var _last_sync: int = -1000000
var _buy_serial: int = 0
## Achat arrivé pendant une relecture : la liste reçue peut être périmée.
var _stale_sync: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	core = IapCore.new(config)
	SaveManager.register_system("iap", self)
	if (OS.get_name() == "Android" and not config.google_play) \
			or (OS.get_name() == "iOS" and not config.app_store):
		use_provider(IapProvider.new(), false)  # pas de boutique simulée non plus en test
	elif GoogleBillingIap.available():
		use_provider(GoogleBillingIap.new(), false)
	elif StoreKitIap.available():
		use_provider(StoreKitIap.new(), false)
	elif OS.is_debug_build():
		var mock := MockIap.new()
		mock.remember(core.owned.keys())
		use_provider(mock, false)
	else:
		use_provider(IapProvider.new(), false)


func save_state() -> Dictionary:
	return core.to_dict()


func load_state(d: Dictionary) -> void:
	var before := has_no_ads()
	core.from_dict(d)
	_after_rights(before)


## Écran titre affiché : connexion au store peu après (jamais au chargement).
func begin() -> void:
	if not _started and is_available():
		get_tree().create_timer(config.start_delay, true).timeout.connect(_start)


func _start() -> void:
	if not _started and is_available():
		_started = true
		provider.start(config)


func use_provider(p: IapProvider, start: bool = true) -> void:
	if provider:
		provider.queue_free()
	provider = p
	store_ready = false
	prices.clear()
	buying = &""
	_started = false
	_restoring = false
	_retries = 0
	add_child(provider)
	provider.ready_changed.connect(_on_ready_changed)
	provider.products_loaded.connect(_on_products)
	provider.purchase_updated.connect(_on_purchase)
	provider.purchase_failed.connect(_on_failed)
	provider.purchases_synced.connect(_on_synced)
	if start:
		_start()
	changed.emit()


# ---------------------------------------------------------------- État

## Boutique proposée ? (faux = entrées masquées, jamais de bouton mort)
func is_available() -> bool:
	return config.enabled and provider != null and provider.is_supported()


func has_no_ads() -> bool:
	return core.has_no_ads()


func is_owned(id: StringName) -> bool:
	return core.is_owned(id)


func price_of(id: StringName) -> String:
	return str(prices.get(String(id), ""))


## Les pièces du produit tiendraient-elles dans le portefeuille ? (sinon le
## plafond en mangerait une partie : achat refusé avant tout paiement)
func fits_wallet(def: IapProductDef) -> bool:
	var top := Wallet.core.max_balance
	return top <= 0 or Wallet.coins() + def.coins <= top


func can_buy(id: StringName) -> bool:
	var def := config.get_def(id)
	return def != null and is_available() and store_ready and buying == &"" and not _restoring \
		and not price_of(id).is_empty() and not is_owned(id) and fits_wallet(def) \
		and not SaveManager.writes_blocked


# ---------------------------------------------------------------- Achat

func buy(id: StringName) -> bool:
	if not can_buy(id):
		return false
	buying = id
	_buy_serial += 1
	var serial := _buy_serial
	Analytics.log_event(&"iap_started", {"product": String(id)})
	get_tree().create_timer(config.purchase_timeout, true, false, true).timeout.connect(func() -> void:
		if serial == _buy_serial and buying == id:
			_finish(&"failed"))
	changed.emit()
	provider.buy(id)
	return true


## Relit les achats du store ; répond par `restored`.
func restore() -> bool:
	if not is_available() or _restoring or buying != &"":
		return false
	_restoring = true
	changed.emit()
	if not _started:
		_start()
	_stale_sync = false
	provider.restore()
	return true


func _on_purchase(p: IapPurchase) -> void:
	_stale_sync = true
	var before := has_no_ads()
	var r := _deliver(p)
	_after_rights(before)
	var result: StringName = r["result"]
	if p.product == buying:
		match result:
			IapCore.GRANTED, IapCore.OWNED, IapCore.PENDING: _finish(result)
			IapCore.DUPLICATE: _finish(IapCore.GRANTED)
			_: _finish(&"failed")
	elif result == IapCore.GRANTED:
		delivered.emit(p.product)
	changed.emit()


func _deliver(p: IapPurchase) -> Dictionary:
	var r := core.apply(p)
	if r["result"] == IapCore.INVALID:
		Analytics.log_event(&"iap_failed", {"product": String(p.product), "reason": "invalid"})
		return r
	var def := config.get_def(p.product)
	if r["result"] == IapCore.GRANTED:
		Wallet.earn(int(r["coins"]), &"iap")
		for id in r["powerups"]:
			Wallet.add_stock(id, int(r["powerups"][id]))
		if def.basket_skin != &"":
			SaveManager.set_setting(&"basket_skin", String(def.basket_skin))
		Analytics.log_event(&"iap_purchased", {"product": String(p.product)})
	elif r["result"] == IapCore.REVOKED:
		_drop_skin(def)
	SaveManager.save_data()
	# Écriture impossible : l'achat reste ouvert côté store, il sera relivré.
	if r["finalize"] and SaveManager.last_write_ok:
		provider.finalize(p, def.consumable)
	return r


func _on_failed(reason: StringName) -> void:
	if buying != &"":
		Analytics.log_event(&"iap_failed", {"product": String(buying), "reason": String(reason)})
		_finish(reason)


func _finish(result: StringName) -> void:
	var id := buying
	buying = &""
	purchase_finished.emit(id, result)
	changed.emit()


# ---------------------------------------------------------------- Synchronisation

func _on_ready_changed(ok: bool) -> void:
	store_ready = ok
	if ok:
		_retries = 0
		provider.query_products()
		_sync()
	else:
		var d := config.retry_delays
		var wait := d[mini(_retries, d.size() - 1)] if not d.is_empty() else 60.0
		_retries += 1
		var id := provider.get_instance_id()  # pas le nœud : il peut être libéré avant
		get_tree().create_timer(wait, true, false, true).timeout.connect(func() -> void:
			if provider.get_instance_id() == id and _started and not store_ready:
				provider.start(config))
	changed.emit()


func _on_products(p: Dictionary) -> void:
	prices = p
	changed.emit()


func _sync() -> void:
	_last_sync = Time.get_ticks_msec()
	_stale_sync = false
	provider.sync_purchases()


func _on_synced(ok: bool, list: Array[IapPurchase]) -> void:
	var before := has_no_ads()
	var held: Array[StringName] = []
	if ok:
		for p in list:
			if p.state == IapPurchase.State.PURCHASED:
				held.append(p.product)
				var r := _deliver(p)
				if r["result"] == IapCore.GRANTED:
					delivered.emit(p.product)
		if not _stale_sync and core.reconcile(held):
			for def in config.products:
				if not is_owned(def.id):
					_drop_skin(def)
			SaveManager.request_save()
	_after_rights(before)
	if _restoring:
		_restoring = false
		restored.emit(ok, core.owned.size())
	changed.emit()


func _after_rights(before: bool) -> void:
	if has_no_ads() != before:
		no_ads_changed.emit(has_no_ads())


## Habillage payant dont le droit a disparu : retour au panier normal.
func _drop_skin(def: IapProductDef) -> void:
	if def.basket_skin != &"" and str(SaveManager.get_setting(&"basket_skin")) == String(def.basket_skin):
		SaveManager.set_setting(&"basket_skin", "")


## Paiement validé hors du jeu (espèces, accord parental) : relu au retour.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and store_ready and buying == &"" and not _restoring \
			and Time.get_ticks_msec() - _last_sync > int(config.refresh_interval * 1000.0):
		_sync()
