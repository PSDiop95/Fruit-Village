shader_type spatial;
// Mer du village : dégradé rivage → large, vaguelettes et éclats animés.
// Non éclairé, sans texture : coût d'un aplat.
render_mode unshaded, shadows_disabled;

uniform vec3 shallow : source_color = vec3(0.45, 0.87, 0.9);
uniform vec3 deep : source_color = vec3(0.1, 0.55, 0.8);
uniform vec3 tint = vec3(1.0);

varying vec2 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float d = length(w * vec2(1.0, 0.76) - vec2(0.0, -0.76));
	float wave = sin(w.x * 1.7 + sin(w.y * 1.3 + TIME * 0.6) * 1.2 + TIME * 0.5) * sin(w.y * 2.3 - TIME * 0.8);
	vec3 c = mix(shallow, deep, smoothstep(6.6, 12.5, d + wave * 0.35));
	c += smoothstep(0.86, 0.95, wave) * 0.22;
	// Écume qui va et vient au bord de l'île.
	float shore = d - 7.15 - 0.22 * sin(TIME * 1.1 + w.x * 0.5);
	c = mix(c, vec3(0.94, 1.0, 1.0), (1.0 - smoothstep(0.0, 0.22, abs(shore))) * 0.55);
	ALBEDO = c * tint;
}
