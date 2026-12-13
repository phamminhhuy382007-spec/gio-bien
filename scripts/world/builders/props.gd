class_name PropsBuilder
extends RefCounted
## Street lamps, benches, boats, bulletin board, observation posts, lot fences (GDD 4.1, 4.2).


## Lamps along roads every few tiles; bulbs go in their own group so night can light them.
static func lamps(batch: MeshBatch, map: TownMap) -> int:
	var n := 0
	for y in map.size:
		for x in map.size:
			var c := Vector2i(x, y)
			if map.tile(c) != "=" or (x + y) % 4 != 0:
				continue
			# put the lamp on the edge of the road next to a non-road tile
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nb := c + d
				if map.in_bounds(nb) and map.tile(nb) != "=" and map.tile(nb) != "W":
					var p := map.cell_to_world(c) + Vector3(d.x, 0, d.y) * (map.tile_m * 0.45)
					batch.add("cyl", Prims.cylinder(), Transform3D(Basis().scaled(Vector3(0.12, 3.2, 0.12)), p + Vector3(0, 1.6, 0)), Color("#546e7a"))
					batch.add("bulb", Prims.sphere(), Transform3D(Basis().scaled(Vector3(0.45, 0.45, 0.45)), p + Vector3(0, 3.3, 0)), Color("#fff8e1"))
					n += 1
					break
	return n


static func bench(batch: MeshBatch, p: Vector3) -> void:
	batch.box(p, Vector3(1.6, 0.45, 0.5), Color("#a1887f"))
	batch.box(p + Vector3(0, 0.45, -0.22), Vector3(1.6, 0.5, 0.08), Color("#8d6e63"))


static func boat(batch: MeshBatch, p: Vector3, v: float) -> void:
	var col := Color("#e57373").lerp(Color("#64b5f6"), v)
	batch.box(p + Vector3(0, -0.2, 0), Vector3(1.8, 0.7, 4.2), col)
	batch.box(p + Vector3(0, 0.15, 0), Vector3(1.4, 0.15, 3.6), Color("#d7ccc8"))
	batch.add("cyl", Prims.cylinder(), Transform3D(Basis().scaled(Vector3(0.1, 3.0, 0.1)), p + Vector3(0, 1.7, 0.3)), Color("#795548"))


static func bulletin(batch: MeshBatch, p: Vector3) -> void:
	batch.box(p + Vector3(-0.7, 0, 0), Vector3(0.12, 1.8, 0.12), Color("#6d4c41"))
	batch.box(p + Vector3(0.7, 0, 0), Vector3(0.12, 1.8, 0.12), Color("#6d4c41"))
	batch.box(p + Vector3(0, 0.9, 0), Vector3(1.8, 1.0, 0.1), Color("#ffe082"))


static func observation_post(batch: MeshBatch, p: Vector3) -> void:
	batch.add("cyl", Prims.cylinder(), Transform3D(Basis().scaled(Vector3(0.25, 1.4, 0.25)), p + Vector3(0, 0.7, 0)), Color("#5c6bc0"))
	batch.add("sphere", Prims.sphere(), Transform3D(Basis().scaled(Vector3(0.5, 0.5, 0.5)), p + Vector3(0, 1.55, 0)), Color("#ffca28"))


static func lot_fence(batch: MeshBatch, map: TownMap, lot: Dictionary) -> void:
	var t := map.tile_m
	var x0 := int(lot["x"]) * t + 0.3
	var z0 := int(lot["y"]) * t + 0.3
	var sx := int(lot["w"]) * t - 0.6
	var sz := int(lot["h"]) * t - 0.6
	var col := Color("#bcaaa4")
	batch.box(Vector3(x0 + sx * 0.5, 0, z0), Vector3(sx, 0.6, 0.08), col)
	batch.box(Vector3(x0 + sx * 0.5, 0, z0 + sz), Vector3(sx, 0.6, 0.08), col)
	batch.box(Vector3(x0, 0, z0 + sz * 0.5), Vector3(0.08, 0.6, sz), col)
	batch.box(Vector3(x0 + sx, 0, z0 + sz * 0.5), Vector3(0.08, 0.6, sz), col)
	batch.box(Vector3(x0 + sx * 0.5, 0, z0 + sz * 0.5), Vector3(0.9, 1.2, 0.08), Color("#fff3e0"))  # "for rent" sign
