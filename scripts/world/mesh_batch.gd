class_name MeshBatch
extends RefCounted
## Collects instances (transform + colour) per primitive mesh and turns each group into one
## MultiMeshInstance3D, so the whole static town is drawn in a handful of draw calls (GDD 4.3).

var _groups: Dictionary = {}  # key -> {mesh, xforms: Array[Transform3D], colors: Array[Color]}
var materials: Dictionary = {}  # key -> Material override (optional)


func add(key: String, mesh: Mesh, xform: Transform3D, color: Color) -> void:
	if not _groups.has(key):
		_groups[key] = {"mesh": mesh, "xforms": [], "colors": []}
	var g: Dictionary = _groups[key]
	(g["xforms"] as Array).append(xform)
	(g["colors"] as Array).append(color)


## A box with its base centred at `base` (y = bottom), size in metres, rotated by yaw.
func box(base: Vector3, size: Vector3, color: Color, yaw: float = 0.0, key: String = "box") -> void:
	var b := Basis(Vector3.UP, yaw).scaled(size)
	add(key, Prims.box(), Transform3D(b, base + Vector3(0, size.y * 0.5, 0)), color)


func count(key: String) -> int:
	return (_groups[key]["xforms"] as Array).size() if _groups.has(key) else 0


func build(parent: Node3D, default_material: Material) -> void:
	for key: String in _groups.keys():
		var g: Dictionary = _groups[key]
		var xs: Array = g["xforms"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = g["mesh"]
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
			mm.set_instance_color(i, g["colors"][i])
		var mi := MultiMeshInstance3D.new()
		mi.name = "MM_" + key
		mi.multimesh = mm
		mi.material_override = materials.get(key, default_material)
		parent.add_child(mi)
