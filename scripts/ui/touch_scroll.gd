class_name TouchScroll
extends ScrollContainer
## Liste défilante au doigt, même quand ses lignes sont des boutons ou des
## panneaux (qui captent le toucher et bloquaient le ScrollContainer natif).
## Le glisser est suivi dans _input (avant l'interface) : au-delà de DEADZONE,
## la liste défile, le relâcher est intercepté et rendu au bouton touché hors
## de sa zone (aucun tap déclenché par un défilement). Inertie au lâcher.

const DEADZONE := 24.0
## Décélération de l'inertie (px/s²) et vitesse maximale (px/s).
const FRICTION := 5200.0
const MAX_SPEED := 9000.0

var dragging: bool = false
var _pressed: bool = false
var _start := Vector2.ZERO
var _start_scroll: float = 0.0
var _last_y: float = 0.0
var _last_t: float = 0.0
var _velocity: float = 0.0
var _scroll_f: float = 0.0
var _synthetic: bool = false


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Glisser natif coupé : c'est ce script qui suit le doigt.
	scroll_deadzone = 100000


func _input(event: InputEvent) -> void:
	if _synthetic or not is_visible_in_tree():
		return
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_press(mb)
		elif _pressed:
			_release(mb)
		return
	var mm := event as InputEventMouseMotion
	if mm and _pressed and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_move(mm)


func _press(mb: InputEventMouseButton) -> void:
	var local := (make_input_local(mb) as InputEventMouseButton).position
	if not Rect2(Vector2.ZERO, size).has_point(local):
		return
	_pressed = true
	dragging = false
	_velocity = 0.0
	_start = mb.position
	_start_scroll = float(scroll_vertical)
	_scroll_f = _start_scroll
	_last_y = mb.position.y
	_last_t = _now()


func _move(mm: InputEventMouseMotion) -> void:
	if not dragging:
		if absf(mm.position.y - _start.y) < DEADZONE:
			return
		dragging = true
		scroll_started.emit()
	var now := _now()
	var dt := maxf(now - _last_t, 0.001)
	var inst := -(mm.position.y - _last_y) / dt
	_velocity = clampf(lerpf(_velocity, inst, 0.5), -MAX_SPEED, MAX_SPEED)
	_last_y = mm.position.y
	_last_t = now
	_scroll_f = _start_scroll - (mm.position.y - _start.y)
	scroll_vertical = int(_scroll_f)
	get_viewport().set_input_as_handled()


func _release(mb: InputEventMouseButton) -> void:
	_pressed = false
	if not dragging:
		return
	dragging = false
	if _now() - _last_t > 0.08:
		_velocity = 0.0
	# Le bouton qui a reçu l'appui reçoit son relâcher hors de sa zone : il
	# revient à l'état normal sans émettre « pressed ».
	get_viewport().set_input_as_handled()
	var away := mb.duplicate() as InputEventMouseButton
	away.position = Vector2(-100000, -100000)
	away.global_position = away.position
	_synthetic = true
	get_viewport().push_input(away)
	_synthetic = false
	scroll_ended.emit()


func _process(delta: float) -> void:
	if _pressed or is_zero_approx(_velocity):
		return
	_scroll_f = clampf(_scroll_f + _velocity * delta, 0.0, _max_scroll())
	scroll_vertical = int(_scroll_f)
	var dec := FRICTION * delta
	_velocity = 0.0 if absf(_velocity) <= dec else _velocity - signf(_velocity) * dec
	if _scroll_f <= 0.0 or _scroll_f >= _max_scroll():
		_velocity = 0.0


func _max_scroll() -> float:
	var bar := get_v_scroll_bar()
	return maxf(bar.max_value - bar.page, 0.0)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
