class_name PropsBuilder
extends RefCounted
## Small street props made of boxes, batched in MultiMeshes (GDD 4.1, 4.2): lamps, benches, boats,
## bulletin board, observation posts, lot fences, market stalls, beach umbrellas, motorbikes,
## flowers. Lamp heads use the "glow" group so night can light them with the windows.


## Lamps along roads every few tiles.
static func lamps(batch: MeshBatch, map: TownMap) -> int:
	var n := 0
	for y in map.size:
		for x in map.size:
			var c := Vector2i(x, y)
			if map.tile(c) != "=" or (x + y) % 4 != 0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nb := c + d
				if map.in_bounds(nb) and map.tile(nb) != "=" and map.tile(nb) != "W" and map.building_at(nb).is_empty():
					var p := map.cell_to_world(c) + Vector3(d.x, 0, d.y) * (map.tile_m * 0.55)
					var arm := -Vector3(d.x, 0, d.y)
					batch.box(p, Vector3(0.3, 0.3, 0.3), Color("#4a4f57"))
					batch.box(p, Vector3(0.14, 3.6, 0.14), Color("#3d434b"))
					batch.box(p + arm * 0.4 + Vector3(0, 3.5, 0), Vector3(0.12, 0.12, 0.12) + arm.abs() * 0.8, Color("#3d434b"))
					batch.box(p + arm * 0.8 + Vector3(0, 3.2, 0), Vector3(0.36, 0.28, 0.36), Color("#fff1c4"), 0.0, "glow")
					n += 1
					break
	return n


static func bench(batch: MeshBatch, p: Vector3) -> void:
	batch.box(p + Vector3(-0.65, 0, 0), Vector3(0.12, 0.42, 0.45), Color("#4a4f57"))
	batch.box(p + Vector3(0.65, 0, 0), Vector3(0.12, 0.42, 0.45), Color("#4a4f57"))
	batch.box(p + Vector3(0, 0.42, 0), Vector3(1.7, 0.1, 0.5), Color("#b07a4a"))
	batch.box(p + Vector3(0, 0.55, -0.22), Vector3(1.7, 0.45, 0.08), Color("#9c6a3e"))


static func boat(batch: MeshBatch, p: Vector3, v: float) -> void:
	var hull := Color("#d9534f").lerp(Color("#3f88c5"), v)
	var base := p + Vector3(0, -0.55, 0)
	batch.box(base, Vector3(1.6, 0.5, 3.6), hull)
	batch.box(base + Vector3(0, 0, 2.0), Vector3(1.0, 0.5, 0.5), hull)
	batch.box(base + Vector3(0, 0.5, 0), Vector3(1.6, 0.18, 3.8), Color("#f4efe6"))
	batch.box(base + Vector3(0, 0.6, -0.6), Vector3(1.1, 0.7, 1.2), Color("#e9d8b8"))
	batch.box(base + Vector3(0, 0.6, 0.6), Vector3(0.1, 3.2, 0.1), Color("#7a5238"))
	batch.box(base + Vector3(0.0, 1.6, 0.9), Vector3(0.05, 1.6, 0.9), Color("#fbfbf7"))


static func bulletin(batch: MeshBatch, p: Vector3) -> void:
	batch.box(p + Vector3(-0.8, 0, 0), Vector3(0.14, 2.0, 0.14), Color("#6d4c41"))
	batch.box(p + Vector3(0.8, 0, 0), Vector3(0.14, 2.0, 0.14), Color("#6d4c41"))
	batch.box(p + Vector3(0, 0.9, 0), Vector3(1.9, 1.1, 0.12), Color("#7a5238"))
	batch.box(p + Vector3(0, 1.0, 0.07), Vector3(1.7, 0.9, 0.04), Color("#f3e5c0"))
	var notes: Array[Color] = [Color("#ef9a9a"), Color("#90caf9"), Color("#fff59d"), Color("#a5d6a7")]
	for i in 4:
		batch.box(p + Vector3(-0.55 + i * 0.37, 1.15 - (i % 2) * 0.3, 0.1), Vector3(0.28, 0.32, 0.02), notes[i])
	batch.box(p + Vector3(0, 2.0, 0), Vector3(2.1, 0.12, 0.4), Color("#a33b2b"))


static func observation_post(batch: MeshBatch, p: Vector3) -> void:
	batch.box(p, Vector3(0.18, 1.3, 0.18), Color("#4f5bd5"))
	batch.box(p + Vector3(0, 1.3, 0), Vector3(0.45, 0.45, 0.45), Color("#ffca28"), 0.0, "glow")


static func lot_fence(batch: MeshBatch, map: TownMap, lot: Dictionary) -> void:
	var t := map.tile_m
	var x0 := int(lot["x"]) * t + 0.3
	var z0 := int(lot["y"]) * t + 0.3
	var sx := int(lot["w"]) * t - 0.6
	var sz := int(lot["h"]) * t - 0.6
	var col := Color("#d8c3a0")
	for rail: float in [0.35, 0.75]:
		batch.box(Vector3(x0 + sx * 0.5, rail, z0), Vector3(sx, 0.08, 0.06), col)
		batch.box(Vector3(x0 + sx * 0.5, rail, z0 + sz), Vector3(sx, 0.08, 0.06), col)
		batch.box(Vector3(x0, rail, z0 + sz * 0.5), Vector3(0.06, 0.08, sz), col)
		batch.box(Vector3(x0 + sx, rail, z0 + sz * 0.5), Vector3(0.06, 0.08, sz), col)
	var post := 0.0
	while post <= sx + 0.01:
		batch.box(Vector3(x0 + post, 0, z0), Vector3(0.12, 1.0, 0.12), col.darkened(0.15))
		batch.box(Vector3(x0 + post, 0, z0 + sz), Vector3(0.12, 1.0, 0.12), col.darkened(0.15))
		post += 1.5
	batch.box(Vector3(x0 + sx * 0.5, 0, z0 + sz * 0.5), Vector3(0.1, 1.0, 0.1), Color("#6d4c41"))
	batch.box(Vector3(x0 + sx * 0.5, 1.0, z0 + sz * 0.5), Vector3(1.2, 0.7, 0.06), Color("#fff3e0"))
	batch.box(Vector3(x0 + sx * 0.5, 1.25, z0 + sz * 0.5 + 0.04), Vector3(0.9, 0.12, 0.02), Color("#d9534f"))


const CANOPIES: Array[Color] = [Color("#e2694b"), Color("#3fb0a3"), Color("#f0b84f"), Color("#7e6bc4")]
const GOODS: Array[Color] = [Color("#ff8a65"), Color("#aed581"), Color("#ffd54f"), Color("#e57373"), Color("#81d4fa")]


## Market stall: table with goods and a striped canopy.
static func stall(batch: MeshBatch, p: Vector3, v: float) -> void:
	var canopy := CANOPIES[int(v * 4.0) % 4]
	for d: Vector3 in [Vector3(-0.9, 0, -0.6), Vector3(0.9, 0, -0.6), Vector3(-0.9, 0, 0.6), Vector3(0.9, 0, 0.6)]:
		batch.box(p + d, Vector3(0.08, 2.2, 0.08), Color("#8d6e63"))
	batch.box(p + Vector3(0, 0.75, 0), Vector3(2.0, 0.12, 1.3), Color("#b07a4a"))
	for i in 5:
		batch.box(p + Vector3(-0.75 + i * 0.37, 0.87, 0.1 * ((i % 2) * 2 - 1)), Vector3(0.3, 0.22, 0.3), GOODS[(i + int(v * 7.0)) % 5])
	for i in 5:
		batch.box(p + Vector3(-0.8 + i * 0.4, 2.2, 0), Vector3(0.4, 0.12, 1.6), canopy if i % 2 == 0 else Color("#fbfbf7"))


static func beach_umbrella(batch: MeshBatch, p: Vector3, v: float) -> void:
	var col := CANOPIES[int(v * 3.0) % 3]
	batch.box(p, Vector3(0.08, 2.3, 0.08), Color("#f4efe6"))
	batch.box(p + Vector3(0, 2.2, 0), Vector3(2.2, 0.12, 2.2), col)
	batch.box(p + Vector3(0, 2.32, 0), Vector3(1.3, 0.12, 1.3), Color("#fbfbf7"))
	batch.box(p + Vector3(0, 2.44, 0), Vector3(0.5, 0.12, 0.5), col)
	batch.box(p + Vector3(1.1, 0, 0.2), Vector3(0.7, 0.25, 1.8), Color("#fbfbf7"))
	batch.box(p + Vector3(1.1, 0.25, 0.85), Vector3(0.7, 0.4, 0.3), col)


const BIKES: Array[Color] = [Color("#d9534f"), Color("#3f88c5"), Color("#2e2e2e"), Color("#f2f2f2")]


static func motorbike(batch: MeshBatch, p: Vector3, yaw: float, v: float) -> void:
	var f := Vector3(sin(yaw), 0, cos(yaw))
	batch.box(p + f * 0.55, Vector3(0.12, 0.5, 0.5), Color("#222222"), yaw)
	batch.box(p - f * 0.55, Vector3(0.12, 0.5, 0.5), Color("#222222"), yaw)
	batch.box(p + Vector3(0, 0.3, 0), Vector3(0.32, 0.35, 1.1), BIKES[int(v * 4.0) % 4], yaw)
	batch.box(p - f * 0.15 + Vector3(0, 0.62, 0), Vector3(0.3, 0.12, 0.7), Color("#3b3b3b"), yaw)
	batch.box(p + f * 0.5 + Vector3(0, 0.6, 0), Vector3(0.6, 0.08, 0.08), Color("#555555"), yaw)


const PETALS: Array[Color] = [Color("#ff6f91"), Color("#ffd54f"), Color("#ffffff"), Color("#ba68c8")]


static func flowers(batch: MeshBatch, p: Vector3, seed_i: int) -> void:
	for i in 4:
		var h := Prims.hash01(seed_i, i, 9)
		var off := Vector3(h * 1.6 - 0.8, 0, Prims.hash01(i, seed_i, 4) * 1.6 - 0.8)
		batch.box(p + off, Vector3(0.06, 0.3, 0.06), Color("#4f9e3c"))
		batch.box(p + off + Vector3(0, 0.3, 0), Vector3(0.18, 0.14, 0.18), PETALS[int(h * 40.0) % 4])


## Flat boxy clouds high above the town (medium/high only).
static func clouds(parent: Node3D, map: TownMap, mat: Material) -> Node3D:
	var batch := MeshBatch.new()
	var span := map.size * map.tile_m
	for i in 14:
		var h := Prims.hash01(i, 5, 2)
		var p := Vector3(Prims.hash01(i, 1, 1) * (span + 200.0) - 100.0, 70.0 + h * 15.0, Prims.hash01(i, 2, 2) * (span + 160.0) - 120.0)
		var w := 14.0 + h * 18.0
		batch.box(p, Vector3(w, 3.0, w * 0.6), Color(1, 1, 1))
		batch.box(p + Vector3(w * 0.2, 2.0, 0), Vector3(w * 0.5, 2.5, w * 0.35), Color(1, 1, 1))
	var node := Node3D.new()
	node.name = "Clouds"
	parent.add_child(node)
	batch.build(node, mat)
	for c: Node in node.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
