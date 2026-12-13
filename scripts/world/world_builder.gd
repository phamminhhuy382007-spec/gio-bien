class_name WorldBuilder
extends RefCounted
## Builds the static town from data/map.json (GDD 4.1, 4.2): ground, tile overlays, buildings,
## trees, lamps, props and the sea. Everything static is batched into MultiMeshes.

const GROUND := Color("#b5d99c")
const TILE_COLORS := {
	"=": Color("#9e9e9e"), "p": Color("#e0cfb1"), ",": Color("#f3e2b3"),
	"D": Color("#a1887f"), "L": Color("#c8b49a"),
}

## Returns {"bulb_material": StandardMaterial3D, "water": MeshInstance3D, "lamps": int}.
static func build(root: Node3D, map: TownMap, districts_db: Dictionary, level: int) -> Dictionary:
	var low := level == 0
	var batch := MeshBatch.new()
	var t := map.tile_m
	# Ground: one plane under the land part of the map
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	var shore := map.size
	for y in map.size:
		if map.tiles[y].count("W") > map.size / 2:
			shore = y
			break
	var gp := PlaneMesh.new()
	gp.size = Vector2(map.size * t + 320.0, shore * t + 160.0)
	ground.mesh = gp
	ground.position = Vector3(map.size * t * 0.5, -0.05, shore * t - gp.size.y * 0.5)
	ground.material_override = Prims.flat(GROUND, low)
	root.add_child(ground)
	# Tile overlays (thin slabs); merge runs of the same tile in a row to save instances
	for y in map.size:
		var x := 0
		while x < map.size:
			var ch := map.tile(Vector2i(x, y))
			if not TILE_COLORS.has(ch):
				x += 1
				continue
			var x1 := x
			while x1 + 1 < map.size and map.tile(Vector2i(x1 + 1, y)) == ch:
				x1 += 1
			var w := (x1 - x + 1) * t
			var h := 0.08 if ch != "D" else 0.35
			batch.box(Vector3(x * t + w * 0.5, -0.04 if ch != "D" else -0.1, (y + 0.5) * t), Vector3(w, h, t), TILE_COLORS[ch], 0.0, "tile")
			x = x1 + 1
	# Road centre dashes
	for y in map.size:
		for x in map.size:
			var c := Vector2i(x, y)
			if map.tile(c) != "=" or (x + y) % 2 != 0:
				continue
			var horiz := map.tile(c + Vector2i(1, 0)) == "=" and map.tile(c + Vector2i(0, 1)) != "="
			batch.box(map.cell_to_world(c) + Vector3(0, 0.0, 0), Vector3(1.4, 0.02, 0.15) if horiz else Vector3(0.15, 0.02, 1.4), Color("#f5f5f5"), 0.0, "tile")
	# Buildings, roof colour by district
	var roof := {}
	for d: Dictionary in districts_db.get("districts", []):
		roof[str(d["id"])] = Color(str(d["roof_color"]))
	for b: Dictionary in map.buildings:
		HouseBuilder.add(batch, map, b, roof.get(str(b["district"]), Color("#e8a87c")))
	# Trees on T tiles, palms on sand
	for y in map.size:
		for x in map.size:
			var c := Vector2i(x, y)
			var ch := map.tile(c)
			var v := Prims.hash01(x, y, 7)
			if ch == "T":
				var on_sand := map.tile(c + Vector2i(0, -1)) == "," or map.tile(c + Vector2i(1, 0)) == "," or y >= 26
				TreeBuilder.add(batch, map.cell_to_world(c), on_sand, v)
			elif ch == "." and v < 0.06 and map.building_at(c).is_empty():
				TreeBuilder.add(batch, map.cell_to_world(c) + Vector3(v * 10.0 - 0.3, 0, 0.8), false, v * 8.0)
	var lamps := PropsBuilder.lamps(batch, map)
	var props: Dictionary = map.props
	for p: Array in props.get("benches", []):
		PropsBuilder.bench(batch, map.cell_to_world(Vector2i(int(p[0]), int(p[1]))))
	for i in (props.get("boats", []) as Array).size():
		var p: Array = props["boats"][i]
		PropsBuilder.boat(batch, map.cell_to_world(Vector2i(int(p[0]), int(p[1]))), Prims.hash01(i, 3))
	if props.has("bulletin_board"):
		var bb: Array = props["bulletin_board"]
		PropsBuilder.bulletin(batch, map.cell_to_world(Vector2i(int(bb[0]), int(bb[1]))) + Vector3(0, 0, -1.2))
	for o: Dictionary in map.observation_points:
		PropsBuilder.observation_post(batch, map.cell_to_world(Vector2i(int(o["x"]), int(o["y"]))) + Vector3(1.2, 0, 1.2))
	for lot: Dictionary in map.lots:
		PropsBuilder.lot_fence(batch, map, lot)
	# Bulbs get an emissive material so night can switch them on (GDD 4.2: emission only)
	var bulb_mat := Prims.vertex_color_material(low)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color("#ffd180")
	bulb_mat.emission_energy_multiplier = 0.0
	batch.materials["bulb"] = bulb_mat
	var mat := Prims.vertex_color_material(low)
	var holder := Node3D.new()
	holder.name = "Static"
	root.add_child(holder)
	batch.build(holder, mat)
	for mi: Node in holder.get_children():
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mi.name == "MM_tile" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var water := WaterBuilder.build(root, map, level > 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"bulb_material": bulb_mat, "water": water, "lamps": lamps}
