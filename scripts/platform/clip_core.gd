class_name ClipCore
extends RefCounted
## Clip du Moment Baobab, logique pure : quelles images garder. Avant la fusion,
## une mémoire tournante de `before` secondes ; après, le reste de la durée.

class Frame extends RefCounted:
	var time: float
	## JPEG ; vide tant que l'image n'est pas revenue de la carte graphique.
	var data := PackedByteArray()


var seconds: float
var before: float
var fps: int
var frames: Array[Frame] = []
var marked_at: float = -1.0
var _next: float = 0.0


func _init(cfg: ShareConfig) -> void:
	fps = maxi(cfg.clip_fps, 1)
	seconds = maxf(cfg.clip_seconds, 1.0)
	before = clampf(cfg.clip_before, 0.0, seconds - 0.5)


## Nouvelle image à prendre à l'instant `now`, ou null si c'est trop tôt / fini.
func tick(now: float) -> Frame:
	if is_done(now) or now + 0.0001 < _next:
		return null
	# Rythme régulier, sans rattraper un retard par une rafale.
	_next = maxf(_next + 1.0 / fps, now)
	var f := Frame.new()
	f.time = now
	frames.append(f)
	if marked_at < 0.0:
		_drop_before(now - before)
	return f


## La fusion a lieu maintenant (une seule par clip).
func mark(now: float) -> void:
	if marked_at < 0.0:
		marked_at = now
		_drop_before(now - before)


func is_done(now: float) -> bool:
	return marked_at >= 0.0 and now >= marked_at + seconds - before


func _drop_before(t: float) -> void:
	while not frames.is_empty() and frames[0].time < t - 0.0001:
		frames.pop_front()


## Images reçues, dans l'ordre.
func ready_frames() -> Array[Frame]:
	return frames.filter(func(f: Frame) -> bool: return not f.data.is_empty())


## Fichier lu par ClipEncoder.java. Par image : instant en ms depuis la première,
## taille (deux entiers 32 bits gros-boutistes), JPEG. L'instant réel garde la
## bonne vitesse même si des images ont sauté.
static func pack(list: Array[Frame]) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	for f in list:
		b.put_u32(roundi((f.time - list[0].time) * 1000.0))
		b.put_u32(f.data.size())
		b.put_data(f.data)
	return b.data_array


## Taille du clip : même forme que l'écran, multiples de 16 (codecs vidéo).
static func clip_size(screen: Vector2, width: int) -> Vector2i:
	var w := maxi(int(round(width / 16.0)), 4) * 16
	var ratio := clampf(screen.y / maxf(screen.x, 1.0), 1.0, 2.4)
	return Vector2i(w, int(round(w * ratio / 16.0)) * 16)
