class_name WaterBuilder
extends RefCounted
## Sea: one PlaneMesh (GDD 4.2). Medium/High: a shader with moving ripples (normals), sky
## reflection by Fresnel, sun glints and slight transparency so the sandy bottom shows near the
## shore; High also moves the vertices. Low: plain opaque colour, no shader.

const SHADER := """
shader_type spatial;
render_mode cull_disabled, depth_draw_always;
uniform vec4 shallow : source_color = vec4(0.36, 0.74, 0.80, 1.0);
uniform vec4 deep : source_color = vec4(0.10, 0.40, 0.62, 1.0);
uniform vec4 sky : source_color = vec4(0.70, 0.85, 1.0, 1.0);
uniform float wave_height = 0.0;
uniform float shore_z = 104.0;
varying vec3 wpos;

float waves(vec2 p, float t) {
	return sin(p.x * 0.45 + t * 1.1) * 0.5 + sin(p.y * 0.38 - t * 0.9) * 0.5
		+ sin((p.x + p.y) * 0.9 + t * 1.7) * 0.25 + sin((p.x - p.y) * 1.3 - t * 2.1) * 0.15;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += waves(wpos.xz, TIME) * wave_height;
	wpos.y = VERTEX.y;
}

void fragment() {
	float t = TIME;
	float e = 0.15;
	float h0 = waves(wpos.xz, t);
	float hx = waves(wpos.xz + vec2(e, 0.0), t);
	float hz = waves(wpos.xz + vec2(0.0, e), t);
	vec3 n_world = normalize(vec3(-(hx - h0) / e * 0.18, 1.0, -(hz - h0) / e * 0.18));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float depth_f = clamp((wpos.z - shore_z) / 30.0, 0.0, 1.0);
	vec3 base = mix(shallow.rgb, deep.rgb, depth_f);
	ALBEDO = mix(base, sky.rgb, 0.15 + 0.55 * fres);
	ROUGHNESS = 0.08;
	SPECULAR = 0.9;
	METALLIC = 0.0;
	ALPHA = mix(0.72, 0.95, max(depth_f, fres));
}
"""


static func build(parent: Node3D, map: TownMap, level: int) -> MeshInstance3D:
	var t := map.tile_m
	var first_row := map.size
	for y in map.size:
		if map.tiles[y].count("W") > map.size / 2:
			first_row = y
			break
	var plane := PlaneMesh.new()
	var depth := (map.size - first_row) * t + 200.0
	plane.size = Vector2(map.size * t + 400.0, depth)
	plane.subdivide_width = 96 if level >= 2 else 0
	plane.subdivide_depth = 48 if level >= 2 else 0
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = plane
	mi.position = Vector3(map.size * t * 0.5, -0.35, first_row * t + depth * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if level >= 1:
		var sh := Shader.new()
		sh.code = SHADER
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("wave_height", 0.12 if level >= 2 else 0.0)
		mat.set_shader_parameter("shore_z", first_row * t)
		mi.material_override = mat
	else:
		mi.material_override = Prims.flat(Color("#3f95bd"), true)
	parent.add_child(mi)
	return mi
