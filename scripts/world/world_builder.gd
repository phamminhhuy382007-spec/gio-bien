class_name WorldBuilder
extends RefCounted
## Builds the static town (GDD 4.1, 4.2) in a block style: VoxelTown fills a grid of 1 m blocks,
## VoxelMesher turns it into chunk meshes with corner shading; props are batched boxes.

## Returns {"glow_material", "water", "lamps", "faces", "clouds"}.
static func build(root: Node3D, map: TownMap, _districts_db: Dictionary, level: int) -> Dictionary:
	var low := level == 0
	var t := map.tile_m
	var town := VoxelTown.new(map, not low)
	var grid := town.build()
	var mat := Prims.vertex_color_material(low)
	var block_mat := TownMaterials.blocks(low)
	var glow_mat := Prims.vertex_color_material(low)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("#ffc46b")
	glow_mat.emission_energy_multiplier = 0.0
	var mesher := VoxelMesher.new(grid, VoxelTown.PALETTE)
	var vox := Node3D.new()
	vox.name = "Blocks"
	root.add_child(vox)
	var faces := mesher.build(vox, block_mat, glow_mat)
	# Flat ground beyond the block area
	var ground := MeshInstance3D.new()
	ground.name = "FarGround"
	var gp := PlaneMesh.new()
	gp.size = Vector2(map.size * t + 400.0, town.shore_row * t + 200.0)
	ground.mesh = gp
	ground.position = Vector3(map.size * t * 0.5, -0.03, town.shore_row * t - gp.size.y * 0.5)
	ground.material_override = Prims.flat(VoxelTown.PALETTE[VoxelTown.GRASS]["color"], low)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ground)
	# Props
	var batch := MeshBatch.new()
	var lamps := PropsBuilder.lamps(batch, map)
	var props: Dictionary = map.props
	for p: Array in props.get("benches", []):
		PropsBuilder.bench(batch, map.cell_to_world(Vector2i(int(p[0]), int(p[1]))))
	for i in (props.get("boats", []) as Array).size():
		var p: Array = props["boats"][i]
		PropsBuilder.boat(batch, map.cell_to_world(Vector2i(int(p[0]), int(p[1]))), Prims.hash01(i, 3))
	if props.has("bulletin_board"):
		var bb: Array = props["bulletin_board"]
		PropsBuilder.bulletin(batch, map.cell_to_world(Vector2i(int(bb[0]), int(bb[1]))) + Vector3(0, 0, -1.4))
	for o: Dictionary in map.observation_points:
		PropsBuilder.observation_post(batch, map.cell_to_world(Vector2i(int(o["x"]), int(o["y"]))) + Vector3(1.4, 0, 1.4))
	for lot: Dictionary in map.lots:
		PropsBuilder.lot_fence(batch, map, lot)
	_decorate(batch, map, low)
	for sh: Array in town.shapes:
		var key := str(sh[0])
		var mesh: Mesh = Prims.box()
		if key == "prism":
			mesh = Prims.prism()
		elif key.begins_with("cyl"):
			mesh = Prims.cylinder()
		batch.add(key, mesh, sh[1], sh[2])
	batch.materials["roof"] = TownMaterials.roof(low)
	batch.materials["prism"] = block_mat
	batch.materials["cyl_glow"] = glow_mat
	for d: Array in town.details:
		batch.box(d[0], d[1], d[2], 0.0, d[3])
	for l: Array in town.labels:
		var lab := Label3D.new()
		lab.text = str(l[2])
		lab.font_size = 56
		lab.pixel_size = 0.006
		lab.outline_size = 10
		lab.modulate = Color("#fffaf0")
		lab.outline_modulate = Color(0.12, 0.1, 0.08, 0.9)
		lab.position = l[0]
		lab.rotation.y = float(l[1])
		lab.double_sided = false
		root.add_child(lab)
	batch.materials["glow"] = glow_mat
	var holder := Node3D.new()
	holder.name = "Props"
	root.add_child(holder)
	batch.build(holder, mat)
	var grass := GrassBuilder.build(root, grid, map, level)
	var water := WaterBuilder.build(root, map, level)
	var clouds: Node3D = null
	if not low:
		var cloud_mat := StandardMaterial3D.new()
		cloud_mat.albedo_color = Color(1, 1, 1, 0.85)
		cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		clouds = PropsBuilder.clouds(root, map, cloud_mat)
	return {"glow_material": glow_mat, "water": water, "lamps": lamps, "faces": faces, "clouds": clouds, "grass": grass}


## Stalls on the harbour square, umbrellas on the beach, motorbikes by shops, flowers on grass.
static func _decorate(batch: MeshBatch, map: TownMap, low: bool) -> void:
	for y in map.size:
		for x in map.size:
			var c := Vector2i(x, y)
			var ch := map.tile(c)
			var v := Prims.hash01(x, y, 21)
			var p := map.cell_to_world(c)
			if ch == "p" and y >= 23 and x % 2 == 0:
				PropsBuilder.stall(batch, p + Vector3(0, 0, -1.0 if y % 2 == 0 else 1.0), v)
			elif ch == "," and y == 26 and x % 3 == 1:
				PropsBuilder.beach_umbrella(batch, p + Vector3(0, 0, 0.6), v)
			elif ch == "." and not low and v < 0.18 and map.building_at(c).is_empty():
				PropsBuilder.flowers(batch, p + Vector3(v * 4.0 - 0.4, 0, 0.9), x * 37 + y)
	for b: Dictionary in map.buildings:
		var kind := str(b["kind"])
		if kind != "vendor" and kind != "rival" and kind != "player" and kind != "house":
			continue
		var v := Prims.hash01(int(b["x"]), int(b["y"]), 5)
		if kind == "house" and v < 0.5:
			continue
		var door := map.cell_to_world(map.door_cell(b))
		var side := Vector3(1.3, 0, 0) if absf(door.x - (int(b["x"]) + int(b["w"]) * 0.5) * map.tile_m) < absf(door.z - (int(b["y"]) + int(b["h"]) * 0.5) * map.tile_m) else Vector3(0, 0, 1.3)
		PropsBuilder.motorbike(batch, door + side + side.normalized() * 0.2, PI * 0.5 if side.x == 0.0 else 0.0, v)
		if kind != "house" and v > 0.4:
			PropsBuilder.motorbike(batch, door - side, PI * 0.5 if side.x == 0.0 else 0.0, 1.0 - v)
