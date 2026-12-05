shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// 程序化石材地面：方格缝 + 每块砖轻微色差 + 竖向渐变脏污
uniform vec3 base_color : source_color = vec3(0.72, 0.705, 0.675);
uniform vec3 joint_color : source_color = vec3(0.44, 0.435, 0.42);
uniform vec2 tile_size = vec2(1.2, 1.2);
uniform float joint_width = 0.012;
uniform float variation = 0.05;
uniform vec3 emit_color : source_color = vec3(0.55, 0.54, 0.52);
uniform float emit_strength = 0.10;
uniform float roughness_base : hint_range(0.0, 1.0) = 0.35;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = world_pos.xz / tile_size;
	vec2 cell = floor(uv);
	vec2 f = fract(uv);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float aa = max(fwidth(edge), 0.0008);
	float joint = 1.0 - smoothstep(joint_width - aa, joint_width + aa, edge);
	float tint = (hash21(cell) - 0.5) * variation;
	vec3 col = base_color * (1.0 + tint);
	col = mix(col, joint_color, joint);
	// 远处的细微颗粒
	float grain = hash21(floor(world_pos.xz * 40.0)) * 0.02 - 0.01;
	col += grain;
	ALBEDO = col;
	ROUGHNESS = mix(roughness_base, 0.75, joint);
	SPECULAR = 0.35;
	EMISSION = emit_color * emit_strength;
}
