shader_type spatial;
// Mer du village : lagon turquoise → large, reflets en mailles, éclats de
// soleil, deux lignes d'écume qui respirent. Non éclairé, sans texture.
render_mode unshaded, shadows_disabled;

uniform vec3 shallow : source_color = vec3(0.42, 0.93, 0.88);
uniform vec3 mid : source_color = vec3(0.1, 0.72, 0.86);
uniform vec3 deep : source_color = vec3(0.05, 0.45, 0.78);
uniform vec3 tint = vec3(1.0);
// Téléphones modestes : ni mailles de lumière ni seconde écume.
uniform bool simple = false;

varying vec2 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float d = length(w * vec2(1.0, 0.76) - vec2(0.0, -0.76));
	vec2 p = w * 1.25;
	float a = sin(p.x * 1.6 + sin(p.y * 1.9 + TIME * 0.7) + TIME * 0.4);
	float b = sin(p.y * 2.4 - sin(p.x * 1.3 - TIME * 0.5) * 1.3 - TIME * 0.6);
	float net = 1.0 - abs(a + b) * 0.5;
	vec3 c = mix(shallow, mid, smoothstep(6.4, 8.8, d + a * 0.15));
	c = mix(c, deep, smoothstep(8.6, 14.0, d + b * 0.3));
	if (!simple) {
		// Mailles de lumière, plus nettes sur le lagon.
		c += smoothstep(0.86, 1.0, net) * mix(0.2, 0.06, smoothstep(7.0, 13.0, d));
		c += step(0.985, a * b) * 0.35;
	}
	float breath = 0.2 * sin(TIME * 1.1 + w.x * 0.5);
	float l1 = abs(d - 7.12 - breath);
	float foam = (1.0 - smoothstep(0.02, 0.2, l1)) * 0.8;
	if (!simple) {
		float l2 = abs(d - 7.62 - breath * 1.4 - a * 0.06);
		foam += (1.0 - smoothstep(0.0, 0.07, l2)) * 0.45;
	}
	c = mix(c, vec3(0.96, 1.0, 1.0), clamp(foam, 0.0, 0.9));
	ALBEDO = c * tint;
}
