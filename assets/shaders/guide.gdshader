shader_type spatial;
// Trait de visée : pointillés qui descendent et s'effacent vers le bas.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform float guide_length = 8.0;
uniform float width = 0.14;

void fragment() {
	float down = UV.y * guide_length;
	float period = 0.36;
	vec2 p = vec2((UV.x - 0.5) * width, mod(down - TIME * 0.45, period) - period * 0.5);
	float d = length(p);
	float fade = mix(0.95, 0.2, UV.y);
	ALBEDO = mix(vec3(0.23, 0.14, 0.08), vec3(1.0), smoothstep(0.055, 0.045, d));
	ALPHA = smoothstep(0.068, 0.058, d) * fade;
}
