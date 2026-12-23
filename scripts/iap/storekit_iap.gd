class_name StoreKitIap
extends IapProvider
## StoreKit 2 (iOS 15+), par le plugin « IOSInAppPurchase » (hrk4649 0.4.0, Godot
## 4.7). Singleton appelé directement : le projet compile sans le plugin.
## Limite de cette version : le plugin clôt la transaction AVANT de prévenir le
## jeu. finalize() n'a donc rien à faire, et une coupure dans cet instant très
## bref perdrait un pack de pièces (les achats définitifs, eux, se restaurent).

const SINGLETON := "IOSInAppPurchase"

var _config: IapConfig
var _s: Object
var _restoring: bool = false
var _connected: bool = false


static func available() -> bool:
	return Engine.has_singleton(SINGLETON)


func provider_name() -> String:
	return "apple"


func is_supported() -> bool:
	return available()


func start(config: IapConfig) -> void:
	_config = config
	if _s == null:
		_s = Engine.get_singleton(SINGLETON)
		# Réponses émises depuis un fil Swift : traitées sur le fil principal.
		_s.connect("response", _on_response, CONNECT_DEFERRED)
		_s.request("startUpdateTask", {})
	# Pas de connexion à ouvrir : la réponse « products » fait foi.
	query_products()


func query_products() -> void:
	if _s:
		_s.request("products", {"productIDs": Array(_config.ids())})


func buy(id: StringName) -> void:
	if _s == null or int(_s.request("purchase", {"productID": String(id)})) != 0:
		purchase_failed.emit(&"failed")


func sync_purchases() -> void:
	if _s == null or int(_s.request("transactionCurrentEntitlements", {})) != 0:
		purchases_synced.emit(false, [] as Array[IapPurchase])


## Demande explicite : AppStore.sync() (peut demander le mot de passe Apple).
func restore() -> void:
	_restoring = true
	if _s == null or int(_s.request("appStoreSync", {})) != 0:
		_restoring = false
		purchases_synced.emit(false, [] as Array[IapPurchase])


func _on_response(kind: String, d: Dictionary) -> void:
	var ok := str(d.get("result", "")) == "success"
	match kind:
		"products":
			if ok:
				products_loaded.emit(parse_prices(d))
			# Au changement seulement : IAP redemande les produits à la connexion.
			if not ok or not _connected:
				_connected = ok
				ready_changed.emit(ok)
		"purchase":
			match str(d.get("result", "")):
				"success", "revoked", "pending":
					purchase_updated.emit(parse_purchase(d))
				"userCancelled":
					purchase_failed.emit(&"cancelled")
				_:
					purchase_failed.emit(&"failed")
		"appStoreSync":
			if not _restoring:
				return
			_restoring = false
			if ok:
				sync_purchases()
			else:
				purchases_synced.emit(false, [] as Array[IapPurchase])
		"transactionCurrentEntitlements":
			purchases_synced.emit(ok, parse_entitlements(d))


static func parse_prices(d: Dictionary) -> Dictionary:
	var out := {}
	for p in d.get("products", []):
		out[str(p.get("id", ""))] = str(p.get("displayPrice", ""))
	return out


## Réponse à un achat (ou à Transaction.updates).
static func parse_purchase(d: Dictionary) -> IapPurchase:
	var state := IapPurchase.State.PURCHASED
	match str(d.get("result", "")):
		"pending": state = IapPurchase.State.PENDING
		"revoked": state = IapPurchase.State.REVOKED
	return IapPurchase.make(StringName(str(d.get("productID", ""))), _transaction(d), state, true, "",
		int(str(d.get("purchasedQuantity", "1"))))


static func parse_entitlements(d: Dictionary) -> Array[IapPurchase]:
	var out: Array[IapPurchase] = []
	for t in d.get("transactions", []):
		# « error » : signature refusée par StoreKit, jamais un droit.
		if t.has("error") or not str(t.get("revocationDate", "")).is_empty():
			continue
		out.append(IapPurchase.make(StringName(str(t.get("productID", ""))), _transaction(t),
			IapPurchase.State.PURCHASED, false))
	return out


## Transaction d'origine : la même pour un achat définitif racheté ou restauré.
static func _transaction(d: Dictionary) -> String:
	var parsed: Variant = JSON.parse_string(str(d.get("json", "")))
	if parsed is Dictionary:
		for k in ["originalTransactionId", "transactionId"]:
			var v: Variant = parsed.get(k)
			if v != null:
				return "%.0f" % v if v is float else str(v)
	return str(d.get("originalID", d.get("jwsRepresentation", "")))
