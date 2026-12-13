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
	WINDOW_FRAME, BALCONY, CONCRETE, BRICK_0, BRICK_1,
}

const PALETTE := {
	GRASS: {"color": Color("#7dbb4c"), "noise": 0.025}, GRASS2: {"color": Color("#84c052"), "noise": 0.025},
	DIRT: {"color": Color("#8a6a48")}, ROAD: {"color": Color("#5b5f66"), "noise": 0.015},
	ROAD_LINE: {"color": Color("#ecebe4"), "noise": 0.03}, SIDEWALK: {"color": Color("#c2bcb0"), "noise": 0.015},
	PLAZA_A: {"color": Color("#e2cfa9"), "noise": 0.015}, PLAZA_B: {"color": Color("#d6bf98"), "noise": 0.015},
	SAND: {"color": Color("#f0dca6"), "noise": 0.02}, SEA_FLOOR: {"color": Color("#d4c08e"), "noise": 0.08},
	PLANK: {"color": Color("#a27850"), "noise": 0.1},
	WALL_0: {"color": Color("#f6efe1"), "noise": 0.03}, WALL_1: {"color": Color("#f4dcb4"), "noise": 0.03},
	WALL_2: {"color": Color("#d8e9ee"), "noise": 0.03}, WALL_3: {"color": Color("#f7d3d9"), "noise": 0.03},
	WALL_4: {"color": Color("#d9edd8"), "noise": 0.03}, WALL_5: {"color": Color("#fbe6a6"), "noise": 0.03},
	STONE: {"color": Color("#9a9184"), "noise": 0.08}, TRIM: {"color": Color("#ffffff"), "noise": 0.02},
	GLASS: {"color": Color("#8fc6dc"), "noise": 0.06, "glow": true},
	GLASS_OFFICE: {"color": Color("#7fb3cf"), "noise": 0.05, "glow": true},
	DOOR: {"color": Color("#7a5238"), "noise": 0.05},
	ROOF_0: {"color": Color("#d9824f"), "noise": 0.06}, ROOF_1: {"color": Color("#5fa9cf"), "noise": 0.06},
	ROOF_2: {"color": Color("#8f8fb8"), "noise": 0.06}, ROOF_3: {"color": Color("#c0583c"), "noise": 0.06},
	ROOF_4: {"color": Color("#e2b25a"), "noise": 0.06}, ROOF_FLAT: {"color": Color("#a7a29a"), "noise": 0.05},
	TRUNK: {"color": Color("#6f4d32"), "noise": 0.08}, LEAF_0: {"color": Color("#4f9e3c"), "noise": 0.06},
	LEAF_1: {"color": Color("#6bb546"), "noise": 0.06}, LEAF_PALM: {"color": Color("#7fbf45"), "noise": 0.1},
	AWN_PLAYER: {"color": Color("#3fb0a3"), "noise": 0.02}, AWN_RIVAL: {"color": Color("#e2694b"), "noise": 0.02},
	AWN_VENDOR: {"color": Color("#f0b84f"), "noise": 0.02}, AWN_WHITE: {"color": Color("#fbfbf7"), "noise": 0.02},
	TANK: {"color": Color("#3f7fcf"), "noise": 0.04}, HEDGE: {"color": Color("#3e8a3a"), "noise": 0.12},
	LOT_DIRT: {"color": Color("#b39672"), "noise": 0.1}, PALM_TRUNK: {"color": Color("#a08060"), "noise": 0.1},
	SIGN_PLAYER: {"color": Color("#fff4d6"), "noise": 0.0, "glow": true},
	WINDOW_FRAME: {"color": Color("#fdfdfb"), "noise": 0.02}, BALCONY: {"color": Color("#cfc8bc"), "noise": 0.04},
	CONCRETE: {"color": Color("#bdb8ae"), "noise": 0.05},
	# "pattern": 1 = brick, drawn by the town shader (vertex colour alpha carries the pattern)
	BRICK_0: {"color": Color("#d0835a"), "noise": 0.04, "pattern": 1},
	BRICK_1: {"color": Color("#c27352"), "noise": 0.04, "pattern": 1},
}
const ROOF_PITCH := deg_to_rad(33.0)
const WALLS: Array[int] = [WALL_0, WALL_1, WALL_2, WALL_3, WALL_4, WALL_5]
const ROOF_BY_DISTRICT := {"old_market": ROOF_0, "school": ROOF_1, "new_street": ROOF_2, "residential": ROOF_3, "harbor": ROOF_4}
const AWNING := {"player": AWN_PLAYER, "rival": AWN_RIVAL, "vendor": AWN_VENDOR}
const FLAT_ROOF := ["office", "bank", "school"]

var map: TownMap
var grid: VoxelGrid
var shore_row := 32
var detail := true
## Small parts finer than a block (window frames, shutters, railings, roof tile rows, lanterns...),
## drawn as instanced boxes: [base: Vector3, size: Vector3, color: Color, key: String].
var details: Array = []
## Shop and public building names over the door: [position: Vector3, yaw: float, text: String].
var labels: Array = []
## Sloped roofs and gables as meshes: [key: String ("roof", "prism", "cyl"), Transform3D, Color].
var shapes: Array = []


static func roof_layers(b: Dictionary) -> int:
	if FLAT_ROOF.has(str(b["kind"])):
		return 1
	var across := mini(int(b["w"]), int(b["h"])) * B - 2
	return ceili(across * 0.5 * tan(ROOF_PITCH) + 0.4)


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
			return GRASS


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
	if (kind == "house" or kind == "guesthouse") and Prims.hash01(int(b["x"]), int(b["y"]), 7) < 0.55:
		wall = BRICK_0 if Prims.hash01(int(b["x"]), int(b["y"]), 9) < 0.5 else BRICK_1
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
	if detail:
		_detail_building(b, x0, z0, x1, z1, hgt, face_x, sgn, door_along, v)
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
	var along_x := (x1 - x0) >= (z1 - z0)
	_pitched_roof(b, x0, z0, x1, z1, hgt, along_x, roof, wall, kind)


## A gable roof of two sloped slabs with tile rows (town shader), a wall-coloured gable inside,
## a chimney on houses and round attic windows in the gables.
func _pitched_roof(b: Dictionary, x0: int, z0: int, x1: int, z1: int, hgt: int, along_x: bool, roof: int, wall: int, kind: String) -> void:
	var wx := float(x1 - x0 + 1)
	var wz := float(z1 - z0 + 1)
	var across := wz if along_x else wx
	var length := wx if along_x else wz
	var over := 0.6
	var rise := across * 0.5 * tan(ROOF_PITCH)
	var half := across * 0.5 + over
	var slope := half / cos(ROOF_PITCH)
	var cx := float(x0) + wx * 0.5
	var cz := float(z0) + wz * 0.5
	var ridge := Vector3(cx, float(hgt) + rise + 0.12, cz)
	var rc: Color = PALETTE[roof]["color"]
	var wc: Color = PALETTE[wall]["color"]
	var wpat := float(PALETTE[wall].get("pattern", 0))
	# axis along the ridge and "down the slope" for each side
	var ridge_axis := Vector3.RIGHT if along_x else Vector3.BACK
	var side_axis := Vector3.BACK if along_x else Vector3.RIGHT
	for sg: float in [1.0, -1.0]:
		var down := (side_axis * sg * cos(ROOF_PITCH) + Vector3.DOWN * sin(ROOF_PITCH)).normalized()
		var normal := down.cross(ridge_axis * sg).normalized()
		if normal.y < 0:
			normal = -normal
		var basis := Basis(ridge_axis * (length + over * 2.0), normal * 0.18, down * slope)
		var center := ridge + down * slope * 0.5 - normal * 0.09
		shapes.append(["roof", Transform3D(basis, center), Color(rc.r, rc.g, rc.b, 1.0)])
	# ridge cap
	var capb := Basis(ridge_axis * (length + over * 2.0 + 0.1), Vector3.UP * 0.22, side_axis * 0.42)
	shapes.append(["box", Transform3D(capb, ridge + Vector3(0, 0.02, 0)), rc.darkened(0.25)])
	# gable: wall-coloured prism under the slabs (unit prism: triangle in XY, extruded along Z)
	var gb := Basis(side_axis * across, Vector3.UP * rise, ridge_axis * length)
	shapes.append(["prism", Transform3D(gb, Vector3(cx, float(hgt) + rise * 0.5, cz)), Color(wc.r, wc.g, wc.b, 1.0 - wpat * 0.25)])
	if not detail:
		return
	# fascia boards along the eaves
	for sg: float in [1.0, -1.0]:
		var eave := Vector3(cx, float(hgt) + 0.12 - over * tan(ROOF_PITCH), cz) + side_axis * sg * half
		shapes.append(["box", Transform3D(Basis(ridge_axis * (length + over * 2.0), Vector3.UP * 0.16, side_axis * 0.08), eave + Vector3(0, -0.1, 0)), Color("#fbf8f1")])
	# round attic windows in both gables
	if rise > 1.2:
		for sg: float in [1.0, -1.0]:
			var p := Vector3(cx, float(hgt) + rise * 0.42, cz) + ridge_axis * sg * (length * 0.5 + 0.02)
			# cylinder axis is local Y: point it out of the gable
			var disc := Basis(Vector3.UP * 0.95, ridge_axis * sg * 0.08, side_axis * 0.95)
			shapes.append(["cyl", Transform3D(disc, p), Color("#fbf8f1")])
			var glass := Basis(Vector3.UP * 0.7, ridge_axis * sg * 0.1, side_axis * 0.7)
			shapes.append(["cyl_glow", Transform3D(glass, p + ridge_axis * sg * 0.02), Color("#8fc6dc")])
			_d(p + ridge_axis * sg * 0.05 - Vector3(0, 0.35, 0), _abs3(Vector3.UP * 0.7 + side_axis * 0.05 + ridge_axis * 0.05), Color("#fbf8f1"))
	# chimney on homes
	if kind == "house" or kind == "guesthouse":
		var along := length * 0.25
		var off := across * 0.22
		var base := ridge - ridge_axis * along + side_axis * off
		var ch_h := 1.6
		var bot := base.y - off * tan(ROOF_PITCH) - 0.3
		_d(Vector3(base.x, bot, base.z), Vector3(0.8, ch_h + (base.y - bot) * 0.6, 0.8), Color("#a8553a"))
		var top := bot + ch_h + (base.y - bot) * 0.6
		_d(Vector3(base.x, top, base.z), Vector3(1.0, 0.14, 1.0), Color("#e8e2d6"))
		_d(Vector3(base.x, top + 0.14, base.z), Vector3(0.5, 0.25, 0.5), Color("#5a4a40"))


static func _abs3(v: Vector3) -> Vector3:
	return Vector3(absf(v.x), absf(v.y), absf(v.z))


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



# ---------------------------------------------------------------- fine details (not blocks)

const SHUTTERS := [Color("#4f8a6b"), Color("#4a78a8"), Color("#8a5a3c"), Color("#3f9a94"), Color("#b5654a")]
const FRAME := Color("#fbf8f1")
const SILL := Color("#d8d0c2")
const POT := Color("#c0673f")
const LEAF := Color("#4f9e3c")
const IRON := Color("#3d3f44")


func _d(base: Vector3, size: Vector3, color: Color, key: String = "box") -> void:
	details.append([base, size, color, key])


## One facade side: x side (axis_x) at block coordinate `coord` facing `sgn`.
## Returns a function-like helper through `_at`: along `a`, height `y`, distance `out` from the wall.
func _at(axis_x: bool, sgn: int, coord: int, a: float, y: float, out: float) -> Vector3:
	var surface := float(coord + 1) if sgn > 0 else float(coord)
	var s := surface + out * sgn
	return Vector3(s, y, a) if axis_x else Vector3(a, y, s)


func _sz(axis_x: bool, along: float, h: float, depth: float) -> Vector3:
	return Vector3(depth, h, along) if axis_x else Vector3(along, h, depth)


## A thin box on the facade: from along a0..a1, height y0..y1, sticking out `depth` from `out`.
func _face_box(axis_x: bool, sgn: int, coord: int, a0: float, a1: float, y0: float, y1: float, out: float, depth: float, c: Color, key: String = "box") -> void:
	_d(_at(axis_x, sgn, coord, (a0 + a1) * 0.5, y0, out + depth * 0.5), _sz(axis_x, a1 - a0, y1 - y0, depth), c, key)


func _block(axis_x: bool, coord: int, a: int, y: int) -> int:
	return grid.get_block(coord, y, a) if axis_x else grid.get_block(a, y, coord)


func _detail_building(b: Dictionary, x0: int, z0: int, x1: int, z1: int, hgt: int, face_x: bool, sgn: int, door_along: int, v: float) -> void:
	var kind := str(b["kind"])
	var office := kind == "office" or kind == "bank"
	var shutter: Color = SHUTTERS[int(v * 977.0) % SHUTTERS.size()]
	var sides := [[true, 1, x1, z0, z1], [true, -1, x0, z0, z1], [false, 1, z1, x0, x1], [false, -1, z0, x0, x1]]
	for sd: Array in sides:
		var ax: bool = sd[0]
		var sg: int = sd[1]
		var co: int = sd[2]
		var lo: int = sd[3]
		var hi: int = sd[4]
		var front: bool = ax == face_x and sg == sgn
		# cornice along the top and a base band
		_face_box(ax, sg, co, lo - 0.1, hi + 1.1, hgt - 0.22, hgt, 0.0, 0.14, FRAME)
		_face_box(ax, sg, co, lo, hi + 1, 0.0, 0.35, 0.0, 0.06, Color("#8c8478"))
		# windows: runs of glass on each floor
		for f in int(b.get("floors", 1)):
			var y := f * FLOOR_H + 1
			var a := lo
			while a <= hi:
				var t := _block(ax, co, a, y)
				if t != GLASS and t != GLASS_OFFICE:
					a += 1
					continue
				var a0 := a
				while a <= hi and (_block(ax, co, a, y) == GLASS or _block(ax, co, a, y) == GLASS_OFFICE):
					a += 1
				var top := y + 1
				while _block(ax, co, a0, top + 1) == t:
					top += 1
				_window(ax, sg, co, float(a0), float(a), float(y), float(top + 1), office, shutter, f == 0 and front)
		# rain pipe at one corner
		if not office:
			_d(_at(ax, sg, co, float(hi) + 0.75, 0.0, 0.08), _sz(ax, 0.1, float(hgt), 0.1), Color("#a9a49a"))
		# air conditioner on side walls of upper floors
		if not front and int(b.get("floors", 1)) >= 2 and absi(hi - lo) > 4:
			_face_box(ax, sg, co, float(lo) + 1.2, float(lo) + 2.0, float(FLOOR_H) + 2.6, float(FLOOR_H) + 3.1, 0.0, 0.35, Color("#e4e4e0"))
	# door: frame, step, lamp, plants
	var co_f := x1 if face_x and sgn > 0 else (x0 if face_x else (z1 if sgn > 0 else z0))
	var d0 := float(door_along)
	var d1 := d0 + 2.0
	_face_box(face_x, sgn, co_f, d0 - 0.14, d0, 0.0, 3.0, 0.0, 0.12, FRAME)
	_face_box(face_x, sgn, co_f, d1, d1 + 0.14, 0.0, 3.0, 0.0, 0.12, FRAME)
	_face_box(face_x, sgn, co_f, d0 - 0.14, d1 + 0.14, 3.0, 3.16, 0.0, 0.14, FRAME)
	_face_box(face_x, sgn, co_f, d0 + 0.95, d0 + 1.05, 0.2, 2.9, 0.0, 0.05, Color("#5e3d29"))
	_face_box(face_x, sgn, co_f, d0 - 0.3, d1 + 0.3, 0.0, 0.14, 0.0, 0.5, Color("#b9b1a4"))
	var shop := AWNING.has(kind)
	if kind == "house" or kind == "guesthouse":
		# small tiled porch roof on two posts over the door
		var mid_a := (d0 + d1) * 0.5
		var out_dir := (Vector3.RIGHT if face_x else Vector3.BACK) * float(sgn)
		var along_dir := Vector3.BACK if face_x else Vector3.RIGHT
		var tilt := deg_to_rad(18.0)
		var depth := 1.7
		var down := (out_dir * cos(tilt) + Vector3.DOWN * sin(tilt)).normalized()
		var top := _at(face_x, sgn, co_f, mid_a, 3.45, 0.0)
		var basis := Basis(along_dir * 3.4, down.cross(along_dir).normalized() * 0.12, down * depth)
		if basis.y.y < 0:
			basis.y = -basis.y
		shapes.append(["roof", Transform3D(basis, top + down * depth * 0.5), PALETTE[ROOF_BY_DISTRICT.get(str(b["district"]), ROOF_0)]["color"]])
		for e: float in [d0 - 0.45, d1 + 0.45]:
			_face_box(face_x, sgn, co_f, e - 0.07, e + 0.07, 0.0, 3.45 - depth * sin(tilt) * 0.95, 1.5, 0.14, FRAME)
	if not shop:
		# wall lamp beside the door
		_face_box(face_x, sgn, co_f, d1 + 0.35, d1 + 0.45, 2.3, 2.4, 0.0, 0.25, IRON)
		_face_box(face_x, sgn, co_f, d1 + 0.28, d1 + 0.52, 2.0, 2.32, 0.18, 0.2, Color("#ffd98a"), "glow")
	for side: float in [d0 - 0.75, d1 + 0.75]:
		if kind == "office" or kind == "bank":
			break
		var p := _at(face_x, sgn, co_f, side, 0.0, 0.45)
		_d(p, Vector3(0.45, 0.42, 0.45), POT)
		_d(p + Vector3(0, 0.42, 0), Vector3(0.55, 0.5, 0.55), LEAF.darkened(Prims.hash01(int(p.x), int(p.z)) * 0.2))
	# balconies: railing and a plant
	if not shop and int(b.get("floors", 1)) >= 2 and kind != "office" and kind != "bank" and kind != "school":
		var lo2 := (z0 if face_x else x0) + 1
		var hi2 := (z1 if face_x else x1)
		for f in range(1, int(b.get("floors", 1))):
			var by := float(f * FLOOR_H) + 1.0
			_face_box(face_x, sgn, co_f, float(lo2), float(hi2), by + 0.85, by + 0.95, 0.9, 0.08, IRON)
			var a := float(lo2)
			while a <= float(hi2) + 0.01:
				_face_box(face_x, sgn, co_f, a - 0.03, a + 0.03, by, by + 0.9, 0.92, 0.05, IRON)
				a += 0.33
			for e: float in [float(lo2), float(hi2)]:
				_face_box(face_x, sgn, co_f, e - 0.04, e + 0.04, by + 0.85, by + 0.95, 0.0, 0.95, IRON)
			var pp := _at(face_x, sgn, co_f, float(lo2) + 0.6, by, 0.5)
			_d(pp, Vector3(0.4, 0.35, 0.4), POT)
			_d(pp + Vector3(0, 0.35, 0), Vector3(0.5, 0.45, 0.5), Color("#d0517a"))
	# shops: name over the awning and red lanterns in the old market
	if shop or kind == "civic" or kind == "school" or kind == "bank" or kind == "office":
		var mid := (float(z0 if face_x else x0) + float((z1 if face_x else x1) + 1)) * 0.5
		var out := 2.06 if shop else 0.2
		var ly := 3.5 if shop else 3.55
		var yaw := 0.0
		if face_x:
			yaw = PI * 0.5 if sgn > 0 else -PI * 0.5
		elif sgn < 0:
			yaw = PI
		labels.append([_at(face_x, sgn, co_f, mid, ly, out), yaw, Locale.pick(b["name"])])
		if not shop:
			_face_box(face_x, sgn, co_f, mid - 2.2, mid + 2.2, 3.25, 3.85, 0.0, 0.1, Color("#2f5d73"))
	if shop and str(b.get("district", "")) == "old_market":
		var lo3 := float(z0 if face_x else x0)
		var hi3 := float((z1 if face_x else x1) + 1)
		var a := lo3 + 0.8
		while a < hi3 - 0.5:
			_face_box(face_x, sgn, co_f, a - 0.02, a + 0.02, 2.55, 3.0, 1.75, 0.04, IRON)
			_face_box(face_x, sgn, co_f, a - 0.15, a + 0.15, 2.15, 2.6, 1.6, 0.3, Color("#e0423a"), "glow")
			_face_box(face_x, sgn, co_f, a - 0.12, a + 0.12, 2.03, 2.1, 1.65, 0.24, Color("#f2c14e"))
			a += 1.6


func _window(ax: bool, sg: int, co: int, a0: float, a1: float, y0: float, y1: float, office: bool, shutter: Color, shopfront: bool) -> void:
	var fr := 0.09
	var dep := 0.07
	_face_box(ax, sg, co, a0 - fr, a1 + fr, y1, y1 + fr, 0.0, dep, FRAME)          # head
	_face_box(ax, sg, co, a0 - fr, a0, y0, y1, 0.0, dep, FRAME)                    # jambs
	_face_box(ax, sg, co, a1, a1 + fr, y0, y1, 0.0, dep, FRAME)
	_face_box(ax, sg, co, a0 - 0.15, a1 + 0.15, y0 - 0.1, y0, 0.0, 0.2, SILL)      # sill
	# glazing bars
	var n := maxi(1, roundi(a1 - a0))
	for i in range(1, n):
		_face_box(ax, sg, co, a0 + i - 0.03, a0 + i + 0.03, y0, y1, 0.0, 0.04, FRAME)
	if not office:
		_face_box(ax, sg, co, a0, a1, (y0 + y1) * 0.5 - 0.03, (y0 + y1) * 0.5 + 0.03, 0.0, 0.04, FRAME)
	if office or shopfront:
		return
	# open wooden shutters with slats
	var w := minf(0.55, (a1 - a0) * 0.3)
	for side: Array in [[a0 - fr - w, a0 - fr], [a1 + fr, a1 + fr + w]]:
		_face_box(ax, sg, co, side[0], side[1], y0 + 0.05, y1 - 0.05, 0.0, 0.05, shutter)
		var y := y0 + 0.25
		while y < y1 - 0.15:
			_face_box(ax, sg, co, side[0] + 0.04, side[1] - 0.04, y, y + 0.04, 0.05, 0.03, shutter.darkened(0.25))
			y += 0.22
