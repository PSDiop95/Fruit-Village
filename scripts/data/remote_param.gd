class_name RemoteParam
extends Resource
## Une valeur que la console peut régler à distance, et ses limites.
## Hors limites ou illisible : ignorée, la valeur du jeu reste.

## Nom dans la console (minuscules, chiffres, « _ »).
@export var key: String = ""
## Fichier data/<config>.tres, puis champ ; « liste/id/champ » dans une liste.
@export var config: String = ""
@export var path: String = ""
@export var min_value: float = 0.0
@export var max_value: float = 0.0
## Texte : début obligatoire (adresse d'un site précis).
@export var prefix: String = ""
## Rappel affiché dans la console.
@export var note: String = ""
