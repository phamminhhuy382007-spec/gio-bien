class_name VoxelTown
extends RefCounted
## Fills a VoxelGrid with the town of data/map.json in a block style of our own (GDD 4.1, 4.2):
## terrain by tile type, buildings (walls, windows, doors, awnings, stepped roofs), trees, pier.
## One map tile = 4 × 4 blocks. Ground blocks sit at y = -1 so people walk on y = 0.

const B := 4  # blocks per tile
const FLOOR_H := 4

enum {
	AIR, GRASS, GRASS2, DIRT, ROAD, ROAD_LINE, SIDEWALK, PLAZA_A, PLAZA_B, SAND, SEA_FLOOR, PLANK,
	WALL_0, WALL_1, WALL_2, WALL_3, WALL_4, WALL_5, STONE, TRIM, GLASS, GLASS_OFFICE, DOOR,
	ROOF_0, ROOF_1, ROOF_2, ROOF_3, ROOF_4, ROOF_FLAT, TRUNK, LEAF_0, LEAF_1, LEAF_PALM,
	AWN_PLAYER, AWN_RIVAL, AWN_VENDOR, AWN_WHITE, TANK, HEDGE, LOT_DIRT, PALM_TRUNK, SIGN_PLAYER,
	WINDOW_FRAME, BALCONY, CONCRETE,
}

const PALETTE := {
	GRASS: {"color": Color("#79b84a"), "noise": 0.09}, GRASS2: {"color": Color("#8cc657"), "noise": 0.09},
	DIRT: {"color": Color("#8a6a48")}, ROAD: {"color": Color("#5b5f66"), "noise": 0.05},
	ROAD_LINE: {"color": Color("#ecebe4"), "noise": 0.03}, SIDEWALK: {"color": Color("#c2bcb0"), "noise": 0.05},
	PLAZA_A: {"color": Color("#e2cfa9"), "noise": 0.05}, PLAZA_B: {"color": Color("#cdb48a"), "noise": 0.05},
	SAND: {"color": Color("#f0dca6"), "noise": 0.05}, SEA_FLOOR: {"color": Color("#d4c08e"), "noise": 0.08},
	PLANK: {"color": Color("#a27850"), "noise": 0.1},
	WALL_0: {"color": Color("#f6efe1"), "noise": 0.03}, WALL_1: {"color": Color("#f4dcb4"), "noise": 0.03},
	WALL_2: {"color": Color("#d8e9ee"), "noise": 0.03}, WALL_3: {"color": Color("#f7d3d9"), "noise": 0.03},
	WALL_4: {"color": Color("#d9edd8"), "noise": 0.03}, WALL_5: {"color": Color("#fbe6a6"), "noise": 0.03},
	STONE: {"color": Color("#9a9184"), "noise": 0.08}, TRIM: {"color": Color("#ffffff"), "noise": 0.02},
	GLASS: {"color": Color("#8fc6dc"), "noise": 0.06, "glow": true},
	GLASS_OFFICE: {"color": Color("#7fb3cf"), "noise": 0.05, "glow": true},
	DOOR: {"color": Color("#7a5238"), "noise": 0.05},
	ROOF_0: {"color": Color("#d9824f"), "noise": 0.06}, ROOF_1: {"color": Color("#5fa9cf"), "noise": 0.06},
	ROOF_2: {"color": Color("#8f8fb8"), "noise": 0.06}, ROOF_3: {"color": Color("#86b96a"), "noise": 0.06},
	ROOF_4: {"color": Color("#e2b25a"), "noise": 0.06}, ROOF_FLAT: {"color": Color("#a7a29a"), "noise": 0.05},
	TRUNK: {"color": Color("#6f4d32"), "noise": 0.08}, LEAF_0: {"color": Color("#4f9e3c"), "noise": 0.12},
	LEAF_1: {"color": Color("#6bb546"), "noise": 0.12}, LEAF_PALM: {"color": Color("#7fbf45"), "noise": 0.1},
	AWN_PLAYER: {"color": Color("#3fb0a3"), "noise": 0.02}, AWN_RIVAL: {"color": Color("#e2694b"), "noise": 0.02},
	AWN_VENDOR: {"color": Color("#f0b84f"), "noise": 0.02}, AWN_WHITE: {"color": Color("#fbfbf7"), "noise": 0.02},
	TANK: {"color": Color("#3f7fcf"), "noise": 0.04}, HEDGE: {"color": Color("#3e8a3a"), "noise": 0.12},
	LOT_DIRT: {"color": Color("#b39672"), "noise": 0.1}, PALM_TRUNK: {"color": Color("#a08060"), "noise": 0.1},
	SIGN_PLAYER: {"color": Color("#fff4d6"), "noise": 0.0, "glow": true},
	WINDOW_FRAME: {"color": Color("#fdfdfb"), "noise": 0.02}, BALCONY: {"color": Color("#cfc8bc"), "noise": 0.04},
	CONCRETE: {"color": Color("#bdb8ae"), "noise": 0.05},
}
const WALLS: Array[int] = [WALL_0, WALL_1, WALL_2, WALL_3, WALL_4, WALL_5]
const ROOF_BY_DISTRICT := {"old_market": ROOF_0, "school": ROOF_1, "new_street": ROOF_2, "residential": ROOF_3, "harbor": ROOF_4}
const AWNING := {"player": AWN_PLAYER, "rival": AWN_RIVAL, "vendor": AWN_VENDOR}
const FLAT_ROOF := ["office", "bank", "school"]

var map: TownMap
var grid: VoxelGrid
var shore_row := 32
var detail := true


static func roof_layers(b: Dictionary) -> int:
	if FLAT_ROOF.has(str(b["kind"])):
		return 1
	var across := mini(int(b["w"]), int(b["h"])) * B - 2
	return mini(4, ceili(across / 2.0))


## Height of the highest block of a building (for camera occlusion).
static func building_top(b: Dictionary) -> float:
	var extra := 3.0 if FLAT_ROOF.has(str(b["kind"])) else 0.0  # water tank
	return float(int(b.get("floors", 1)) * FLOOR_H + roof_layers(b)) + extra


func _init(m: TownMap, with_detail: bool = true) -> void:
	map = m
	detail = with_detail
	for y in map.size:
		if map.tiles[y].count("W") > map.size / 2:
			shore_row = y
			break
	var depth := shore_row * B + 40
	grid = VoxelGrid.new(Vector3i(-16, -4, -16), Vector3i(map.size * B + 32, 30, depth + 16))


func build() -> VoxelGrid:
	_terrain()
	for b: Dictionary in map.buildings:
		_building(b)
	_trees()
	return grid


func _tile_at_block(x: int, z: int) -> String:
	var c := Vector2i(floori(float(x) / B), floori(float(z) / B))
	if c.x < 0 or c.x >= map.size or c.y < 0:
		return "."
	if c.y >= map.size:
		return "W"
	return map.tile(c)


func _terrain() -> void:
	for z in range(grid.oz, grid.oz + grid.sz):
		for x in range(grid.ox, grid.ox + grid.sx):
			var ch := _tile_at_block(x, z)
			var h := VoxelMesher._hash(x, 7, z)
			match ch:
				"W":
					grid.set_block(x, -4, z, SEA_FLOOR)
					if h < 0.25:
						grid.set_block(x, -3, z, SEA_FLOOR)
				"D":
					grid.set_block(x, -4, z, SEA_FLOOR)
					grid.set_block(x, -1, z, PLANK)
					if (x % 4 == 0 or x % 4 == 3) and z % 4 == 0:
						grid.fill(Vector3i(x, -3, z), Vector3i(x, -2, z), TRUNK)  # pier posts
				_:
					var t := _ground_block(ch, x, z, h)
					grid.set_block(x, -1, z, t)
					# land next to the sea shows its side down to the sea floor
					if _tile_at_block(x, z + 1) == "W" or _tile_at_block(x + 1, z) == "W" or _tile_at_block(x - 1, z) == "W" or _tile_at_block(x, z - 1) == "W":
						grid.fill(Vector3i(x, -4, z), Vector3i(x, -2, z), SAND)


func _ground_block(ch: String, x: int, z: int, h: float) -> int:
	match ch:
		"=":
			# lane dashes along the middle of straight roads
			var lx := posmod(x, B)
			var lz := posmod(z, B)
			var horiz := _tile_at_block(x + B, z) == "=" and _tile_at_block(x, z + B) != "=" and _tile_at_block(x, z - B) != "="
			var vert := _tile_at_block(x, z + B) == "=" and _tile_at_block(x + B, z) != "=" and _tile_at_block(x - B, z) != "="
			if horiz and lz == 2 and posmod(x, 6) < 3:
				return ROAD_LINE
			if vert and lx == 2 and posmod(z, 6) < 3:
				return ROAD_LINE
			return ROAD
		"p":
			return PLAZA_A if (floori(x / 2.0) + floori(z / 2.0)) % 2 == 0 else PLAZA_B
		",":
			return SAND
		"L":
			return LOT_DIRT
		_:
			# sidewalk ring along roads, grass elsewhere
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if _tile_at_block(x + d.x, z + d.y) == "=":
					return SIDEWALK
			return GRASS2 if h < 0.35 else GRASS


func _building(b: Dictionary) -> void:
	var kind := str(b["kind"])
	var x0 := int(b["x"]) * B + 1
	var z0 := int(b["y"]) * B + 1
	var x1 := (int(b["x"]) + int(b["w"])) * B - 2
	var z1 := (int(b["y"]) + int(b["h"])) * B - 2
	var floors := int(b.get("floors", 1))
	var hgt := floors * FLOOR_H
	var v := Prims.hash01(int(b["x"]), int(b["y"]))
	var wall: int = WALLS[int(v * WALLS.size()) % WALLS.size()]
	if kind == "civic":
		wall = WALL_0
	elif kind == "office" or kind == "bank":
		wall = CONCRETE
	# facade toward the door cell
	var door := map.door_cell(b)
	var dc := Vector2((door.x + 0.5) * B, (door.y + 0.5) * B)
	var cx := (x0 + x1 + 1) * 0.5
	var cz := (z0 + z1 + 1) * 0.5
	var dir := dc - Vector2(cx, cz)
	var face_x := absf(dir.x) / (x1 - x0 + 1) > absf(dir.y) / (z1 - z0 + 1)
	var sgn := int(signf(dir.x if face_x else dir.y))
	# shell
	for y in range(0, hgt):
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				var edge_x := x == x0 or x == x1
				var edge_z := z == z0 or z == z1
				if not (edge_x or edge_z):
					continue
				var t := wall
				if y == 0:
					t = STONE
				elif edge_x and edge_z:
					t = TRIM if kind != "office" and kind != "bank" else STONE
				elif y % FLOOR_H == 0:
					t = TRIM if kind == "office" or kind == "bank" else wall
				else:
					# windows on every facade (pairs separated by wall)
					var along := (z - z0) if edge_x else (x - x0)
					var length := (z1 - z0) if edge_x else (x1 - x0)
					var row := y % FLOOR_H
					if kind == "office" or kind == "bank":
						if row != 3 and along > 0 and along < length:
							t = GLASS_OFFICE
					elif row >= 1 and row <= 2 and along > 0 and along < length and along % 3 != 0:
						t = GLASS
				grid.set_block(x, y, z, t)
	# facade details: door, shop front, awning, balconies
	var fx := (x1 + 1 if sgn > 0 else x0 - 1) if face_x else 0
	var fz := (z1 + 1 if sgn > 0 else z0 - 1) if not face_x else 0
	var wall_coord := (x1 if sgn > 0 else x0) if face_x else (z1 if sgn > 0 else z0)
	var lo := z0 if face_x else x0
	var hi := z1 if face_x else x1
	var door_along := clampi(roundi(dc.y if face_x else dc.x) - 1, lo + 1, hi - 2)
	var put := func(along: int, y: int, out: int, t: int) -> void:
		if face_x:
			grid.set_block(wall_coord + out * sgn, y, along, t)
		else:
			grid.set_block(along, y, wall_coord + out * sgn, t)
	var is_shop := AWNING.has(kind)
	if is_shop:
		# big shop window on the ground floor
		for a in range(lo + 1, hi):
			for y in range(1, 3):
				put.call(a, y, 0, GLASS)
	for a in range(door_along, door_along + 2):
		for y in range(0, 3):
			put.call(a, y, 0, DOOR)
	if is_shop:
		var col: int = AWNING[kind]
		for a in range(lo, hi + 1):
			put.call(a, 3, 1, col if (a - lo) % 2 == 0 else AWN_WHITE)
	if detail and not is_shop and floors >= 2 and kind != "office" and kind != "bank" and kind != "school":
		for f in range(1, floors):
			for a in range(lo + 1, hi):
				put.call(a, f * FLOOR_H, 1, BALCONY)
	# roof
	var roof: int = ROOF_BY_DISTRICT.get(str(b["district"]), ROOF_0)
	if FLAT_ROOF.has(kind):
		grid.fill(Vector3i(x0, hgt, z0), Vector3i(x1, hgt, z1), ROOF_FLAT)
		for x in range(x0, x1 + 1):
			grid.set_block(x, hgt + 1, z0, ROOF_FLAT)
			grid.set_block(x, hgt + 1, z1, ROOF_FLAT)
		for z in range(z0, z1 + 1):
			grid.set_block(x0, hgt + 1, z, ROOF_FLAT)
			grid.set_block(x1, hgt + 1, z, ROOF_FLAT)
		if detail:  # rooftop water tank
			var tx := x1 - 3
			var tz := z0 + 2
			grid.fill(Vector3i(tx, hgt + 1, tz), Vector3i(tx + 1, hgt + 1, tz + 1), STONE)
			grid.fill(Vector3i(tx, hgt + 2, tz), Vector3i(tx + 1, hgt + 3, tz + 1), TANK)
		return
	if kind == "player":  # glowing sign board above the awning, in front of the roof
		var mid := (lo + hi) / 2
		for a in range(mid - 2, mid + 2):
			put.call(a, hgt + 1, 2, SIGN_PLAYER)
		for a in range(mid - 3, mid + 3):
			put.call(a, hgt, 2, TRIM)
			put.call(a, hgt + 2, 2, TRIM)
		put.call(mid - 3, hgt + 1, 2, TRIM)
		put.call(mid + 2, hgt + 1, 2, TRIM)
	var along_x := (x1 - x0) >= (z1 - z0)
	var layers := roof_layers(b)
	for k in layers:
		var y := hgt + k
		if along_x:
			var za := z0 - 1 + k
			var zb := z1 + 1 - k
			if za > zb:
				break
			grid.fill(Vector3i(x0 - 1, y, za), Vector3i(x1 + 1, y, zb), roof)
		else:
			var xa := x0 - 1 + k
			var xb := x1 + 1 - k
			if xa > xb:
				break
			grid.fill(Vector3i(xa, y, z0 - 1), Vector3i(xb, y, z1 + 1), roof)


func _trees() -> void:
	for y in map.size:
		for x in map.size:
			var c := Vector2i(x, y)
			var ch := map.tile(c)
			var v := Prims.hash01(x, y, 7)
			var bx := x * B + 1 + int(v * 2.0)
			var bz := y * B + 1 + int(Prims.hash01(y, x, 3) * 2.0)
			if ch == "T":
				var sandy := y >= 24 or map.tile(c + Vector2i(0, -1)) == "," or map.tile(c + Vector2i(0, 1)) == ","
				if sandy:
					_palm(bx, bz, v)
				else:
					_tree(bx, bz, v)


func _tree(x: int, z: int, v: float) -> void:
	var trunk_h := 3 + int(v * 2.0) % 2
	grid.fill(Vector3i(x, 0, z), Vector3i(x, trunk_h - 1, z), TRUNK)
	var r := 2
	for dy in range(0, 4):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var d := Vector3(dx, (dy - 1.3) * 1.2, dz).length()
				var h := VoxelMesher._hash(x + dx, dy, z + dz)
				if d < 2.4 - h * 0.6:
					grid.set_block(x + dx, trunk_h - 1 + dy, z + dz, LEAF_0 if h < 0.55 else LEAF_1)


func _palm(x: int, z: int, v: float) -> void:
	var h := 6 + int(v * 3.0) % 2
	var lean := 1 if v > 0.5 else -1
	for y in h:
		grid.set_block(x + (lean if y > h / 2 else 0), y, z, PALM_TRUNK)
	var tx := x + lean
	grid.set_block(tx, h, z, LEAF_PALM)
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		for i in range(1, 4):
			var y := h - (1 if i == 3 else 0)
			grid.set_block(tx + d.x * i, y, z + d.y * i, LEAF_PALM)
