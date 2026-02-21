shader_type canvas_item;
render_mode unshaded;

uniform bool impaired_enabled = true;
uniform vec2 left_center = vec2(0.43, 0.52);
uniform vec2 right_center = vec2(0.58, 0.50);
uniform vec2 left_radius = vec2(0.26, 0.23);
uniform vec2 right_radius = vec2(0.34, 0.30);
uniform float feather : hint_range(0.001, 0.25) = 0.045;
uniform float shimmer_intensity : hint_range(0.0, 2.0) = 0.45;
uniform float shimmer_speed : hint_range(0.1, 12.0) = 2.0;
uniform float distortion_amplitude : hint_range(0.0, 0.03) = 0.003;
uniform float distortion_frequency : hint_range(1.0, 180.0) = 42.0;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

float ellipse_metric(vec2 uv, vec2 center, vec2 radius) {
	vec2 safe_radius = max(radius, vec2(0.001));
	vec2 p = (uv - center) / safe_radius;
	return dot(p, p);
}

void fragment() {
	vec2 uv = SCREEN_UV;

	float base_left = ellipse_metric(uv, left_center, left_radius);
	float base_right = ellipse_metric(uv, right_center, right_radius);
	float edge_zone_left = exp(-pow((sqrt(max(base_left, 0.0001)) - 1.0) * 18.0, 2.0));
	float edge_zone_right = exp(-pow((sqrt(max(base_right, 0.0001)) - 1.0) * 18.0, 2.0));
	float edge_zone = max(edge_zone_left, edge_zone_right);

	vec2 wobble = vec2(
		sin((uv.y + TIME * 0.13) * distortion_frequency),
		cos((uv.x - TIME * 0.09) * (distortion_frequency * 0.87))
	) * (distortion_amplitude * edge_zone);

	vec2 sample_uv = clamp(uv + wobble, vec2(0.0), vec2(1.0));
	vec4 scene_col = texture(screen_tex, sample_uv);

	float left_metric = ellipse_metric(uv + wobble * 0.25, left_center, left_radius);
	float right_metric = ellipse_metric(uv + wobble * 0.25, right_center, right_radius);

	float inside_left = 1.0 - step(1.0, left_metric);
	float inside_right = 1.0 - step(1.0, right_metric);
	float inside_mask = max(inside_left, inside_right);
	float overlap_mask = inside_left * inside_right;

	float edge_left = smoothstep(1.0 - feather * 1.8, 1.0, left_metric) * inside_left;
	float edge_right = smoothstep(1.0 - feather * 1.8, 1.0, right_metric) * inside_right;
	float shimmer_wave = 0.5 + 0.5 * sin(TIME * shimmer_speed + uv.y * 95.0 + uv.x * 45.0);
	float outer_edge_only = 1.0 - overlap_mask;
	vec3 shimmer = vec3(0.2, 0.55, 1.0) * shimmer_wave * shimmer_intensity * (edge_left + edge_right) * outer_edge_only;

	vec3 composed = mix(vec3(0.0), scene_col.rgb, inside_mask);
	composed += shimmer;

	if (!impaired_enabled) {
		COLOR = scene_col;
	} else {
		COLOR = vec4(composed, scene_col.a);
	}
}
