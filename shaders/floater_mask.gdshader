shader_type canvas_item;
render_mode unshaded;

uniform vec2 left_center = vec2(0.43, 0.52);
uniform vec2 right_center = vec2(0.58, 0.50);
uniform vec2 left_radius = vec2(0.26, 0.23);
uniform vec2 right_radius = vec2(0.34, 0.30);

float ellipse_metric(vec2 uv, vec2 center, vec2 radius) {
	vec2 safe_radius = max(radius, vec2(0.001));
	vec2 p = (uv - center) / safe_radius;
	return dot(p, p);
}

void fragment() {
	vec4 col = COLOR;
	float left_metric = ellipse_metric(SCREEN_UV, left_center, left_radius);
	float right_metric = ellipse_metric(SCREEN_UV, right_center, right_radius);
	float inside_left = 1.0 - step(1.0, left_metric);
	float inside_right = 1.0 - step(1.0, right_metric);
	float inside_mask = max(inside_left, inside_right);
	col.a *= inside_mask;
	COLOR = col;
}
