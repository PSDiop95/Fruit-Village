class_name Mascot
extends Node3D
## Mascotte : le compagnon choisi (singe par défaut) et sa tenue, assis sur le coin du cadre du
## panier, ou sur le djembé du menu (`hero`). Purement visuel : n'écoute que
## les signaux de Game (aucune logique de jeu ici).
## Visage modelé : iris qui suivent la visée, paupières, sourcils, trois bouches.
## Réactions : regarde la visée, hoche la tête au lâcher, fait la fête sur les
## gros combos / grosses fusions, danse au Baobab, s'étonne d'un nouveau
## fruit, a peur près de la ligne, boude au game over.
## Réglages : groupe « Mascotte » de data/visual.tres.

enum Mood { IDLE, CHEER, PARTY, SURPRISE, FEAR, SAD, WAVE }
const FACE_PARTS := ["eyes", "lids", "brows", "mouth_smile", "mouth_open", "mouth_sad"]
const MOUTHS := ["mouth_smile", "mouth_open", "mouth_sad"]
## Course des iris (m, repère du modèle) et des sourcils.
const EYE_TRAVEL := Vector2(0.024, 0.014)
const BROW_UP := 0.035

var config: VisualConfig
var mood: Mood = Mood.IDLE

var _juice_cfg: JuiceConfig
var _game: Game
var _model: Node3D
var _parts: Dictionary = {}  # nom -> Node3D
var _meshes: Array[MeshInstance3D] = []
var _plain_material: ShaderMaterial
## Menu : salue de temps en temps.
var hero: bool = false
var _wave_left: float = 5.0
var _t: float = 0.0
var _mood_t: float = 0.0
var _mood_len: float = 0.0
var _intensity: float = 1.0
var _nod_t: float = 1.0
var _fear: bool = false
var _over: bool = false
var _blink_left: float = 3.0
var _blink_t: float = 1.0
# Pose courante (lissée vers la pose cible)
var _pose: Dictionary = {}
var _mat: Material
var companion_id: StringName = &""
var outfit_id: StringName = &""
## Suit le choix du joueur (faux : aperçu d'un animal ou d'une tenue précis).
var _follow: bool = true
var _look: Vector2 = Vector2.ZERO
var _glance: Vector2 = Vector2.ZERO
var _glance_left: float = 2.0


## Crée la mascotte si le modèle existe (null sinon). Sans précision : le
## compagnon et la tenue choisis par le joueur.
static func create(cfg: VisualConfig, juice_cfg: JuiceConfig, companion: StringName = &"",
		outfit: StringName = &"") -> Mascot:
	if cfg.mascot_model.is_empty() or not ResourceLoader.exists(cfg.mascot_model):
		return null
	var m := Mascot.new()
	m.name = "Mascot"
	m.config = cfg
	m._juice_cfg = juice_cfg
	m._follow = companion == &"" and outfit == &""
	m.companion_id = companion if companion != &"" else Companions.companion().id
	m.outfit_id = outfit if outfit != &"" else Companions.outfit().id
	m._build()
	return m


func _ready() -> void:
	if _follow:
		Companions.changed.connect(_on_companion_changed)


func _on_companion_changed() -> void:
	set_look(Companions.companion().id, Companions.outfit().id)


func _build() -> void:
	position = config.mascot_position
	scale = Vector3.ONE * config.mascot_scale
	_build_model()


## Change d'animal ou de tenue sur place.
func set_look(companion: StringName, outfit: StringName) -> void:
	if companion == companion_id and outfit == outfit_id:
		return
	companion_id = companion
	outfit_id = outfit
	if _model:
		_model.free()
	_parts.clear()
	_meshes.clear()
	_build_model()
	if _mat:
		use_material(_mat)


func _build_model() -> void:
	var def := Companions.config.get_companion(companion_id)
	var path := def.model if def and ResourceLoader.exists(def.model) else config.mascot_model
	_model = (load(path) as PackedScene).instantiate() as Node3D
	add_child(_model)
	_wear(outfit_id)
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.set_instance_shader_parameter(&"outline_radial", 0.0)
		_meshes.append(m)
	apply_quality(FruitModels.quality)
	for part in ["head", "arm_l", "arm_r", "leg_l", "leg_r", "tail"]:
		var n := _model.find_child(part, true, false) as Node3D
		if n:
			_parts[part] = n
	# Traits du visage : même pivot que la tête, qu'ils suivent.
	var head: Node3D = _parts.get("head", _model)
	for part in FACE_PARTS:
		var n := _model.find_child(part, true, false) as Node3D
		if n:
			n.owner = null
			n.reparent(head, false)
			n.transform = Transform3D.IDENTITY
			_parts[part] = n
	_set_mouth("mouth_smile")
	_set_closed(false)


## Coiffe sur la tête, gilet sur le corps (repères : pivots du modèle).
func _wear(outfit: StringName) -> void:
	var path := Companions.config.outfit_model
	if not ResourceLoader.exists(path):
		return
	var all := (load(path) as PackedScene).instantiate()
	for pair in [["hat_", "head"], ["vest_", "body"]]:
		var piece := all.find_child(pair[0] + String(outfit), true, false) as MeshInstance3D
		var on := _model.find_child(pair[1], true, false) as Node3D
		if piece and on:
			var mi := MeshInstance3D.new()
			mi.name = piece.name
			mi.mesh = piece.mesh
			on.add_child(mi)
	all.free()


## Matériau toon des fruits ; sans contour sous mascot_outline_min_quality.
func apply_quality(level: int) -> void:
	var mat := FruitModels.fruit_material()
	if level < config.mascot_outline_min_quality:
		_plain_material = mat.duplicate() as ShaderMaterial
		_plain_material.next_pass = null
		mat = _plain_material
	for m in _meshes:
		m.material_override = mat


## Scène à éclairage propre (village) : son matériau à la place de celui des fruits.
func use_material(mat: Material) -> void:
	_mat = mat
	for m in _meshes:
		m.material_override = mat


## Écran court (16:9) : plus petite, pour rester sous le HUD.
func fit(view: Vector2) -> void:
	var tall := clampf((view.y / maxf(view.x, 1.0) - 16.0 / 9.0) / (19.5 / 9.0 - 16.0 / 9.0), 0.0, 1.0)
	scale = Vector3.ONE * lerpf(config.mascot_scale_short, config.mascot_scale, tall)


func bind(game: Game) -> void:
	_game = game
	game.dropped.connect(func(_f: Fruit) -> void: _nod_t = 0.0)
	game.merged.connect(_on_merged)
	if game.powerups:
		game.powerups.ability_used.connect(func(_d: CompanionDef) -> void: react(Mood.PARTY))
	game.top_merge.connect(func(_p: Vector3) -> void: react(Mood.PARTY))
	game.fruit_discovered.connect(func(rank: int) -> void:
		if rank > SaveManager.best_rank:
			react(Mood.SURPRISE))
	game.danger_changed.connect(func(_r: float, state: DangerMonitor.State) -> void:
		_fear = state != DangerMonitor.State.SAFE)
	game.game_over.connect(func(_s: int, _m: int, _r: bool) -> void:
		_over = true
		mood = Mood.SAD)


func _on_merged(rank_created: int, _pos: Vector3, _points: int, combo: int) -> void:
	if combo >= config.mascot_cheer_combo or rank_created >= config.mascot_cheer_rank:
		react(Mood.CHEER, 1.0 + 0.2 * maxi(combo - config.mascot_cheer_combo, 0))


## Déclenche une réaction minutée (ignorée si une réaction plus forte joue).
func react(m: Mood, intensity: float = 1.0) -> void:
	if _over:
		return
	if mood == Mood.PARTY and m != Mood.PARTY and _mood_t < _mood_len:
		return
	mood = m
	_mood_t = 0.0
	_intensity = minf(intensity, 2.0)
	match m:
		Mood.CHEER: _mood_len = config.mascot_cheer_time
		Mood.PARTY: _mood_len = config.mascot_party_time
		Mood.SURPRISE: _mood_len = config.mascot_surprise_time
		Mood.WAVE: _mood_len = config.mascot_wave_time
		_: _mood_len = 0.0


## Humeur effective (réaction minutée, sinon peur, sinon repos).
func current_mood() -> Mood:
	if _over:
		return Mood.SAD
	if mood in [Mood.CHEER, Mood.PARTY, Mood.SURPRISE, Mood.WAVE] and _mood_t < _mood_len:
		return mood
	return Mood.FEAR if _fear else Mood.IDLE


func _process(delta: float) -> void:
	# Temps réel : la mascotte ne fige pas pendant le hit-stop.
	var dt := clampf(delta / maxf(Engine.time_scale, 0.0001), 0.0, 0.1)
	_t += dt
	_mood_t += dt
	_nod_t += dt / maxf(config.mascot_nod_time, 0.01)
	if hero:
		_wave_left -= dt
		if _wave_left <= 0.0 and current_mood() == Mood.IDLE:
			_wave_left = randf_range(6.0, 10.0)
			react(Mood.WAVE)
	var m := current_mood()
	var target := _target_pose(m)
	var k := 1.0 - exp(-config.mascot_smoothing * dt)
	for key in target:
		_pose[key] = lerpf(_pose.get(key, 0.0), target[key], k)
	_apply_pose()
	_update_face(m, dt)


## Pose cible : angles (rad) et décalages (m, repère du modèle).
func _target_pose(m: Mood) -> Dictionary:
	var t := _t
	var p := {
		"y": 0.0, "x": 0.0, "spin": 0.0, "lean": 0.0, "breath": sin(t * 2.2) * 0.02,
		"head_x": 0.0, "head_y": 0.0, "head_z": sin(t * 0.9) * 0.08,
		"arm_l": 0.15, "arm_r": 0.15, "arm_fwd": 0.0,
		"leg_l": sin(t * 2.4) * 0.25, "leg_r": -sin(t * 2.4) * 0.25,
		"tail": sin(t * 1.7) * 0.25,
	}
	# Regard vers la visée (repos et peur)
	if _game and is_instance_valid(_game):
		var aim := _game.aim_x() - global_position.x
		p.head_y = clampf(aim * config.mascot_look, -0.6, 0.6)
	if _nod_t < 1.0:
		p.head_x = sin(_nod_t * PI) * 0.25
	var u := clampf(_mood_t / maxf(_mood_len, 0.01), 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.75, 1.0, u)
	match m:
		Mood.CHEER:
			var hop := absf(sin(_mood_t * 9.0)) * config.mascot_jump * _intensity * fade
			p.y = hop
			p.arm_l = config.mascot_arm_raise * fade + sin(_mood_t * 16.0) * 0.3
			p.arm_r = config.mascot_arm_raise * fade - sin(_mood_t * 16.0) * 0.3
			p.arm_fwd = 0.45 * fade
			p.leg_l = sin(_mood_t * 18.0) * 0.7
			p.leg_r = -sin(_mood_t * 18.0) * 0.7
			p.head_z = sin(_mood_t * 9.0) * 0.18
			p.tail = sin(_mood_t * 12.0) * 0.6
		Mood.PARTY:
			p.y = absf(sin(_mood_t * 7.0)) * config.mascot_jump * 2.2 * fade
			p.spin = TAU * smoothstep(0.0, 0.28, u)
			p.arm_l = config.mascot_arm_raise + sin(_mood_t * 14.0) * 0.4
			p.arm_r = config.mascot_arm_raise - sin(_mood_t * 14.0) * 0.4
			p.arm_fwd = 0.45
			p.leg_l = sin(_mood_t * 20.0) * 0.8
			p.leg_r = -sin(_mood_t * 20.0) * 0.8
			p.head_z = sin(_mood_t * 7.0) * 0.25
			p.tail = sin(_mood_t * 14.0) * 0.8
		Mood.SURPRISE:
			p.y = sin(clampf(u * 3.0, 0.0, 1.0) * PI) * config.mascot_jump
			p.head_x = -0.18 * fade
			p.arm_l = 1.4 * fade
			p.arm_r = 1.4 * fade
			p.tail = 0.6 * fade
		Mood.WAVE:
			var up := smoothstep(0.0, 0.15, u) * fade
			p.arm_l = lerpf(0.15, config.mascot_arm_raise + 0.2 + sin(_mood_t * 11.0) * 0.3, up)
			p.head_z = 0.16 * up
			p.lean = -0.04 * up
			p.tail = sin(_mood_t * 6.0) * 0.4
		Mood.FEAR:
			p.x = sin(t * 40.0) * 0.015
			p.arm_l = 2.2
			p.arm_r = 2.2
			p.arm_fwd = 0.8
			p.head_x = 0.15
			p.leg_l = 0.5
			p.leg_r = 0.5
			p.tail = 0.9
		Mood.SAD:
			p.head_x = 0.45
			p.head_y = 0.0
			p.head_z = 0.12
			p.arm_l = 0.0
			p.arm_r = 0.0
			p.leg_l = 0.0
			p.leg_r = 0.0
			p.lean = 0.12
			p.breath = sin(t * 1.2) * 0.015
			p.tail = -0.3
	return p


func _apply_pose() -> void:
	_model.position = Vector3(_pose.x, _pose.y, 0)
	# Assis sur le cadre : suit son écrasement (unités du modèle).
	if _game and is_instance_valid(_game) and _game.market():
		_model.position.y -= _game.market().frame_top_drop() / maxf(scale.y, 0.01)
	_model.rotation = Vector3(_pose.lean, _pose.spin, 0)
	_model.scale = Vector3(1.0 - _pose.breath * 0.5, 1.0 + _pose.breath, 1.0)
	_rot("head", Vector3(_pose.head_x, _pose.head_y, _pose.head_z))
	# Bras : rotation dans le plan de l'écran (gauche vers -Z, droit vers +Z).
	_rot("arm_l", Vector3(_pose.arm_fwd, 0, -_pose.arm_l))
	_rot("arm_r", Vector3(_pose.arm_fwd, 0, _pose.arm_r))
	_rot("leg_l", Vector3(_pose.leg_l, 0, 0))
	_rot("leg_r", Vector3(_pose.leg_r, 0, 0))
	_rot("tail", Vector3(0, 0, _pose.tail))


func _rot(part: String, r: Vector3) -> void:
	var n: Node3D = _parts.get(part)
	if n:
		n.rotation = r


func _update_face(m: Mood, dt: float) -> void:
	_blink_left -= dt
	if _blink_left <= 0.0:
		_blink_left = randf_range(2.0, 5.0)
		_blink_t = 0.0
	_blink_t += dt
	var closed := _blink_t < 0.12
	var mouth := "mouth_smile"
	var brow := 0.0
	match m:
		Mood.CHEER, Mood.PARTY:
			mouth = "mouth_open"
			closed = true  # yeux plissés de joie
			brow = 0.7
		Mood.WAVE:
			mouth = "mouth_open"
			brow = 0.6
		Mood.SURPRISE:
			mouth = "mouth_open"
			closed = false
			brow = 1.0
		Mood.FEAR:
			mouth = "mouth_sad"
			brow = 0.9
		Mood.SAD:
			mouth = "mouth_sad"
			brow = -0.3
	_set_mouth(mouth)
	_set_closed(closed)
	# Regard : la visée en partie, de petits coups d'œil au repos.
	_glance_left -= dt
	if _glance_left <= 0.0:
		_glance_left = randf_range(1.2, 3.5)
		_glance = Vector2(randf_range(-0.8, 0.8), randf_range(-0.4, 0.4)) if randf() < 0.6 else Vector2.ZERO
	var want := _glance
	if _game and is_instance_valid(_game):
		want = Vector2(clampf((_game.aim_x() - global_position.x) * 0.3, -1.0, 1.0), -0.6)
	if m == Mood.SAD:
		want = Vector2(0, -1)
	elif m != Mood.IDLE and m != Mood.FEAR:
		want = Vector2.ZERO
	_look = _look.lerp(want, 1.0 - exp(-12.0 * dt))
	var eyes: Node3D = _parts.get("eyes")
	if eyes:
		eyes.position = Vector3(_look.x * EYE_TRAVEL.x, _look.y * EYE_TRAVEL.y, 0)
	var brows: Node3D = _parts.get("brows")
	if brows:
		brows.position.y = lerpf(brows.position.y, brow * BROW_UP, 1.0 - exp(-14.0 * dt))


func _set_mouth(which: String) -> void:
	for part in MOUTHS:
		var n: Node3D = _parts.get(part)
		if n:
			n.visible = part == which


func _set_closed(closed: bool) -> void:
	for part in ["eyes", "lids"]:
		var n: Node3D = _parts.get(part)
		if n:
			n.visible = closed == (part == "lids")
