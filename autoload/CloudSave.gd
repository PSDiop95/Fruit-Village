extends Node
## Autoload CloudSave (V2-4) : sauvegarde en ligne. Règles : SaveMerge.
## - toujours LIRE avant d'écrire : un envoi remplace ce qui est en ligne ;
## - une lecture en erreur ou sans réponse n'écrit jamais rien ;
## - une sauvegarde en ligne plus récente que le jeu, ou abîmée, n'est jamais
##   remplacée sans que le joueur le demande ;
## - la partie locale n'est remplacée qu'à l'écran titre, après copie de secours.

signal changed
## La partie locale vient d'être remplacée (l'écran titre se reconstruit).
signal restored

enum State { OFF, IDLE, WORKING, CONFLICT, NEWER, DAMAGED, FAILED }

var state: State = State.OFF
## Écran titre affiché : seul moment où la partie peut être remplacée.
var at_title: bool = false
## Partie en ligne en attente du choix du joueur (CONFLICT).
var remote: Dictionary = {}
var clock := MetaClock.new()

## État propre à l'appareil : dernière version commune, son empreinte, ancêtres.
var _rev: String = ""
var _print: String = ""
var _seen: Array = []
var _last_sync: int = 0

var _serial: int = 0
var _last_try: int = -1000000
var _pending: Dictionary = {}
## Le joueur a demandé de remplacer une sauvegarde en ligne abîmée.
var _force: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveManager.register_system("cloud", self)
	Social.changed.connect(_on_social)


func save_state() -> Dictionary:
	return {"rev": _rev, "print": _print, "seen": _seen.duplicate(), "last_sync": _last_sync}


func load_state(d: Dictionary) -> void:
	_rev = str(d.get("rev", ""))
	_print = str(d.get("print", ""))
	_seen = SaveMerge.push_all([], d.get("seen", []) if d.get("seen", []) is Array else [])
	_last_sync = maxi(int(d.get("last_sync", 0)), 0)


func last_sync() -> int:
	return _last_sync


func _on_social() -> void:
	if not Social.cloud_ready():
		_serial += 1
		_pending.clear()
		remote.clear()
		_enter(State.OFF)
	elif state == State.OFF:
		_enter(State.IDLE)
		sync()


## Synchronisation automatique (retour au titre, fin de partie), espacée.
func autosync() -> void:
	if Time.get_ticks_msec() - _last_try >= int(Social.config.sync_interval * 1000.0):
		sync()


## Lit la version en ligne, puis décide (SaveMerge.plan).
func sync() -> bool:
	if not Social.cloud_ready() or SaveManager.writes_blocked or state in [State.WORKING, State.CONFLICT]:
		return false
	_last_try = Time.get_ticks_msec()
	_enter(State.WORKING)
	_watch()
	Social.provider.read_save()
	return true


## Pas de réponse dans le délai : abandon, rien n'est écrit.
func _watch() -> void:
	_serial += 1
	var serial := _serial
	get_tree().create_timer(Social.config.request_timeout, true, false, true).timeout.connect(func() -> void:
		if serial == _serial and state == State.WORKING:
			_pending.clear()
			_force = false
			_done(State.FAILED, "timeout"))


func on_read(result: SocialProvider.Read, text: String) -> void:
	if state != State.WORKING or not _pending.is_empty():
		return  # réponse tardive d'une demande abandonnée
	_serial += 1
	var force := _force
	_force = false
	var local := SaveManager.export_data()
	match result:
		SocialProvider.Read.ERROR:
			_done(State.FAILED, "offline")
			return
		SocialProvider.Read.ABSENT:
			if SaveMerge.is_blank(local):
				_done(State.IDLE, "blank")
			else:
				_upload(local)
			return
	var file := SaveCodec.decode(text)
	match file["status"]:
		SaveCodec.Status.OK, SaveCodec.Status.MIGRATED:
			pass
		SaveCodec.Status.FUTURE:
			_done(State.NEWER, "newer")
			return
		_:
			if force:
				_upload(local)
			else:
				_done(State.DAMAGED, "damaged")
			return
	var data: Dictionary = file["data"]
	match SaveMerge.plan(local, data, save_state()):
		SaveMerge.Plan.NOTHING:
			_adopt(data)
			_done(State.IDLE, "same")
		SaveMerge.Plan.UPLOAD:
			_upload(local)
		SaveMerge.Plan.TAKE_REMOTE:
			if _can_replace():
				_install(data, local, data)
			else:
				_last_try = -1000000  # dès le retour au titre
				_done(State.IDLE, "later")
		SaveMerge.Plan.CONFLICT:
			remote = data
			_done(State.CONFLICT, "conflict")


## Choix du joueur : garder cet appareil (true) ou la partie en ligne.
func resolve(keep_local: bool) -> void:
	if state != State.CONFLICT or not _can_replace():
		return
	var local := SaveManager.export_data()
	var data := remote
	remote = {}
	_install(local if keep_local else data, data if keep_local else local, data)
	Analytics.log_event(&"cloud_choice", {"local": keep_local})
	if state == State.IDLE:
		sync()


## Remplace une sauvegarde en ligne abîmée, à la demande du joueur.
func overwrite_damaged() -> void:
	if state == State.DAMAGED:
		_force = true
		if not sync():
			_force = false


func _can_replace() -> bool:
	return at_title and IAP.buying == &"" and not SaveManager.writes_blocked


## Installe `base` complétée par `other` ; `online` : ce qui est en ligne.
func _install(base: Dictionary, other: Dictionary, online: Dictionary) -> void:
	var local := SaveManager.export_data()
	var data := SaveMerge.combine(base, other, IAP.config, Wallet.core.max_balance)
	_adopt(online)
	var next := SaveMerge.incoming(data, local)
	next["systems"]["cloud"] = save_state()
	if SaveManager.replace_data(next):
		_done(State.IDLE, "restored")
	else:
		_done(State.FAILED, "write")
	restored.emit()


## La version en ligne devient notre dernière version commune.
func _adopt(data: Dictionary) -> void:
	_rev = str(SaveMerge.section(data, "cloud").get("rev", ""))
	_print = SaveMerge.fingerprint(data)
	_seen = SaveMerge.ancestors(_seen, data)
	_last_sync = clock.now()
	SaveManager.request_save()


func _upload(local: Dictionary) -> void:
	var rev := Crypto.new().generate_random_bytes(8).hex_encode()
	# Mémorisée avant l'envoi : même sans réponse, elle sera reconnue plus tard.
	_seen = SaveMerge.push_all(_seen, [rev])
	SaveManager.request_save()
	var now := clock.now()
	_pending = {"rev": rev, "print": SaveMerge.fingerprint(local)}
	var text := SaveCodec.encode(SaveMerge.outgoing(local, rev, _seen, now))
	var s := SaveMerge.summary(local)
	_watch()
	Social.provider.write_save(text, s["xp"],
		Loc.f("CLOUD_DESCRIPTION", [Progression.core.level_for_xp(s["xp"]), s["coins"]]))


func on_written(ok: bool) -> void:
	if state != State.WORKING or _pending.is_empty():
		return
	_serial += 1
	var p := _pending
	_pending = {}
	if not ok:
		_done(State.FAILED, "write")
		return
	_rev = p["rev"]
	_print = p["print"]
	_last_sync = clock.now()
	SaveManager.request_save()
	_done(State.IDLE, "uploaded")


func _done(s: State, result: String) -> void:
	Analytics.log_event(&"cloud_sync", {"result": result})
	_enter(s)


func _enter(s: State) -> void:
	state = s
	changed.emit()
