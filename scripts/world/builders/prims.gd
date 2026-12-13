class_name Prims
extends RefCounted
## Shared unit primitive meshes and flat-colour materials (GDD 4.2: built from Godot primitives only).

static var _box: BoxMesh
static var _prism: PrismMesh
static var _cyl: CylinderMesh
static var _sphere: SphereMesh
static var _capsule: CapsuleMesh


static func box() -> BoxMesh:
	if _box == null:
		_box = BoxMesh.new()
		_box.size = Vector3.ONE
	return _box


## Unit prism: triangle in the XY plane (apex up), extruded along Z.
static func prism() -> PrismMesh:
	if _prism == null:
		_prism = PrismMesh.new()
		_prism.size = Vector3.ONE
	return _prism


static func cylinder() -> CylinderMesh:
	if _cyl == null:
		_cyl = CylinderMesh.new()
		_cyl.top_radius = 0.5
		_cyl.bottom_radius = 0.5
		_cyl.height = 1.0
		_cyl.radial_segments = 8
		_cyl.rings = 1
	return _cyl


static func sphere() -> SphereMesh:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 0.5
		_sphere.height = 1.0
		_sphere.radial_segments = 10
		_sphere.rings = 6
	return _sphere


static func capsule() -> CapsuleMesh:
	if _capsule == null:
		_capsule = CapsuleMesh.new()
		_capsule.radius = 0.28
		_capsule.height = 1.1
		_capsule.radial_segments = 8
		_capsule.rings = 2
	return _capsule


## Flat colour material that takes the multimesh / vertex colour.
static func vertex_color_material(low_quality: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.metallic_specular = 0.2
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if low_quality else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return m


static func flat(color: Color, low_quality: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.metallic_specular = 0.2
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if low_quality else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return m


## Small deterministic hash -> 0..1 for per-building variation "by seed".
static func hash01(a: int, b: int, c: int = 0) -> float:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return float(absi(h) % 10007) / 10007.0


static var _cone: CylinderMesh


## Unit cone, base radius 0.5 at y = -0.5, tip at y = 0.5 (nón lá, roof tips).
static func cone() -> CylinderMesh:
	if _cone == null:
		_cone = CylinderMesh.new()
		_cone.top_radius = 0.0
		_cone.bottom_radius = 0.5
		_cone.height = 1.0
		_cone.radial_segments = 12
		_cone.rings = 1
	return _cone


## Merge primitive parts into one mesh with vertex colours: parts = [[Mesh, Transform3D, Color], ...].
static func merge(parts: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for part: Array in parts:
		var mesh: Mesh = part[0]
		var xf: Transform3D = part[1]
		var col: Color = part[2]
		var nb := xf.basis.inverse().transposed()
		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var base := verts.size()
			for i in v.size():
				verts.append(xf * v[i])
				norms.append((nb * n[i]).normalized())
				cols.append(col)
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for i in ix.size():
				idx.append(base + ix[i])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return am
