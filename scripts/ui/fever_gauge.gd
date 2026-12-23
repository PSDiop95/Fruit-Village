class_name FeverGauge
extends Control
## Jauge de Fièvre : tambour sabar cerclé d'un anneau qui se remplit à chaque
## fusion ; pendant la Fièvre, l'anneau se vide et « x2 » s'affiche.

const PX := 176.0
const CHARGE := Color("ff9b1a")
const HOT := Color("ff4d14")

var game: Game
var _icon: TextureRect
var _mult: Label
var _shown: float = 0.0
var _time: float = 0.0
var _kick: float = 0.0


func bind(g: Game) -> void:
	game = g
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(PX, PX)
	pivot_offset = size * 0.5
	_icon = TextureRect.new()
	_icon.texture = load("res://assets/ui/icons/tambour.png")
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.size = Vector2(PX, PX) * 0.6
	_icon.position = (size - _icon.size) * 0.5
	_icon.pivot_offset = _icon.size * 0.5
	add_child(_icon)
	_mult = MetaUi.outlined("x%d" % g.fever.config.points_multiplier, 64, UiTheme.WAX_YELLOW, 20)
	_mult.position = Vector2(PX * 0.52, PX * 0.5)
	_mult.visible = false
	add_child(_mult)
	g.merged.connect(func(_r: int, _p: Vector3, _pts: int, _c: int) -> void: _kick = 1.0)
	g.fever_started.connect(func() -> void: _mult.visible = true)
	g.fever_ended.connect(func() -> void: _mult.visible = false)


func _process(delta: float) -> void:
	if game == null:
		return
	var dt := delta / maxf(Engine.time_scale, 0.01)
	_time += dt
	_kick = move_toward(_kick, 0.0, dt * 4.0)
	var active := game.fever.is_active()
	var target := game.fever.ratio()
	_shown = target if active else lerpf(_shown, target, 1.0 - exp(-10.0 * dt))
	var hot := active or _shown > 0.8
	var s := 1.0 + 0.16 * _kick + (0.06 * sin(_time * (16.0 if active else 9.0)) if hot else 0.0)
	_icon.scale = Vector2(s, 2.0 - s) if hot else Vector2.ONE * s
	_mult.rotation = 0.08 * sin(_time * 12.0)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := PX * 0.42
	if game.fever.is_active():
		for i in 10:
			var a := TAU * i / 10.0 + _time * 1.4
			var d := Vector2.from_angle(a)
			var n := d.orthogonal()
			draw_colored_polygon(PackedVector2Array([c + d * r * 1.05 + n * 12.0, c + d * r * 1.05 - n * 12.0,
				c + d * r * (1.5 + 0.1 * sin(_time * 10.0 + i))]), Color(1.0, 0.78, 0.15, 0.85))
	draw_circle(c, r + 14.0, UiTheme.INK)
	draw_circle(c, r + 6.0, Color("5a3a20"))
	draw_circle(c, r - 10.0, UiTheme.CREAM)
	if _shown > 0.004:
		draw_arc(c, r - 2.0, -PI * 0.5, -PI * 0.5 + TAU * _shown, 48,
			HOT if game.fever.is_active() else CHARGE.lerp(HOT, _shown), 16.0, true)
