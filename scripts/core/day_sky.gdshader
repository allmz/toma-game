shader_type sky;
// Дневное небо: насыщенный градиент, солнце с ореолом и мягкие кучевые облака.
// Без TIME — радиансная карта считается один раз (дёшево на ноутбуке).
uniform vec3 top_color : source_color = vec3(0.16, 0.45, 0.93);
uniform vec3 horizon_color : source_color = vec3(0.62, 0.83, 1.0);
uniform vec3 ground_color : source_color = vec3(0.52, 0.6, 0.66);
uniform float cloud_cover = 0.5;
uniform float energy = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * vnoise(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col;
	if (h >= 0.0) {
		col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.55));
	} else {
		col = mix(horizon_color, ground_color, clamp(-h * 5.0, 0.0, 1.0));
	}
	float sd = max(dot(d, LIGHT0_DIRECTION), 0.0);
	vec3 sun = LIGHT0_COLOR * LIGHT0_ENERGY;
	col += sun * (pow(sd, 6.0) * 0.08 + pow(sd, 90.0) * 0.35);
	if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.12) * 0.55;
		float n = fbm(uv * 1.4 + vec2(3.1, 7.7));
		float thr = mix(0.72, 0.42, cloud_cover);
		float c = smoothstep(thr, thr + 0.18, n) * smoothstep(0.0, 0.18, h);
		float shade = smoothstep(thr, thr + 0.35, fbm(uv * 1.4 + vec2(3.1, 7.7) + vec2(0.05, 0.08)));
		vec3 cloud = mix(vec3(0.78, 0.84, 0.95), vec3(1.04, 1.02, 1.0), 1.0 - shade * 0.7);
		cloud += sun * pow(sd, 8.0) * 0.15;
		col = mix(col, cloud, c * 0.95);
	}
	if (!AT_CUBEMAP_PASS) {
		col += sun * smoothstep(0.99955, 0.9998, sd) * 6.0;
	}
	COLOR = col * energy;
}
