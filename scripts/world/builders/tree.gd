class_name TreeBuilder
extends RefCounted
## Trees: cylinder trunk + sphere crown; palms on sand (GDD 4.2).


static func add(batch: MeshBatch, pos: Vector3, palm: bool, v: float) -> void:
	if palm:
		var trunk_h := 4.5 + v
		batch.add("cyl", Prims.cylinder(), Transform3D(Basis().scaled(Vector3(0.35, trunk_h, 0.35)), pos + Vector3(0, trunk_h * 0.5, 0)), Color("#a1887f"))
		batch.add("sphere", Prims.sphere(), Transform3D(Basis().scaled(Vector3(2.6, 0.9, 2.6)), pos + Vector3(0, trunk_h, 0)), Color("#7cb342"))
	else:
		var s := 2.6 + v * 1.2
		batch.add("cyl", Prims.cylinder(), Transform3D(Basis().scaled(Vector3(0.45, 2.0, 0.45)), pos + Vector3(0, 1.0, 0)), Color("#8d6e63"))
		batch.add("sphere", Prims.sphere(), Transform3D(Basis().scaled(Vector3(s, s * 0.9, s)), pos + Vector3(0, 2.0 + s * 0.4, 0)),
			Color("#81c784").lerp(Color("#a5d6a7"), v))
