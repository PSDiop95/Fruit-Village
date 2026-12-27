class_name PaintedBackdrop
extends Node3D
## Illustration du marché en fond (menu et partie), étalonnée par l'ambiance :
## ciel au-dessus, sable au-dessous, bas fondu dans le sable. 4 draw calls, non
## éclairée. `sway` : très léger glissement latéral (menu).

const SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 mul = vec3(1.0);
uniform vec3 add = vec3(0.0);
uniform float sway = 0.0;
void fragment() {
	vec2 uv = UV;
	uv.x = mix(sway, 1.0 - sway, uv.x) + sin(TIME * 0.22) * sway;
	ALBEDO = clamp(texture(tex, uv).rgb * mul + add, 0.0, 1.0);
}
"""

var _picture: ShaderMaterial
var _flats: Array[StandardMaterial3D] = []
var _colors: Array[Color] = []


## `width` × la hauteur qui suit ; `top` : bord haut (m) ; `z` : profondeur.
func setup(tex: Texture2D, width: float, top: float, z: float, fade: float, sway: float = 0.0) -> void:
	name = "Backdrop"
	var h := width * float(tex.get_height()) / float(tex.get_width())
	var img := tex.get_image()
	var sky := MarketScene._row_average(img, 2)
	# Sol : le chemin de sable au centre du bas, pas la végétation des bords.
	var ground := MarketScene._row_average(img, img.get_height() - 3, 0.35, 0.65)
	var shader := Shader.new()
	shader.code = SHADER
	_picture = ShaderMaterial.new()
	_picture.shader = shader
	_picture.set_shader_parameter("tex", tex)
	_picture.set_shader_parameter("sway", sway)
	_quad(Vector2(width, h), Vector3(0, top - h * 0.5, z), _picture)
	_quad(Vector2(width, 40.0), Vector3(0, top + 20.0 - 0.01, z - 0.1), _flat(sky))
	_quad(Vector2(width, 40.0), Vector3(0, top - h - 20.0 + 0.01, z - 0.1), _flat(ground))
	var fm := _flat(ground)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_texture = MarketScene._vertical_fade_texture()
	_quad(Vector2(width, fade), Vector3(0, top - h + fade * 0.5, z + 0.05), fm)


func apply_ambiance(amb: AmbianceDef) -> void:
	_picture.set_shader_parameter("mul", Vector3(amb.decor_mul.r, amb.decor_mul.g, amb.decor_mul.b))
	_picture.set_shader_parameter("add", Vector3(amb.decor_add.r, amb.decor_add.g, amb.decor_add.b))
	for i in _flats.size():
		var c := _colors[i] * amb.decor_mul + amb.decor_add
		_flats[i].albedo_color = Color(c.r, c.g, c.b)


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	_flats.append(m)
	_colors.append(c)
	return m


func _quad(size: Vector2, pos: Vector3, mat: Material) -> void:
	var q := QuadMesh.new()
	q.size = size
	q.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
