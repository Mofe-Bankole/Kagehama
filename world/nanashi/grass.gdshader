shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Cheap grass: vertex-coloured tufts; per-tuft tint and sway from a hash of
// the instance's world position (no per-instance data needed).
uniform float sway = 0.07;

varying vec3 tint;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = clamp(VERTEX.y / 0.7, 0.0, 1.0);
	float r = hash(origin.xz);
	VERTEX.x += sin(TIME * 1.4 + origin.x * 0.35 + origin.z * 0.27) * sway * h * h;
	VERTEX.z += cos(TIME * 1.1 + origin.x * 0.21) * sway * 0.5 * h * h;
	tint = COLOR.rgb * mix(vec3(0.75, 0.72, 0.68), vec3(1.15, 1.1, 0.95), r);
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 1.0;
}
