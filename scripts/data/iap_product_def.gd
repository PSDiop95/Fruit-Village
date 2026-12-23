class_name IapProductDef
extends Resource
## Un produit vendu dans les stores (V2-3). Le PRIX n'est pas ici : il vient
## toujours du store, dans la monnaie du joueur.

## Identifiant du produit, identique dans Play Console et App Store Connect.
## Jamais renommé ni réutilisé.
@export var id: StringName = &""
## Consommable (rachetable, pack de pièces) ou définitif (restaurable).
@export var consumable: bool = false
@export var coins: int = 0
## Power-ups offerts : id -> nombre.
@export var powerups: Dictionary = {}
## Supprime les interstitiels (les vidéos avec récompense restent proposées).
@export var no_ads: bool = false
## Habillage de panier débloqué (réglage `basket_skin`), vide = aucun.
@export var basket_skin: StringName = &""
@export var icon: Texture2D
## Étiquette facultative (clé de traduction).
@export var badge_key: String = ""
## Prix affiché par la boutique simulée (éditeur, tests, captures) seulement.
@export var mock_price: String = ""


func name_key() -> String:
	return "SHOP_%s_NAME" % String(id).to_upper()


func desc_key() -> String:
	return "SHOP_%s_DESC" % String(id).to_upper()
