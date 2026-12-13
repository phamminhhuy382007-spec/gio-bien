class_name VoxelMesher
extends RefCounted
## Turns a VoxelGrid into chunk meshes: only faces next to air are drawn, each vertex gets
## ambient occlusion from its 3 neighbours (soft corner shadows of the block style) and each block
## a small colour variation. Glowing blocks (windows, lamps) go to a second surface so night can
## light them by changing one material.

const CHUNK := 32
const AO_CURVE: Array[float] = [0.5, 0.68, 0.84, 1.0]
# face normal, then the two in-plane axes (u, v) used to walk the 4 corners
const FACES: Array = [
	[Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)],
	[Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 1, 0)],
	[Vector3i(0, 1, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 0)],
	[Vector3i(0, -1, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1)],
	[Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(0, 1, 0)],
	[Vector3i(0, 0, -1), Vector3i(0, 1, 0), Vector3i(1, 0, 0)],
]

var grid: VoxelGrid
var palette: Dictionary  # id -> {"color": Color, "glow": bool, "noise": float}
var skip_bottom := true  # nobody sees the underside of the town


func _init(g: VoxelGrid, pal: Dictionary) -> void:
	grid = g
	palette = pal


func _solid(x: int, y: int, z: int) -> bool:
	return grid.get_block(x, y, z) != 0


## Builds one MeshInstance3D per chunk of columns under `parent`.
func build(parent: Node3D, mat: Material, glow_mat: Material) -> int:
	var faces := 0
	var cx0 := floori(float(grid.ox) / CHUNK)
	var cz0 := floori(float(grid.oz) / CHUNK)
	var cx1 := floori(float(grid.ox + grid.sx - 1) / CHUNK)
	var cz1 := floori(float(grid.oz + grid.sz - 1) / CHUNK)
	for cz in range(cz0, cz1 + 1):
		for cx in range(cx0, cx1 + 1):
			var out := _chunk(cx * CHUNK, cz * CHUNK)
			faces += int(out["faces"])
			var mesh: ArrayMesh = out["mesh"]
			if mesh.get_surface_count() == 0:
				continue
			var mi := MeshInstance3D.new()
			mi.name = "Chunk_%d_%d" % [cx, cz]
			mi.mesh = mesh
			for s in mesh.get_surface_count():
				mi.set_surface_override_material(s, glow_mat if mesh.surface_get_name(s) == "glow" else mat)
			parent.add_child(mi)
	return faces


func _chunk(x0: int, z0: int) -> Dictionary:
	var sets := {"base": _new_set(), "glow": _new_set()}
	var faces := 0
	var xa := maxi(x0, grid.ox)
	var xb := mini(x0 + CHUNK, grid.ox + grid.sx)
	var za := maxi(z0, grid.oz)
	var zb := mini(z0 + CHUNK, grid.oz + grid.sz)
	for y in range(grid.oy, grid.oy + grid.sy):
		for z in range(za, zb):
			for x in range(xa, xb):
				var t := grid.data[grid.index(x, y, z)]
				if t == 0:
					continue
				var info: Dictionary = palette.get(t, {"color": Color.MAGENTA})
				var base: Color = info["color"]
				var nz := float(info.get("noise", 0.07))
				var h := _hash(x, y, z)
				var col := base * (1.0 - nz + 2.0 * nz * h)
				col.a = 1.0 - float(info.get("pattern", 0)) * 0.25  # the town shader reads the pattern
				var set: FaceSet = sets["glow" if bool(info.get("glow", false)) else "base"]
				for f: Array in FACES:
					var n: Vector3i = f[0]
					if skip_bottom and n.y == -1:
						continue
					if _solid(x + n.x, y + n.y, z + n.z):
						continue
					_face(set, Vector3i(x, y, z), n, f[1], f[2], col)
					faces += 1
	var mesh := ArrayMesh.new()
	for key: String in ["base", "glow"]:
		var s: FaceSet = sets[key]
		if s.v.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = s.v
		arr[Mesh.ARRAY_NORMAL] = s.n
		arr[Mesh.ARRAY_COLOR] = s.c
		arr[Mesh.ARRAY_INDEX] = s.i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_name(mesh.get_surface_count() - 1, key)
	return {"mesh": mesh, "faces": faces}


class FaceSet:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()


func _new_set() -> FaceSet:
	return FaceSet.new()


func _face(s: FaceSet, p: Vector3i, n: Vector3i, u: Vector3i, v: Vector3i, col: Color) -> void:
	# The face lies on the side of the block given by n; its corners are walked along u and v.
	var origin := Vector3(p) + Vector3(maxi(n.x, 0), maxi(n.y, 0), maxi(n.z, 0))
	var front := p + n
	var start := s.v.size()
	var ao: Array[int] = []
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
		var du := u if corner.x == 1 else -u
		var dv := v if corner.y == 1 else -v
		var s1 := _solid_v(front + du)
		var s2 := _solid_v(front + dv)
		var c := _solid_v(front + du + dv)
		var a := 0 if (s1 and s2) else 3 - int(s1) - int(s2) - int(c)
		ao.append(a)
		s.v.append(origin + Vector3(u) * corner.x + Vector3(v) * corner.y)
		s.n.append(Vector3(n))
		s.c.append(Color(col.r * AO_CURVE[a], col.g * AO_CURVE[a], col.b * AO_CURVE[a], col.a))
	# Godot treats clockwise triangles as front faces; flip the diagonal so the darker corners do not smear across the quad
	if ao[0] + ao[2] > ao[1] + ao[3]:
		s.i.append_array([start, start + 2, start + 1, start, start + 3, start + 2])
	else:
		s.i.append_array([start + 1, start + 3, start + 2, start + 1, start, start + 3])


func _solid_v(p: Vector3i) -> bool:
	return grid.get_block(p.x, p.y, p.z) != 0


static func _hash(x: int, y: int, z: int) -> float:
	var h := (x * 73856093) ^ (y * 19349663) ^ (z * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return float(absi(h) % 1000) / 1000.0
