shader_type spatial;
// Sol du village : peinture vue de dessus (tools/paint_village_ground.py),
// projetée d'après la position. Ombres de nuages qui dérivent. Une lecture de
// texture, aucun éclairage : coût d'un aplat.
render_mode unshaded, shadows_disabled;

uniform sampler2D ground : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.0);

varying vec2 w;
varying float side;

void vertex() {
	w = VERTEX.xz;
	side = NORMAL.y;
	// Nuages : calculés aux sommets seraient trop grossiers, voir fragment.
}

void fragment() {
	// x -8..8, z -11.5..9.5
	vec3 c = texture(ground, vec2((w.x + 8.0) / 16.0, (w.y + 11.5) / 21.0)).rgb;
	c *= mix(0.62, 1.0, smoothstep(0.2, 0.8, side));
	float cloud = sin(w.x * 0.45 + TIME * 0.11) + sin(w.y * 0.38 - TIME * 0.07 + w.x * 0.2);
	c *= 1.0 - 0.13 * smoothstep(0.7, 1.5, cloud);
	ALBEDO = c * tint;
}
