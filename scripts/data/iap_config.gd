class_name IapConfig
extends Resource
## Catalogue des achats intégrés (V2-3), dans l'ordre d'affichage.

## Interrupteur général : false = boutique masquée, droits déjà acquis conservés.
@export var enabled: bool = true
## Achats sur Google Play. Coupé : un compte développeur du Sénégal ne peut pas
## vendre (pas de compte marchand). Pour rouvrir : true ici ET plugin
## GodotGooglePlayBilling réactivé dans project.godot.
@export var google_play: bool = false
## Achats sur l'App Store. Coupé : aucun produit n'existe dans App Store Connect.
## Pour rouvrir : true ici ET plugins/IOSInAppPurchase=true (preset « iOS Release »).
@export var app_store: bool = false
@export var products: Array[IapProductDef] = []
## Démarrage du store après l'écran titre (jamais au chargement : ANR).
@export var start_delay: float = 3.0
## Attente maximale d'une réponse du store avant de rendre la main au joueur.
@export var purchase_timeout: float = 180.0
## Relecture des achats au retour dans l'application, au plus toutes les N s.
@export var refresh_interval: float = 60.0
## Relances de connexion (s) ; la dernière se répète.
@export var retry_delays: PackedFloat32Array = PackedFloat32Array([10.0, 30.0, 120.0])


func get_def(id: StringName) -> IapProductDef:
	for p in products:
		if p.id == id:
			return p
	return null


func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for p in products:
		out.append(String(p.id))
	return out
