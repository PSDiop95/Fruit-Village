class_name EvolutionStrip
extends Control
## Échelle des 11 fruits (V2-5) : en couleur ceux de la partie, en silhouette
## ceux jamais atteints ; le prochain à découvrir bat doucement. Remplace le
## texte « Prochain : atteins … ». Icônes : tools/render_fruit_icons.gd.

const DIR := "res://assets/ui/fruits/%d.png"
const PAD := 16.0
const SEEN := Color(1, 1, 1, 0.62)
const UNKNOWN := Color(0.06, 0.03, 0.02, 0.6)

var game: Game
var icons: Array[TextureRect] = []
## Prochain fruit à atteindre (-1 : tous atteints).
var target: int = -1
var _reached: int = -1
var _time: float = 0.0


func bind(g: Game) -> void:
	game = g
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for rank in g.catalog.max_rank() + 1:
		var t := TextureRect.new()
		t.texture = load(DIR % rank)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(t)
		icons.append(t)
	resized.connect(_layout)
	g.fruit_discovered.connect(func(_r: int) -> void: refresh())
	g.dropped.connect(func(_f: Fruit) -> void: refresh())
	_layout()
	refresh()


func _layout() -> void:
	var n := icons.size()
	var step := (size.x - PAD * 2.0) / maxi(n, 1)
	for i in n:
		# Du plus petit au plus gros, comme les fruits.
		var px := lerpf(step * 0.8, step * 1.12, float(i) / maxi(n - 1, 1))
		icons[i].size = Vector2(px, px)
		icons[i].pivot_offset = icons[i].size * 0.5
		icons[i].position = Vector2(PAD + step * (i + 0.5) - px * 0.5, (size.y - px) * 0.5)
	queue_redraw()


func refresh() -> void:
	var now := game.max_rank_reached
	if now == _reached:
		return
	var grown := _reached >= 0 and now > _reached
	_reached = now
	var best := maxi(SaveManager.best_rank, now)
	target = best + 1 if best < icons.size() - 1 else -1
	for i in icons.size():
		icons[i].self_modulate = Color.WHITE if i <= now else (SEEN if i <= best else UNKNOWN)
		icons[i].scale = Vector2.ONE
	if grown:
		var tw := create_tween().set_ignore_time_scale(true)
		tw.tween_property(icons[now], "scale", Vector2.ONE * 1.5, 0.12)
		tw.tween_property(icons[now], "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC) \
			.set_ease(Tween.EASE_OUT)
	queue_redraw()


func _process(delta: float) -> void:
	if target < 0:
		return
	_time += delta
	icons[target].scale = Vector2.ONE * (1.06 + 0.08 * sin(_time * 4.0))


func _draw() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiTheme.INK, 0.62)
	sb.set_corner_radius_all(999)
	sb.set_border_width_all(4)
	sb.border_color = Color(UiTheme.CREAM, 0.85)
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	if game == null or icons.is_empty():
		return
	var step := (size.x - PAD * 2.0) / icons.size()
	# Avancée de la partie : fond doré jusqu'au plus gros fruit créé.
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(UiTheme.WAX_YELLOW, 0.5)
	fill.set_corner_radius_all(999)
	draw_style_box(fill, Rect2(7, 7, PAD - 7 + step * (_reached + 1), size.y - 14))
	if target >= 0:
		var c := Vector2(PAD + step * (target + 0.5), size.y * 0.5)
		draw_arc(c, size.y * 0.43, 0, TAU, 40, UiTheme.WAX_YELLOW, 5.0, true)
