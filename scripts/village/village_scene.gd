class_name VillageScene
extends Node3D
## Mon Village en 3D : île, bâtiments au niveau courant, baobab, habitants qui
## se promènent, pirogues au large. Purement visuel : lit Village.core, aucune
## règle ici. L'écran (VillageScreen) déclenche les animations.

const CAM_PITCH := -44.0
## Format à partir duquel la vue normale suffit (20:9).
const TALL_RATIO := 20.0 / 9.0
const SHORT_ZOOM_OUT := 0.22
## Décalage de la vue, en part de la largeur de l'écran.
const SHORT_SHIFT := 0.12
const CAM_FOV := 34.0
## Demi-largeur du terrain gardée à l'écran (m).
const VIEW_HALF_W := 5.6
## Au fond de l'île : le baobab adulte se découpe sur la mer sans rien cacher.
const BAOBAB_POS := Vector3(0, 0, -6.3)
const PLAZA := Vector3(0, 0, -1.2)
const PEOPLE := ["decor_femme", "decor_homme_indigo", "decor_femme_bassine", "decor_homme_blanc"]
const PERSON_SCALE := 0.4
const BIRDS := 3
const MASCOT_POS := Vector3(0, 0, 2.5)
const MASCOT_SCALE := 0.8
const MASCOT_TILT := -34.0

var visual: VisualConfig
var juice: JuiceConfig
var camera: Camera3D
var buildings: Dictionary = {}  # id -> MeshInstance3D
## V2-5 : bâtiments souvenirs des saisons, id -> MeshInstance3D.
var season_buildings: Dictionary = {}
var villagers: Array[Node3D] = []
## Mascotte sur son djembé, à l'entrée de la place : en fête avec le village.
var mascot: Mascot

var _mat: ShaderMaterial
var _trunk: MeshInstance3D
var _crown: MeshInstance3D
var _stage: int = -1
var _chest: MeshInstance3D
var _chest_pop: float = 0.0
## Pourtour des parcelles : friche, pierres, massifs, fanions selon le niveau.
var _bases: Dictionary = {}
var _birds: Array[MeshInstance3D] = []
var _boats: Array[MeshInstance3D] = []
var _walk: Array[Dictionary] = []
var _time: float = 0.0
var _cheer: float = 0.0
var _home := Transform3D.IDENTITY
var _cam_tween: Tween
var _pools: Array[NodePool] = []
var _confetti: NodePool
var _puff: NodePool
var _stars: NodePool
var _coins: NodePool
var _rng := RandomNumberGenerator.new()


func setup(amb: AmbianceDef) -> void:
	name = "Village3D"
	visual = load("res://data/visual.tres")
	juice = load("res://data/juice.tres")
	_rng.seed = 20
	_mat = FruitModels.prop_material().duplicate()
	_build_light(amb)
	_build_ground(amb)
	for b in Village.config.buildings:
		_place_building(b)
	for s in Seasons.config.seasons:
		_place_season(s)
	_build_baobab()
	_chest = VillageModels.instance("chest", _mat)
	_chest.position = PLAZA
	add_child(_chest)
	_add_shadow(PLAZA + Vector3(0.1, 0.035, 0.05), 1.9)
	_build_villagers()
	_build_mascot()
	_build_camera()
	_build_fx()
	refresh()


# ---------------------------------------------------------------- Construction

func _build_light(amb: AmbianceDef) -> void:
	# Les props calculent leur éclairage : teinte de l'ambiance dans le matériau.
	var sun_e := clampf(amb.sun_energy, 0.55, 1.05)
	var dir := Basis.from_euler(Vector3(-50, -38, 0) * PI / 180.0) * Vector3.FORWARD
	_mat.set_shader_parameter("sun_direction", dir)
	_mat.set_shader_parameter("sun_color", amb.sun_color.lerp(Color.WHITE, 0.25))
	_mat.set_shader_parameter("sun_energy", sun_e)
	_mat.set_shader_parameter("ambient_color", amb.ambient_color)
	_mat.set_shader_parameter("ambient_energy", maxf(amb.ambient_energy, 0.3))
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0d73c7") * _water_tint(amb)
	we.environment = env
	add_child(we)


static func _water_tint(amb: AmbianceDef) -> Color:
	return Color.WHITE.lerp(amb.decor_mul, 0.7)


func _build_ground(amb: AmbianceDef) -> void:
	var gm := ShaderMaterial.new()
	gm.shader = load("res://assets/shaders/village_ground.gdshader")
	gm.set_shader_parameter("ground", load("res://assets/textures/village_ground.png"))
	var gt := _water_tint(amb).lerp(amb.sun_color.lerp(Color.WHITE, 0.6), 0.35)
	gm.set_shader_parameter("tint", Vector3(gt.r, gt.g, gt.b))
	add_child(VillageModels.instance("ground", gm))
	add_child(VillageModels.instance("decor", _mat))
	for i in BIRDS:
		var bird := VillageModels.instance("bird", _mat)
		add_child(bird)
		_birds.append(bird)
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(150, 150)
	sea.mesh = pm
	sea.position.y = -0.42
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/village_water.gdshader")
	var t := _water_tint(amb)
	m.set_shader_parameter("tint", Vector3(t.r, t.g, t.b))
	m.set_shader_parameter("simple", FruitModels.quality <= JuiceConfig.Quality.LOW)
	sea.material_override = m
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	for i in 2:
		var boat := VillageModels.instance("pirogue_2", _mat)
		add_child(boat)
		_boats.append(boat)


func plot_position(b: VillageBuildingDef) -> Vector3:
	return Vector3(b.plot.x, 0.0, b.plot.y)


func _place_building(b: VillageBuildingDef) -> void:
	var mi := MeshInstance3D.new()
	mi.name = String(b.id)
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = plot_position(b)
	mi.rotation_degrees.y = b.yaw_degrees
	add_child(mi)
	buildings[b.id] = mi
	var base := VillageModels.instance("wild", _mat)
	base.position = mi.position
	add_child(base)
	_bases[b.id] = base
	_add_shadow(mi.position + Vector3(0.12, 0.03, 0.05), 3.3)


func season_position(s: SeasonDef) -> Vector3:
	return Vector3(s.plot.x, 0.0, s.plot.y)


func _place_season(s: SeasonDef) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Saison_%s" % s.id
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = season_position(s)
	mi.rotation_degrees.y = s.yaw_degrees
	add_child(mi)
	season_buildings[s.id] = mi
	_add_shadow(Vector3(0.1, 0.03, 0.05), 2.6, mi)


## Tache d'ombre au sol (même mesh que les fruits en qualité Bas).
func _add_shadow(pos: Vector3, size: float, parent: Node3D = self) -> MeshInstance3D:
	var s := MeshInstance3D.new()
	s.mesh = FruitModels.blob_mesh()
	s.rotation_degrees.x = -90.0
	s.position = pos
	s.scale = Vector3.ONE * size
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(s)
	return s


func _build_baobab() -> void:
	_trunk = MeshInstance3D.new()
	_crown = MeshInstance3D.new()
	for mi in [_trunk, _crown]:
		mi.material_override = _mat
		mi.position = BAOBAB_POS
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_add_shadow(BAOBAB_POS + Vector3(0.15, 0.035, 0.1), 4.6)


func _build_villagers() -> void:
	for i in Village.config.max_villagers:
		var path := "res://assets/models/%s.glb" % PEOPLE[i % PEOPLE.size()]
		var person := (load(path) as PackedScene).instantiate() as Node3D
		person.scale = Vector3.ONE * PERSON_SCALE
		for m in person.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_override = _mat
			(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var holder := Node3D.new()
		holder.name = "Habitant%d" % i
		holder.add_child(person)
		_add_shadow(Vector3(0.03, 0.04, 0.02), 0.55, holder)
		add_child(holder)
		villagers.append(holder)
		var limbs := {}
		for part in ["leg_l", "leg_r", "arm_l", "arm_r"]:
			limbs[part] = person.find_child(part, true, false)
		_walk.append({"from": _spot(i), "to": _spot(i + 3), "t": _rng.randf(), "wait": 0.0,
			"speed": _rng.randf_range(0.5, 0.75), "limbs": limbs, "next": i + 5})
		holder.position = _walk[i]["from"].lerp(_walk[i]["to"], _walk[i]["t"])


func _build_mascot() -> void:
	mascot = Mascot.create(visual, juice)
	if mascot == null:
		return
	mascot.hero = true
	var spot := Node3D.new()
	spot.name = "Mascotte"
	spot.position = MASCOT_POS
	spot.scale = Vector3.ONE * MASCOT_SCALE
	# Incliné vers la caméra plongeante : le visage reste visible sous le chapeau.
	spot.rotation_degrees.x = MASCOT_TILT
	add_child(spot)
	var drum := MeshInstance3D.new()
	drum.mesh = MarketScene._load_mesh(TitleStage.DJEMBE)
	drum.material_override = _mat
	drum.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drum.position.y = TitleStage.DRUM_BASE
	spot.add_child(drum)
	mascot.position = Vector3(0, TitleStage.DRUM_BASE, 0.1)
	mascot.scale = Vector3.ONE * TitleStage.MASCOT_SCALE
	spot.add_child(mascot)
	# Éclairage du village : calculé par le matériau (aucune lumière ici).
	mascot.use_material(_mat)
	_add_shadow(MASCOT_POS + Vector3(0.1, 0.035, 0.3), 1.6)


## Points de promenade : devant les parcelles et autour de la place.
func _spot(i: int) -> Vector3:
	var bs := Village.config.buildings
	if i % 2 == 0:
		var p := plot_position(bs[(i / 2) % bs.size()])
		var toward := (Vector3(0, 0, -0.8) - p).normalized()
		return p + toward * 1.75 + Vector3(_rng.randf_range(-0.3, 0.3), 0, 0.25)
	var a := _rng.randf() * TAU
	return Vector3(cos(a) * 2.0, 0, -0.9 + sin(a) * 1.8)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = CAM_FOV
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.far = 150.0
	var half_h := tan(deg_to_rad(CAM_FOV) * 0.5)
	var dist := VIEW_HALF_W / half_h
	var basis_cam := Basis.from_euler(Vector3(deg_to_rad(CAM_PITCH), 0, 0))
	# Point visé : un peu devant le baobab (l'interface occupe le bas).
	# Écrans courts (16:9) : recul et décalage, pour que les parcelles de devant
	# (bâtiments de saison) restent au-dessus de la fiche du bas.
	var size := get_viewport().get_visible_rect().size
	var short := clampf((TALL_RATIO - size.y / size.x) / (TALL_RATIO - 16.0 / 9.0), 0.0, 1.0)
	dist *= 1.0 + SHORT_ZOOM_OUT * short
	var view_width := 2.0 * dist * tan(deg_to_rad(CAM_FOV) * 0.5)
	var shift := basis_cam.y * -(SHORT_SHIFT * short * view_width)
	_home = Transform3D(basis_cam, Vector3(0, 0.6, -0.75) + basis_cam.z * dist + shift)
	camera.transform = _home
	add_child(camera)
	camera.current = true


func _build_fx() -> void:
	var gpu := ParticleBurst.gpu_supported()
	var q := FruitModels.quality
	var k := juice.particle_multiplier(q, bool(SaveManager.get_setting(&"reduced_effects")))
	var make := func(s: ParticleSettings, n: int) -> NodePool:
		var p := NodePool.new(self, func() -> Node:
			var b := ParticleBurst.new()
			b.build(s, gpu)
			b.set_amount_scale(k)
			return b, n)
		_pools.append(p)
		return p
	_confetti = make.call(juice.confetti, 3)
	_puff = make.call(juice.puff, 8)
	_stars = make.call(juice.stars, 4)
	_coins = make.call(juice.coins, 1)


# ---------------------------------------------------------------- État

func refresh() -> void:
	for b in Village.config.buildings:
		var lv := Village.core.level(b.id)
		var mi: MeshInstance3D = buildings[b.id]
		mi.mesh = VillageModels.mesh(VillageModels.building_id(b.id, lv))
		mi.visible = lv > 0 or Village.core.is_unlocked(b)
		var base: MeshInstance3D = _bases[b.id]
		base.visible = lv > 0 or not mi.visible
		base.mesh = VillageModels.mesh("socle_%d" % (1 if lv < 3 else (2 if lv < 5 else 3)) if lv > 0 else "wild")
	var season := Seasons.current()
	for s in Seasons.config.seasons:
		var lv := Seasons.core.level(s.id)
		var mi: MeshInstance3D = season_buildings[s.id]
		mi.mesh = SeasonModels.mesh("%s_%d" % [s.id, lv]) if lv > 0 else VillageModels.mesh("sign")
		mi.visible = lv > 0 or s == season
	_set_baobab(Village.core.baobab_stage())
	var most := visual.villagers_by_quality[clampi(FruitModels.quality, 0, 2)]
	for i in villagers.size():
		villagers[i].visible = i < mini(Village.core.villagers(), most)


func _set_baobab(stage: int) -> void:
	if stage == _stage:
		return
	_stage = stage
	_trunk.mesh = VillageModels.mesh("baobab_%d_trunk" % stage)
	_crown.mesh = VillageModels.mesh("baobab_%d_crown" % stage)


## Construction : poussière, le bâtiment jaillit, étoiles ; habitants en fête.
func play_build(id: StringName) -> void:
	var mi: MeshInstance3D = buildings.get(id, season_buildings.get(id))
	var p := mi.position
	var grew := Village.core.baobab_stage() != _stage
	refresh()
	for i in 6:
		var a := TAU * i / 6.0
		(_puff.acquire() as ParticleBurst).burst(p + Vector3(cos(a) * 1.1, 0.2, sin(a) * 1.1), Color("e8c890"))
	mi.scale = Vector3(1.25, 0.05, 1.25)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3(0.88, 1.22, 0.88), 0.2).set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	(_stars.acquire() as ParticleBurst).burst(p + Vector3(0, 1.4, 0.6))
	(_confetti.acquire() as ParticleBurst).burst(p + Vector3(0, 2.0, 0.6))
	cheer(2.4)
	if grew:
		_grow_baobab()


func _grow_baobab() -> void:
	for mi in [_trunk, _crown]:
		mi.scale = Vector3.ONE * 0.55
		create_tween().tween_property(mi, "scale", Vector3.ONE, 1.3).set_trans(Tween.TRANS_ELASTIC) \
			.set_ease(Tween.EASE_OUT)
	(_confetti.acquire() as ParticleBurst).burst(BAOBAB_POS + Vector3(0, 4.0, 1.5))
	(_stars.acquire() as ParticleBurst).burst(BAOBAB_POS + Vector3(0, 3.0, 1.5))


## Récolte : la calebasse de la place saute et des pièces jaillissent.
func play_collect() -> void:
	_chest_pop = 1.0
	(_stars.acquire() as ParticleBurst).burst(PLAZA + Vector3(0, 1.4, 0.5))
	(_coins.acquire() as ParticleBurst).burst(PLAZA + Vector3(0, 4.0, 0.8))
	cheer(1.4)


func celebrate() -> void:
	cheer(4.0)
	for x in [-2.0, 0.0, 2.0]:
		(_confetti.acquire() as ParticleBurst).burst(Vector3(x, 4.5, 1.0))
	(_coins.acquire() as ParticleBurst).burst(Vector3(0, 6.0, 1.0))


func cheer(seconds: float) -> void:
	_cheer = maxf(_cheer, seconds)
	if mascot:
		mascot.react(Mascot.Mood.CHEER)


## Rapproche la caméra d'un bâtiment ; &"" : vue d'ensemble.
func focus(id: StringName, seconds: float = 0.45) -> void:
	var to := _home
	if id != &"" and buildings.has(id):
		var target: Vector3 = (buildings[id] as Node3D).position + Vector3(0, 0.8, 1.35)
		to.origin = target + _home.basis.z * (VIEW_HALF_W / tan(deg_to_rad(CAM_FOV) * 0.5) * 0.62)
	if _cam_tween:
		_cam_tween.kill()
	_cam_tween = create_tween()
	_cam_tween.tween_property(camera, "transform", to, seconds).set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_OUT)


## Point de l'écran au-dessus d'un bâtiment (étiquettes).
func label_position(b: VillageBuildingDef) -> Vector2:
	return camera.unproject_position(plot_position(b) + Vector3(0, 0.15, 1.05))


func season_label_position(s: SeasonDef) -> Vector2:
	return camera.unproject_position(season_position(s) + Vector3(0, 0.1, 1.0))


## Bâtiment sous un point de l'écran, ou &"".
func pick(screen: Vector2) -> StringName:
	var best := &""
	var best_d := INF
	var px := camera.unproject_position(Vector3(1.5, 0, 0)).distance_to(camera.unproject_position(Vector3.ZERO))
	for b in Village.config.buildings:
		if not (buildings[b.id] as Node3D).visible:
			continue
		var d := screen.distance_to(camera.unproject_position(plot_position(b) + Vector3(0, 0.6, 0)))
		if d < px and d < best_d:
			best = b.id
			best_d = d
	return best


# ---------------------------------------------------------------- Boucle

func _process(delta: float) -> void:
	_time += delta
	_cheer = maxf(_cheer - delta, 0.0)
	for p in _pools:
		p.tick(delta)
	# Calebasse : d'autant plus grosse que le coffre est plein ; frémit à ras bord.
	_chest_pop = move_toward(_chest_pop, 0.0, delta * 2.2)
	var full := Village.core.is_full()
	var cs := 1.1 + 0.8 * Village.core.fill_ratio() + 0.5 * sin(_chest_pop * PI)
	_chest.scale = Vector3(cs, cs * (1.0 + (0.06 * sin(_time * 9.0) if full else 0.0)), cs)
	_crown.rotation.z = sin(_time * 0.8) * 0.012
	_crown.rotation.x = cos(_time * 0.63) * 0.01
	for i in _boats.size():
		var a := _time * 0.03 + i * PI + 0.6
		var b := _boats[i]
		b.position = Vector3(cos(a) * 9.4, -0.4 + sin(_time * 1.4 + i) * 0.05, -1.0 + sin(a) * 12.0)
		b.rotation = Vector3(sin(_time * 1.1 + i) * 0.06, -a - PI * 0.5, sin(_time * 1.7 + i) * 0.05)
	for i in _birds.size():
		var fa := _time * (0.22 + 0.04 * i) + i * 2.1
		var bird := _birds[i]
		bird.position = Vector3(cos(fa) * (4.5 + i), 4.2 + 0.5 * i, -4.5 + sin(fa) * 4.0)
		bird.rotation.y = -fa
		# Bat des ailes puis plane.
		var beat := maxf(sin(_time * 0.7 + i * 2.0), 0.0)
		bird.scale = Vector3(1.0, 1.0 + beat * 1.6 * sin(_time * 13.0 + i), 1.0) * 1.15
	for i in villagers.size():
		if villagers[i].visible:
			_step(villagers[i], _walk[i], delta, i)


func _step(v: Node3D, w: Dictionary, dt: float, i: int) -> void:
	var swing := 0.0
	var arms := 0.0
	var hop := 0.0
	if _cheer > 0.0:
		# Fête : sauts sur place, bras levés, face caméra.
		hop = absf(sin(_time * 7.0 + i)) * 0.22
		arms = -2.6 + sin(_time * 14.0 + i) * 0.3
		v.rotation.y = lerp_angle(v.rotation.y, 0.0, 0.12)
	elif float(w["wait"]) > 0.0:
		w["wait"] = float(w["wait"]) - dt
	else:
		var from: Vector3 = w["from"]
		var to: Vector3 = w["to"]
		var dist := maxf(from.distance_to(to), 0.1)
		w["t"] = float(w["t"]) + float(w["speed"]) * dt / dist
		if float(w["t"]) >= 1.0:
			w["from"] = to
			w["to"] = _spot(int(w["next"]))
			w["next"] = int(w["next"]) + 1
			w["t"] = 0.0
			w["wait"] = _rng.randf_range(0.6, 2.5)
		else:
			var p := from.lerp(to, float(w["t"]))
			# Contourne la calebasse de la place.
			var off := p - PLAZA
			off.y = 0.0
			if off.length() < 1.15:
				p = PLAZA + (off.normalized() if off.length() > 0.01 else Vector3.RIGHT) * 1.15
			var d := p - v.position
			d.y = 0.0
			v.position = p
			if d.length() > 0.0001:
				v.rotation.y = lerp_angle(v.rotation.y, atan2(d.x, d.z), 0.15)
			swing = sin(_time * 8.5 + i) * 0.55
			arms = -swing * 0.8
	v.get_child(0).position.y = hop
	var limbs: Dictionary = w["limbs"]
	for part in limbs:
		var n := limbs[part] as Node3D
		if n == null:
			continue
		var target := swing if part == "leg_l" else (-swing if part == "leg_r" else \
			(arms if part == "arm_l" or _cheer > 0.0 else -arms))
		n.rotation.x = lerpf(n.rotation.x, target, 0.35)
