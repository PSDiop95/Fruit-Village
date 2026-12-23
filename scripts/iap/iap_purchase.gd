class_name IapPurchase
extends RefCounted
## Achat tel que rapporté par un store, dans un format commun.

enum State { PURCHASED, PENDING, REVOKED }

var product: StringName = &""
## Identifiant unique de la transaction (sert à ne jamais créditer deux fois).
var transaction: String = ""
## Jeton à renvoyer au store pour clore l'achat (Android).
var token: String = ""
var state: State = State.PURCHASED
## Achat qui n'a pas encore été livré. false : achat ancien, simplement restauré.
var fresh: bool = true
var quantity: int = 1


static func make(p_product: StringName, p_transaction: String, p_state: State = State.PURCHASED,
		p_fresh: bool = true, p_token: String = "", p_quantity: int = 1) -> IapPurchase:
	var p := IapPurchase.new()
	p.product = p_product
	p.transaction = p_transaction
	p.state = p_state
	p.fresh = p_fresh
	p.token = p_token
	p.quantity = p_quantity
	return p
