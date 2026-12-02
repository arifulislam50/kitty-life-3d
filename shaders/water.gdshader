// Cheap animated water: two moving sine patterns blend two blues. No transparency (fast on phones).
shader_type spatial;
render_mode cull_back;

uniform vec4 shallow_color : source_color = vec4(0.35, 0.78, 0.96, 1.0);
uniform vec4 deep_color : source_color = vec4(0.12, 0.50, 0.85, 1.0);
uniform float wave_speed = 0.7;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float a = sin(world_pos.x * 0.9 + TIME * wave_speed) * 0.5 + 0.5;
	float b = sin(world_pos.z * 1.2 - TIME * wave_speed * 1.3) * 0.5 + 0.5;
	float m = (a + b) * 0.5;
	ALBEDO = mix(deep_color.rgb, shallow_color.rgb, m);
	ROUGHNESS = 0.3;
}
