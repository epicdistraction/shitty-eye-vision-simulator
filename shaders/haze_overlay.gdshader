shader_type canvas_item;
render_mode unshaded;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint_color : source_color = vec4(0.88, 0.87, 0.86, 0.85);
uniform float noise_scale : hint_range(1.0, 40.0) = 9.0;
uniform float grain_amount : hint_range(0.0, 2.0) = 0.55;
uniform float drift_speed : hint_range(0.0, 1.0) = 0.06;
uniform sampler2D mask_tex : source_color, filter_linear;
uniform bool preview_mask = false;
uniform float preview_strength : hint_range(0.0, 1.0) = 0.65;
uniform vec2 left_center = vec2(0.43, 0.52);
uniform vec2 right_center = vec2(0.58, 0.50);
uniform vec2 left_radius = vec2(0.26, 0.23);
uniform vec2 right_radius = vec2(0.34, 0.30);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i + vec2(0.0, 0.0));
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float value = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		value += amp * noise(p);
		p = p * 2.03 + vec2(0.17, 0.29);
		amp *= 0.5;
	}
	return value;
}

float ellipse_metric(vec2 uv, vec2 center, vec2 radius) {
	vec2 safe_radius = max(radius, vec2(0.001));
	vec2 p = (uv - center) / safe_radius;
	return dot(p, p);
}

void fragment() {
	vec2 uv = UV;
	float mask = texture(mask_tex, uv).a;
	float left_metric = ellipse_metric(uv, left_center, left_radius);
	float right_metric = ellipse_metric(uv, right_center, right_radius);
	float inside_left = 1.0 - step(1.0, left_metric);
	float inside_right = 1.0 - step(1.0, right_metric);
	float inside_mask = max(inside_left, inside_right);
	vec2 flow_uv = uv * noise_scale + vec2(TIME * 0.03, -TIME * drift_speed);
	float base = fbm(flow_uv);
	float grain = (hash(uv * vec2(1680.0, 940.0) + TIME * 60.0) * 2.0 - 1.0) * grain_amount;
	float cloud = smoothstep(0.28, 0.92, base + grain * 0.18);
	float alpha = intensity * mask * cloud * tint_color.a * inside_mask;
	vec3 color = tint_color.rgb + vec3(base * 0.06);

	if (preview_mask) {
		vec3 preview = mix(color, vec3(mask, mask * 0.4, 0.0), preview_strength);
		COLOR = vec4(preview, max(alpha, mask * 0.25 * inside_mask));
	} else {
		COLOR = vec4(color, alpha);
	}
}
