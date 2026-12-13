class_name TownMaterials
extends RefCounted
## Shaders that add small surface detail without more geometry: brick courses on brick walls
## (vertex colour alpha 0.75 marks them) and rows of curved clay tiles on sloped roofs.

const BLOCKS := """
shader_type spatial;
render_mode cull_back;
varying vec3 wpos;
varying vec3 wnrm;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (COLOR.a > 0.6 && COLOR.a < 0.9 && abs(wnrm.y) < 0.5) {
		float u = abs(wnrm.x) > 0.5 ? wpos.z : wpos.x;
		float row = floor(wpos.y / 0.2);
		float bu = (u + mod(row, 2.0) * 0.25) / 0.5;
		float fy = fract(wpos.y / 0.2);
		float fu = fract(bu);
		float mortar = max(1.0 - smoothstep(0.0, 0.12, fy), 1.0 - smoothstep(0.0, 0.05, fu));
		float tint = (h21(vec2(floor(bu), row)) - 0.5) * 0.16;
		c = mix(c * (1.0 + tint), vec3(0.86, 0.82, 0.76), mortar);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
"""

const ROOF := """
shader_type spatial;
render_mode cull_disabled;
varying vec2 tile;

void vertex() {
	// unit box: x along the ridge, z down the slope; scale back to metres
	float lx = length(MODEL_MATRIX[0].xyz);
	float lz = length(MODEL_MATRIX[2].xyz);
	tile = vec2((VERTEX.x + 0.5) * lx, (VERTEX.z + 0.5) * lz);
}

void fragment() {
	vec3 c = COLOR.rgb;
	float row = floor(tile.y / 0.32);
	float fy = fract(tile.y / 0.32);
	float u = tile.x / 0.28 + mod(row, 2.0) * 0.5;
	float curve = 0.82 + 0.18 * sin(fract(u) * 3.14159);
	float lip = 1.0 - 0.35 * smoothstep(0.82, 1.0, fy);
	float n = fract(sin(dot(vec2(floor(u), row), vec2(12.9898, 78.233))) * 43758.5453);
	ALBEDO = c * curve * lip * (0.94 + n * 0.12);
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
"""


static func _mat(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


static func blocks(low: bool) -> Material:
	return Prims.vertex_color_material(true) if low else _mat(BLOCKS)


static func roof(low: bool) -> Material:
	return Prims.vertex_color_material(true) if low else _mat(ROOF)
