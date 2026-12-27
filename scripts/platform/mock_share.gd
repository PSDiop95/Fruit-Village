class_name MockShare
extends RefCounted
## Faux module Android de partage (tests, captures sur PC) : mêmes méthodes et
## même signal que addons/fruit_share. Retient ce qui aurait été envoyé.

signal clip_finished(path: String, ok: bool)

var shared: Array[Dictionary] = []
var clips: Array[Dictionary] = []
var ok: bool = true
## Fichier d'images reçu par le dernier encodage.
var frames := PackedByteArray()


func share_file(path: String, mime: String, text: String, title: String) -> bool:
	shared.append({"path": path, "mime": mime, "text": text, "title": title,
		"exists": FileAccess.file_exists(path)})
	return ok


func encode_clip(frames_path: String, out_path: String, w: int, h: int, fps: int, bitrate: int) -> void:
	frames = FileAccess.get_file_as_bytes(frames_path)
	clips.append({"out": out_path, "size": Vector2i(w, h), "fps": fps, "bitrate": bitrate})
	clip_finished.emit(out_path, ok)
