class_name MockIap
extends IapProvider
## Store simulé (éditeur, PC, tests) : aucun argent, aucun réseau.
## `manual` (tests) : rien n'est automatique, le test choisit la réponse.

enum Outcome { SUCCESS, CANCEL, FAIL, PENDING }

var config: IapConfig
var manual: bool = false
var online: bool = true
var outcome: Outcome = Outcome.SUCCESS
var delay: float = 0.6
## Ce que le « compte store » possède : transaction -> IapPurchase.
var store: Dictionary = {}
## Transactions closes par le jeu (tests).
var finalized: Array[String] = []
var buying: StringName = &""
var _next: int = 1


func provider_name() -> String:
	return "mock"


func is_supported() -> bool:
	return true


func start(p_config: IapConfig) -> void:
	config = p_config
	ready_changed.emit.call_deferred(online)


## Droits définitifs déjà acquis (sinon chaque relance les « rembourserait »).
func remember(ids: Array) -> void:
	for id in ids:
		store["kept-%s" % id] = IapPurchase.make(StringName(str(id)), "kept-%s" % id,
			IapPurchase.State.PURCHASED, false)


func query_products() -> void:
	if not online:
		return
	var prices := {}
	for p in config.products:
		prices[String(p.id)] = p.mock_price
	products_loaded.emit(prices)


func buy(id: StringName) -> void:
	buying = id
	if manual:
		return
	get_tree().create_timer(delay, true, false, true).timeout.connect(func() -> void: answer(outcome))


## Réponse du store à l'achat en cours.
func answer(o: Outcome) -> IapPurchase:
	var id := buying
	buying = &""
	if id == &"":
		return null
	match o:
		Outcome.CANCEL:
			purchase_failed.emit(&"cancelled")
			return null
		Outcome.FAIL:
			purchase_failed.emit(&"failed")
			return null
	# Unique d'un lancement à l'autre, comme un vrai store.
	var tx := "mock-%d-%d" % [Time.get_unix_time_from_system() * 1000.0, _next]
	_next += 1
	var p := IapPurchase.make(id, tx, IapPurchase.State.PENDING if o == Outcome.PENDING
		else IapPurchase.State.PURCHASED, true, tx)
	store[tx] = p
	purchase_updated.emit(p)
	return p


func sync_purchases() -> void:
	var list: Array[IapPurchase] = []
	if online:
		for tx in store:
			list.append(store[tx])
	purchases_synced.emit.call_deferred(online, list)


func finalize(p: IapPurchase, consumable: bool) -> void:
	finalized.append(p.transaction)
	if consumable:
		store.erase(p.transaction)
	elif store.has(p.transaction):
		(store[p.transaction] as IapPurchase).fresh = false
