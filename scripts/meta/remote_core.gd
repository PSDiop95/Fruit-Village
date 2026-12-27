class_name RemoteCore
extends RefCounted
## Logique pure des réglages à distance : vérifie les valeurs reçues, les pose
## sur les fichiers data/ chargés en mémoire, sait revenir aux valeurs du jeu.

var catalog: RemoteCatalog
## Valeurs posées en ce moment (clé -> valeur).
var applied: Dictionary = {}
var _params: Dictionary = {}  # clé -> RemoteParam
var _targets: Dictionary = {}  # clé -> [Object, champ]
var _defaults: Dictionary = {}  # clé -> valeur du jeu


func _init(p_catalog: RemoteCatalog) -> void:
	catalog = p_catalog
	for p in catalog.params:
		var target := _resolve(p)
		if target.is_empty() or _params.has(p.key):
			push_error("Réglage à distance invalide : %s" % p.key)
			continue
		_params[p.key] = p
		_targets[p.key] = target
		_defaults[p.key] = target[0].get(target[1])


func keys() -> Array:
	return _params.keys()


func default_of(key: String) -> Variant:
	return _defaults.get(key)


## Garde les valeurs connues et valides.
func filter(raw: Dictionary) -> Dictionary:
	var out := {}
	for key in raw:
		if _params.has(key):
			var v: Variant = sanitize(_params[key], raw[key], _defaults[key])
			if v != null:
				out[key] = v
	return out


## Remplace tout : une clé absente retrouve la valeur du jeu.
func apply(raw: Dictionary) -> void:
	reset()
	applied = filter(raw)
	for key in applied:
		_targets[key][0].set(_targets[key][1], applied[key])


func reset() -> void:
	for key in applied:
		_targets[key][0].set(_targets[key][1], _defaults[key])
	applied = {}


## Valeur au type du jeu, ou null si elle est refusée.
static func sanitize(p: RemoteParam, raw: Variant, default: Variant) -> Variant:
	var text := str(raw).strip_edges()
	match typeof(default):
		TYPE_BOOL:
			return text.to_lower() == "true" if text.to_lower() in ["true", "false"] else null
		TYPE_INT, TYPE_FLOAT:
			if not text.is_valid_float():
				return null
			var n := text.to_float()
			if not is_finite(n) or n < p.min_value or n > p.max_value:
				return null
			if typeof(default) == TYPE_FLOAT:
				return n
			return int(n) if n == floorf(n) else null
		TYPE_STRING:
			if p.prefix.is_empty() or text.length() > 200 or not text.begins_with(p.prefix):
				return null
			return text
	return null


static func _resolve(p: RemoteParam) -> Array:
	var file := "res://data/%s.tres" % p.config
	if p.key.is_empty() or not ResourceLoader.exists(file):
		return []
	var parts := p.path.split("/")
	var target: Object = load(file)
	if parts.size() == 3:
		var list: Variant = target.get(parts[0])
		target = null
		if list is Array:
			for item: Object in list:
				if str(item.get("id")) == parts[1]:
					target = item
	if target == null or target.get(parts[-1]) == null:
		return []
	return [target, parts[-1]]
