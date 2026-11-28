shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// 程序化窗户：世界坐标生成网格，避免楼体缩放导致贴图拉伸。
uniform vec3 base_color : source_color = vec3(0.24, 0.26, 0.30);
uniform vec3 window_color : source_color = vec3(1.0, 0.86, 0.62);
uniform float emission_strength = 0.85;
uniform vec2 window_size = vec2(1.8, 2.5);
uniform vec2 window_gap = vec2(0.9, 1.2);

varying vec3 world_pos;
varying vec3 world_normal;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (abs(world_normal.y) > 0.6) {
		// 屋顶：纯色，稍亮
		ALBEDO = base_color * 1.4;
		ROUGHNESS = 0.95;
		EMISSION = vec3(0.0);
	} else {
		vec2 cell = window_size + window_gap;
		vec2 uv = vec2(world_pos.x + world_pos.z, world_pos.y) / cell;
		vec2 f = fract(uv);
		vec2 lo = (cell - window_size) * 0.5 / cell;
		vec2 hi = 1.0 - lo;
		float win = step(lo.x, f.x) * step(f.x, hi.x) * step(lo.y, f.y) * step(f.y, hi.y);
		float lit = step(0.32, hash21(floor(uv)));
		ALBEDO = mix(base_color, vec3(0.045, 0.06, 0.085), win);
		EMISSION = window_color * win * lit * emission_strength;
		ROUGHNESS = mix(0.9, 0.25, win);
		METALLIC = mix(0.0, 0.25, win);
	}
}
