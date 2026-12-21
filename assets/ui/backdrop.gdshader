shader_type canvas_item;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	float smoke = noise(uv * 3.0 + vec2(TIME * 0.05, TIME * 0.09)) * 0.6 + noise(uv * 8.0 + vec2(-TIME * 0.08, TIME * 0.14)) * 0.4;
	vec3 col = vec3(0.035, 0.02, 0.028);
	col += vec3(0.42, 0.04, 0.02) * pow(uv.y, 2.6) * (0.45 + smoke);
	col += vec3(0.06, 0.02, 0.025) * smoke;
	for (int layer = 0; layer < 2; layer++) {
		float scale = 14.0 + float(layer) * 10.0;
		vec2 p = vec2(uv.x * scale * 1.7, uv.y * scale + TIME * (0.9 + float(layer) * 0.7));
		vec2 cell = floor(p);
		if (hash(cell + float(layer) * 17.0) > 0.93) {
			vec2 centre = vec2(0.5 + 0.3 * sin(TIME + hash(cell) * 6.28), 0.5);
			float d = length(fract(p) - centre);
			col += vec3(1.0, 0.4, 0.1) * smoothstep(0.09, 0.0, d) * uv.y;
		}
	}
	col *= 1.0 - 0.55 * pow(length(uv - 0.5) * 1.25, 2.0);
	COLOR = vec4(col, 1.0);
}
