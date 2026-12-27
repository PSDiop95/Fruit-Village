class_name ClipRecorder
extends Node
## Clip du Moment Baobab : petites images de l'écran, prises sans bloquer le
## jeu (lecture asynchrone de la carte graphique), puis MP4 encodé par le
## module Android. Ne tourne que si deux Pains de singe sont dans le panier.
## Sans module (PC, iPhone) ou sans Vulkan : aucun clip, aucun coût.

signal changed

enum State { IDLE, RECORDING, ENCODING, READY, FAILED }

const LOGO := "res://assets/branding/fruit-village-logo.png"
const FRAMES_PATH := "user://share/clip.frames"
const OUT_PATH := "user://share/fruit_village_baobab.mp4"
## Images en attente de la carte graphique : au-delà, on saute.
const MAX_PENDING := 3
const POLL := 0.25

## Captures et tests : enregistre même sans module natif.
static var force: bool = false

var state: State = State.IDLE
var config: ShareConfig = preload("res://data/share.tres")
var core: ClipCore
var clip_size: Vector2i
var _game: Game
var _vp: SubViewport
var _rd: RenderingDevice
var _time: float = 0.0
var _poll: float = 0.0
var _armed: bool = false
var _pending: int = 0
var _tasks: Array[int] = []


func setup(game: Game) -> void:
	_game = game
	_rd = RenderingServer.get_rendering_device()
	set_process(is_supported())
	if is_supported():
		game.top_merge.connect(func(_p: Vector3) -> void: _on_top_merge())
		var n := ShareService.native()
		if n and n.has_signal(&"clip_finished"):
			n.connect(&"clip_finished", _on_encoded, CONNECT_DEFERRED)


func is_supported() -> bool:
	if not config.clip_enabled or _rd == null or DisplayServer.get_name() == "headless":
		return false
	# Pas de has_method() : faux sur un module Android même quand la méthode
	# existe (vérifié sur Galaxy A23, voir FirebaseAnalytics).
	return force or ShareService.native() != null


func has_clip() -> bool:
	return state == State.READY


func path() -> String:
	return OUT_PATH if has_clip() else ""


func _process(delta: float) -> void:
	# Temps réel : le ralenti de la fusion se voit dans le clip.
	_time += minf(delta / maxf(Engine.time_scale, 0.01), 0.25)
	if state == State.ENCODING:
		return
	if state != State.RECORDING:
		_poll -= delta
		if _poll <= 0.0:
			_poll = POLL
			_set_armed(_two_top_fruits())
	if not _armed:
		return
	if core.is_done(_time):
		_finish()
	elif _pending < MAX_PENDING:
		var f := core.tick(_time)
		if f:
			_grab(f)


func _two_top_fruits() -> bool:
	var n := 0
	for f in _game.fruits():
		if _game.catalog.is_top(f.rank):
			n += 1
	return n >= 2


func _set_armed(on: bool) -> void:
	if on == _armed:
		return
	_armed = on
	if on:
		core = ClipCore.new(config)
		core._next = _time
		_build_viewport()


## Nouveau Moment Baobab : il remplace le clip précédent de la partie.
func _on_top_merge() -> void:
	if state == State.RECORDING or state == State.ENCODING:
		return
	_set_armed(true)
	core.mark(_time)
	state = State.RECORDING
	changed.emit()


# ---------------------------------------------------------------- Images

func _build_viewport() -> void:
	if _vp:
		return
	var screen := get_viewport().get_visible_rect().size
	clip_size = ClipCore.clip_size(screen, config.clip_width)
	_vp = SubViewport.new()
	_vp.size = clip_size
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var tex := TextureRect.new()
	tex.texture = get_viewport().get_texture()
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# Même forme que l'écran à 2 % près (multiples de 16).
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	tex.size = Vector2(clip_size)
	_vp.add_child(tex)
	var logo := TextureRect.new()
	logo.texture = load(LOGO)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.size = Vector2(clip_size.x * 0.34, clip_size.x * 0.27)
	logo.position = Vector2((clip_size.x - logo.size.x) * 0.5, clip_size.y - logo.size.y - 6.0)
	_vp.add_child(logo)


func _grab(f: ClipCore.Frame) -> void:
	_pending += 1
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var tex := RenderingServer.texture_get_rd_texture(_vp.get_texture().get_rid())
	if not tex.is_valid() or _rd.texture_get_data_async(tex, 0, _on_pixels.bind(f)) != OK:
		_pending -= 1


func _on_pixels(raw: PackedByteArray, f: ClipCore.Frame) -> void:
	var size := clip_size
	var quality := config.clip_jpeg_quality
	_tasks.append(WorkerThreadPool.add_task(func() -> void:
		var jpg := PackedByteArray()
		if raw.size() == size.x * size.y * 4:
			var img := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, raw)
			img.convert(Image.FORMAT_RGB8)
			jpg = img.save_jpg_to_buffer(quality)
		_store.call_deferred(f, jpg), false, "Clip"))


func _store(f: ClipCore.Frame, jpg: PackedByteArray) -> void:
	f.data = jpg
	_pending -= 1
	_tasks = _tasks.filter(func(id: int) -> bool:
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			return false
		return true)


# ---------------------------------------------------------------- Vidéo

func _finish() -> void:
	if _pending > 0 and _time < core.marked_at + config.clip_seconds + 2.0:
		return  # dernières images encore en route
	_armed = false
	var list := core.ready_frames()
	core.frames.clear()
	if list.size() < config.clip_fps:
		_end(State.FAILED)
		return
	state = State.ENCODING
	changed.emit()
	# Quelques Mo : écrits hors du fil du jeu, la partie continue.
	_tasks.append(WorkerThreadPool.add_task(func() -> void:
		DirAccess.make_dir_recursive_absolute(ShareService.DIR)
		var f := FileAccess.open(FRAMES_PATH, FileAccess.WRITE)
		var ok := f != null and f.store_buffer(ClipCore.pack(list))
		if f:
			f.close()
		_encode.call_deferred(ok), false, "Clip"))


func _encode(written: bool) -> void:
	var n := ShareService.native()
	if not written or n == null:
		_end(State.FAILED)
		return
	n.call(&"encode_clip", ProjectSettings.globalize_path(FRAMES_PATH),
		ProjectSettings.globalize_path(OUT_PATH), clip_size.x, clip_size.y, config.clip_fps, config.clip_bitrate)


func _on_encoded(_path: String, ok: bool) -> void:
	if state == State.ENCODING:
		_end(State.READY if ok else State.FAILED)


func _end(s: State) -> void:
	state = s
	if FileAccess.file_exists(FRAMES_PATH):
		DirAccess.remove_absolute(FRAMES_PATH)
	changed.emit()


func _exit_tree() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()
