shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// 墙面搪瓷钢板：竖向分缝 + 板面色差
uniform vec3 base_color : source_color = vec3(0.86, 0.855, 0.84);
uniform vec3 joint_color : source_color = vec3(0.52, 0.52, 0.51);
uniform vec2 panel_size = vec2(1.5, 1.2);
uniform float joint_width = 0.01;
uniform float variation = 0.03;
uniform vec3 emit_color : source_color = vec3(0.72, 0.71, 0.68);
uniform float emit_strength = 0.14;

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
	vec2 uv = vec2(world_pos.x + world_pos.z, world_pos.y) / panel_size;
	vec2 cell = floor(uv);
	vec2 f = fract(uv);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float aa = max(fwidth(edge), 0.0008);
	float joint = 1.0 - smoothstep(joint_width - aa, joint_width + aa, edge);
	vec3 col = base_color * (1.0 + (hash21(cell) - 0.5) * variation);
	col = mix(col, joint_color, joint);
	ALBEDO = col;
	ROUGHNESS = 0.32;
	SPECULAR = 0.35;
	EMISSION = emit_color * emit_strength;
}
