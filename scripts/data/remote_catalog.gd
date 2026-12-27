class_name RemoteCatalog
extends Resource
## Liste blanche des réglages à distance (data/remote.tres). Rien d'autre ne
## peut être changé. Jamais de physique, de tirage des fruits, de score ni de
## Défi : ces règles restent les mêmes pour tous (classement équitable).

@export var enabled: bool = true
## Demande au plus une fois par période (heures).
@export var fetch_interval_hours: float = 12.0
## Attente après le consentement, pour ne pas alourdir le lancement (s).
@export var start_delay: float = 6.0
@export var params: Array[RemoteParam] = []
