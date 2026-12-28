class_name ShareService
extends RefCounted
## Partage natif, toujours demandé par le joueur.
## - Android : feuille de partage (addons/fruit_share), image ou clip + texte.
## - iPhone : feuille de partage (addons/fruit_share/ios), image + texte.
## - Module absent : WhatsApp s'ouvre avec le texte seul.
## - PC : fichier gardé dans user://share/, texte dans le presse-papiers.

## Feuille de partage ouverte / WhatsApp ouvert (texte) / enregistré / échec.
const SHEET := &"sheet"
const TEXT := &"text"
const SAVED := &"saved"
const FAILED := &"failed"

const DIR := "user://share"
const WHATSAPP := "https://wa.me/?text="

## Tests : remplace le module Android / l'ouverture d'un lien / le système.
static var fake_native: Object
static var fake_open: Callable
static var fake_os: String = ""
static var fake_ios_outbox: String = ""


static func native() -> Object:
	if fake_native:
		return fake_native
	return Engine.get_singleton(&"FruitShare") if Engine.has_singleton(&"FruitShare") else null


static func _os() -> String:
	return fake_os if fake_os != "" else OS.get_name()


## iPhone : dossier surveillé par le module natif (vide : module absent).
static func ios_outbox() -> String:
	if _os() != "iOS":
		return ""
	return fake_ios_outbox if fake_ios_outbox != "" else OS.get_environment("fruit_share_ios_outbox")


## Une image peut partir (ou être gardée sur PC) : sinon, texte seulement.
static func sends_files() -> bool:
	return native() != null or ios_outbox() != "" or not _os() in ["Android", "iOS"]


static func share_image(image: Image, text: String, file_name: String, item: String) -> StringName:
	if not sends_files() or image == null or image.is_empty():
		return share_text(text, item)
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := "%s/%s.png" % [DIR, file_name]
	if image.save_png(path) != OK:
		return _log(item, FAILED)
	return share_file(path, "image/png", text, item)


static func share_file(path: String, mime: String, text: String, item: String) -> StringName:
	var n := native()
	if n:
		var ok: bool = n.call(&"share_file", ProjectSettings.globalize_path(path), mime, text, "Fruit Village")
		return _log(item, SHEET if ok else FAILED)
	var outbox := ios_outbox()
	if outbox != "":
		return _log(item, SHEET if _post_ios(outbox, path, text) else FAILED)
	DisplayServer.clipboard_set(text)
	return _log(item, SAVED)


## Écrit la demande puis la renomme : le module ne lit jamais un fichier partiel.
static func _post_ios(outbox: String, path: String, text: String) -> bool:
	var tmp := outbox.path_join("request.tmp")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"path": ProjectSettings.globalize_path(path), "text": text}))
	f.close()
	return DirAccess.rename_absolute(tmp, outbox.path_join("request.json")) == OK


static func share_text(text: String, item: String) -> StringName:
	var url := WHATSAPP + text.uri_encode()
	var err: int = fake_open.call(url) if fake_open.is_valid() else OS.shell_open(url)
	return _log(item, TEXT if err == OK else FAILED)


static func _log(item: String, result: StringName) -> StringName:
	Analytics.log_event(&"share", {"item": item, "result": String(result)})
	return result


## Phrase affichée au joueur (vide : une autre application a pris la main).
static func status_key(result: StringName) -> String:
	return {SAVED: "SHARE_SAVED", FAILED: "SHARE_FAILED"}.get(result, "")
