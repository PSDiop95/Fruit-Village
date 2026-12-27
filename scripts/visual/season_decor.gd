class_name SeasonDecor
extends Node3D
## Décor de saison du marché (V2-5) : fanions aux couleurs de la fête au-dessus
## du panier, et un petit groupe posé sur le coin droit du cadre (en face de la
## mascotte). Deux draw calls ; aucune incidence sur la partie.

const PENNANT := Vector2(0.34, 0.42)
const PROP_POSITION := Vector3(2.75, 8.92, -1.2)
const PROP_SCALE := 0.95
const SAG := 0.55
const Z := -2.1


static func create(def: SeasonDef, cfg: VisualConfig) -> SeasonDecor:
	var d := SeasonDecor.new()
	d.name = "SeasonDecor"
	d._build_pennants(def, cfg)
	var m := SeasonModels.mesh("prop_%s" % def.id)
	if m:
		var mi := MeshInstance3D.new()
		mi.name = "Prop"
		mi.mesh = m
		mi.material_override = FruitModels.prop_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = PROP_POSITION
		mi.scale = Vector3.ONE * PROP_SCALE
		d.add_child(mi)
	return d


func _build_pennants(def: SeasonDef, cfg: VisualConfig) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for line in cfg.garland_lines:
		# Un peu plus haut que les ampoules du soir : les deux se voient.
		var raised := line + Vector4(0, 0.35, 0, 0.35)
		var wire := FestiveLights.catenary(raised, SAG, 0.1)
		st.set_color(cfg.garland_wire_color)
		for i in wire.size() - 1:
			var o := (wire[i + 1] - wire[i]).orthogonal().normalized() * cfg.garland_wire_width * 0.5
			var q := [wire[i] + o, wire[i + 1] + o, wire[i + 1] - o, wire[i] - o]
			for k in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(Vector3(q[k].x, q[k].y, Z))
		for p in FestiveLights.catenary(raised, SAG, PENNANT.x * 1.18):
			var col := def.pennants[n % def.pennants.size()]
			n += 1
			var w := PENNANT.x * 0.5
			var h := PENNANT.y
			_tri(st, col, p + Vector2(-w, 0), p + Vector2(w, 0), p + Vector2(0, -h), Z + 0.02)
			# Bande claire : relief de tissu.
			_tri(st, col.lightened(0.35), p + Vector2(-w, 0), p + Vector2(w, 0), p + Vector2(0, -h * 0.24), Z + 0.03)
	var mi := MeshInstance3D.new()
	mi.name = "Pennants"
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


static func _tri(st: SurfaceTool, col: Color, a: Vector2, b: Vector2, c: Vector2, z: float) -> void:
	st.set_color(col)
	for p in [a, b, c]:
		st.add_vertex(Vector3(p.x, p.y, z))
