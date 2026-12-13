class_name WaterBuilder
extends RefCounted
## Sea: one PlaneMesh; waves by a small vertex shader, off on the Low graphics level (GDD 4.2).

const SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 shallow : source_color = vec4(0.45, 0.78, 0.86, 1.0);
uniform vec4 deep : source_color = vec4(0.22, 0.55, 0.75, 1.0);
uniform float wave = 1.0;
varying float h;
void vertex() {
	float t = TIME * 0.8;
	h = sin(VERTEX.x * 0.35 + t) * 0.5 + cos(VERTEX.z * 0.3 + t * 1.3) * 0.5;
	VERTEX.y += h * 0.18 * wave;
}
void fragment() {
	ALBEDO = mix(deep.rgb, shallow.rgb, 0.5 + 0.5 * h * wave);
	ROUGHNESS = 0.25;
	SPECULAR = 0.6;
}
"""


static func build(parent: Node3D, map: TownMap, waves: bool) -> MeshInstance3D:
	var t := map.tile_m
	var first_row := map.size
	for y in map.size:
		if map.tiles[y].count("W") > map.size / 2:
			first_row = y
			break
	var plane := PlaneMesh.new()
	var depth := (map.size - first_row) * t + 160.0
	plane.size = Vector2(map.size * t + 320.0, depth)
	plane.subdivide_width = 48 if waves else 0
	plane.subdivide_depth = 24 if waves else 0
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = plane
	mi.position = Vector3(map.size * t * 0.5, -0.25, first_row * t + depth * 0.5)
	if waves:
		var sh := Shader.new()
		sh.code = SHADER
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mi.material_override = mat
	else:
		mi.material_override = Prims.flat(Color("#5fa8c8"), true)
	parent.add_child(mi)
	return mi
