class_name GoogleBillingIap
extends IapProvider
## Google Play Billing, par le plugin officiel « GodotGooglePlayBilling » 3.x
## (godot-sdk-integrations). On parle directement à son singleton : le projet
## compile et tourne sans le plugin (boutique alors masquée).

const SINGLETON := "GodotGooglePlayBilling"
const OK := 0
const USER_CANCELED := 1
const ALREADY_OWNED := 7
const STATE_PURCHASED := 1
const STATE_PENDING := 2
const INAPP := "inapp"

var _config: IapConfig
var _b: Object


static func available() -> bool:
	return Engine.has_singleton(SINGLETON)


func provider_name() -> String:
	return "google"


func is_supported() -> bool:
	return available()


func start(config: IapConfig) -> void:
	_config = config
	if _b == null:
		_b = Engine.get_singleton(SINGLETON)
		_b.initPlugin()
		_b.connect("connected", _on_connected)
		_b.connect("disconnected", func() -> void: ready_changed.emit(false))
		_b.connect("connect_error", func(_c: int, _m: String) -> void: ready_changed.emit(false))
		_b.connect("query_product_details_response", _on_details)
		_b.connect("query_purchases_response", _on_purchases)
		_b.connect("on_purchase_updated", _on_updated)
	if _b.isReady():
		_on_connected()
	else:
		_b.startConnection()


func _on_connected() -> void:
	ready_changed.emit(true)


func query_products() -> void:
	if _b:
		_b.queryProductDetails(_config.ids(), INAPP)


func buy(id: StringName) -> void:
	var r: Dictionary = _b.purchase(String(id), "", "", false) if _b else {}
	var code := int(r.get("response_code", -1))
	if code == ALREADY_OWNED:
		sync_purchases()
	if code != OK:
		purchase_failed.emit(&"cancelled" if code == USER_CANCELED else &"failed")


func sync_purchases() -> void:
	if _b and _b.isReady():
		_b.queryPurchases(INAPP, false)
	else:
		purchases_synced.emit(false, [] as Array[IapPurchase])


func finalize(p: IapPurchase, consumable: bool) -> void:
	if _b == null or p.token.is_empty():
		return
	if consumable:
		_b.consumePurchase(p.token)
	elif p.fresh:
		_b.acknowledgePurchase(p.token)


func _on_details(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) == OK:
		products_loaded.emit(parse_prices(r))


func _on_purchases(r: Dictionary) -> void:
	purchases_synced.emit(int(r.get("response_code", -1)) == OK, parse_purchases(r))


func _on_updated(r: Dictionary) -> void:
	var code := int(r.get("response_code", -1))
	if code == OK:
		for p in parse_purchases(r):
			purchase_updated.emit(p)
		return
	if code == ALREADY_OWNED:
		# Achat payé mais pas encore livré (coupure) : la relecture le livre.
		sync_purchases()
	purchase_failed.emit(&"cancelled" if code == USER_CANCELED else &"failed")


static func parse_prices(r: Dictionary) -> Dictionary:
	var out := {}
	for d in _list(r.get("product_details")):
		var offers := _list((d as Dictionary).get("one_time_purchase_offer_details_list"))
		if not offers.is_empty():
			out[str(d.get("product_id", ""))] = str((offers[0] as Dictionary).get("formatted_price", ""))
	return out


## Un achat Android peut porter plusieurs produits : un IapPurchase par produit,
## avec une transaction distincte.
static func parse_purchases(r: Dictionary) -> Array[IapPurchase]:
	var out: Array[IapPurchase] = []
	for d in _list(r.get("purchases")):
		var state := int(d.get("purchase_state", 0))
		if state != STATE_PURCHASED and state != STATE_PENDING:
			continue
		var token := str(d.get("purchase_token", ""))
		for id in _list(d.get("product_ids")):
			out.append(IapPurchase.make(StringName(str(id)), "%s:%s" % [token, id] if token else "",
				IapPurchase.State.PURCHASED if state == STATE_PURCHASED else IapPurchase.State.PENDING,
				not bool(d.get("is_acknowledged", false)), token, int(d.get("quantity", 1))))
	return out


## Tableaux Java : Array, PackedStringArray ou null selon le contenu.
static func _list(v: Variant) -> Array:
	return Array(v) if v is Array or v is PackedStringArray else []
