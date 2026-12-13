class_name GrassBuilder
extends RefCounted
## Soft details on top of the block ground (Huy, Mốc 3: "mềm mại hơn, có cỏ"): grass tufts that
## sway in the wind and round bushes, drawn as two MultiMeshes (2 draw calls). Placed only on
## grass blocks of the town grid. Low: a few still tufts, no bushes; Medium/High: denser, swaying.

const TUFTS_PER_TILE := [4, 18, 30]
const BUSHES_PER_TILE := [0.0, 0.12, 0.2]

const SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform float sway = 0.12;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = VERTEX.y;
	float t = TIME * 1.7 + wp.x * 0.37 + wp.z * 0.23;
	VERTEX.x += sin(t) * sway * h * h * 2.0;
	VERTEX.z += cos(t * 0.8) * sway * h * h * 1.2;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}
"""


## Returns the number of tufts placed.
static func build(root: Node3D, grid: VoxelGrid, map: TownMap, level: int) -> int:
	var spots: Array[Vector3] = []
	var bushes: Array[Vector3] = []
	var per: int = TUFTS_PER_TILE[level]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for y in map.size:
		for x in map.size:
			if map.tile(Vector2i(x, y)) != ".":
				continue
			for i in per:
				var p := Vector3((x + rng.randf()) * map.tile_m, 0.0, (y + rng.randf()) * map.tile_m)
				if grid.get_block(floori(p.x), -1, floori(p.z)) == VoxelTown.GRASS and grid.get_block(floori(p.x), 0, floori(p.z)) == 0:
					spots.append(p)
			if rng.randf() < BUSHES_PER_TILE[level]:
				var b := Vector3((x + 0.2 + rng.randf() * 0.6) * map.tile_m, 0.0, (y + 0.2 + rng.randf() * 0.6) * map.tile_m)
				if grid.get_block(floori(b.x), -1, floori(b.z)) == VoxelTown.GRASS and grid.get_block(floori(b.x), 0, floori(b.z)) == 0:
					bushes.append(b)
	if spots.is_empty():
		return 0
	var mat: Material
	if level == 0:
		var m := Prims.vertex_color_material(true)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat = m
	else:
		var sh := Shader.new()
		sh.code = SHADER
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("sway", 0.14 if level == 2 else 0.1)
		mat = sm
	var mmi := _multimesh(tuft_mesh(), spots, rng, mat, 0.9, 1.6, true)
	mmi.name = "Grass"
	root.add_child(mmi)
	if not bushes.is_empty():
		var bm := Prims.vertex_color_material(level == 0)
		var b := _multimesh(bush_mesh(), bushes, rng, bm, 0.8, 1.4, false)
		b.name = "Bushes"
		root.add_child(b)
	return spots.size()


static func _multimesh(mesh: Mesh, at: Array[Vector3], rng: RandomNumberGenerator, mat: Material, s0: float, s1: float, tint: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		var s := rng.randf_range(s0, s1)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.25), s))
		mm.set_instance_transform(i, Transform3D(basis, at[i]))
		var c := Color(1, 1, 1)
		if tint:
			c = Color(1, 1, 1).lerp(Color("#e8f39a"), rng.randf() * 0.35)
		mm.set_instance_color(i, c.darkened(rng.randf() * 0.12))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


## Five thin tapered blades leaning out from the centre, dark green at the root, light at the tip.
static func tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var root_c := Color("#4f8f34")
	var tip_c := Color("#a9d86a")
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x) * 0.045
		var h := 0.32 + 0.12 * float(i % 3)
		var lean := dir * (0.1 + 0.04 * float(i % 2))
		st.set_color(root_c)
		st.add_vertex(-side)
		st.set_color(root_c)
		st.add_vertex(side)
		st.set_color(tip_c)
		st.add_vertex(lean + Vector3(0, h, 0))
	st.generate_normals()
	return st.commit()


## A soft round bush: a low-poly sphere squashed a little, shaded darker underneath.
static func bush_mesh() -> ArrayMesh:
	var sp := SphereMesh.new()
	sp.radius = 0.55
	sp.height = 0.85
	sp.radial_segments = 10
	sp.rings = 5
	var arrays := sp.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	for v in verts:
		cols.append(Color("#3f8a37").lerp(Color("#79bf4f"), clampf(v.y / 0.42 * 0.5 + 0.5, 0.0, 1.0)))
		pass
	for i in verts.size():
		verts[i].y += 0.3
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m
