class_name Interior
extends Node3D
## Inside of one building, built only when the player walks in and freed when they walk out, so the
## town scene never carries furniture (Huy's request in Mốc 3). Same block style as the town but
## with 0.5 m blocks; the walk grid is a small TownMap with 1 m cells, so player movement, tap-to-walk
## and A* work unchanged. The door is always on the front wall (+z), facing the camera; the front wall
## is only knee high so the room can be seen from above.

const R := 2                # blocks per metre
const WALL_H := 6           # 3 m
const MAX_W := 14
const MAX_H := 11
## Cafés are much bigger inside than outside (Huy: room for furniture and customers).
const CAFE_SIZE := {"player": Vector2i(22, 15), "rival": Vector2i(18, 13)}
const SHOP_MIN := Vector2i(12, 10)

enum {
	WOOD_LIGHT = 64, WOOD_DARK, COUNTER_TOP, STEEL, CLOTH_WHITE, CLOTH_BLUE, CLOTH_RED, SOFA, POT,
	BOARD_GREEN, BOARD_DARK, GOODS_1, GOODS_2, GOODS_3, GOODS_4, RUG_1, RUG_2, TILE_A, TILE_B,
	PAPER, ALTAR_RED, GOLD, FLOOR_WOOD, FLOOR_GREY, CRATE, NET, LAMP,
}

const EXTRA_PALETTE := {
	WOOD_LIGHT: {"color": Color("#c89a63"), "noise": 0.06}, WOOD_DARK: {"color": Color("#7b5237"), "noise": 0.06},
	COUNTER_TOP: {"color": Color("#f3ede2"), "noise": 0.02}, STEEL: {"color": Color("#9aa3ab"), "noise": 0.04},
	CLOTH_WHITE: {"color": Color("#f7f5ef"), "noise": 0.02}, CLOTH_BLUE: {"color": Color("#6c9fd1"), "noise": 0.04},
	CLOTH_RED: {"color": Color("#d8644f"), "noise": 0.04}, SOFA: {"color": Color("#5fae9e"), "noise": 0.04},
	POT: {"color": Color("#c46f45"), "noise": 0.05}, BOARD_GREEN: {"color": Color("#2f5d4a"), "noise": 0.03},
	BOARD_DARK: {"color": Color("#33363d"), "noise": 0.03},
	GOODS_1: {"color": Color("#f2c14e"), "noise": 0.1}, GOODS_2: {"color": Color("#e2694b"), "noise": 0.1},
	GOODS_3: {"color": Color("#6bb546"), "noise": 0.1}, GOODS_4: {"color": Color("#5fa9cf"), "noise": 0.1},
	RUG_1: {"color": Color("#c9574a"), "noise": 0.05}, RUG_2: {"color": Color("#e9c46a"), "noise": 0.05},
	TILE_A: {"color": Color("#efe6d6"), "noise": 0.02}, TILE_B: {"color": Color("#d9c7a8"), "noise": 0.02},
	PAPER: {"color": Color("#fffbe8"), "noise": 0.02}, ALTAR_RED: {"color": Color("#b23a2e"), "noise": 0.04},
	GOLD: {"color": Color("#f0c24a"), "noise": 0.04, "glow": true}, FLOOR_WOOD: {"color": Color("#b98a5c"), "noise": 0.03},
	FLOOR_GREY: {"color": Color("#c9c6c0"), "noise": 0.03}, CRATE: {"color": Color("#a37a4c"), "noise": 0.1},
	NET: {"color": Color("#5c7f8a"), "noise": 0.12}, LAMP: {"color": Color("#ffe2a8"), "noise": 0.0, "glow": true},
}

var building: Dictionary = {}
var map: TownMap = null
var door := Vector2i.ZERO      # doorway cell in the front wall; stepping on it walks out
var spawn := Vector2i.ZERO     # first cell inside
var host := Vector2i(-1, -1)   # stand here to deal with the owner (opens the place window)
var keeper := Vector2i(-1, -1) # where the owner stands
var faces := 0
var _w := 0
var _h := 0
var _solid: Dictionary = {}    # Vector2i -> true for furniture that blocks walking
var _grid: VoxelGrid = null
var _rng := RandomNumberGenerator.new()
var seats: Array[Vector2i] = []   # stools customers can sit on
var seat_face: Dictionary = {}    # seat -> yaw facing its table


## Room size in metres for a building: its footprint, capped so even the school stays small.
static func room_size(b: Dictionary) -> Vector2i:
	var kind := str(b["kind"])
	if CAFE_SIZE.has(kind):
		return CAFE_SIZE[kind]
	if kind == "vendor":
		return SHOP_MIN
	return Vector2i(clampi(int(b["w"]) * 4, 8, MAX_W), clampi(int(b["h"]) * 4, 8, MAX_H))


## Builds the layout (walk grid + blocks) without any node, so tests can check it headless.
func plan(b: Dictionary) -> void:
	building = b
	var sz := room_size(b)
	_w = sz.x
	_h = sz.y
	_rng.seed = hash(str(b["id"]))
	_grid = VoxelGrid.new(Vector3i(-2, -2, -2), Vector3i(_w * R + 4, WALL_H + 4, _h * R + 4))
	door = Vector2i(_w / 2, _h - 1)
	spawn = door + Vector2i(0, -1)
	_shell()
	match str(b["kind"]):
		"player", "rival":
			_cafe(str(b["kind"]) == "player")
		"vendor":
			_shop()
		"bank", "office":
			_office()
		"civic":
			_hall()
		"school":
			_classroom()
		"guesthouse":
			_guesthouse()
		"shed":
			_shed()
		_:
			_house()
	_solid.erase(spawn)
	_solid.erase(door)
	if host.x >= 0:
		_solid.erase(host)
	map = _walk_map()


func ref_kind() -> String:
	return str(building.get("ref", {}).get("type", "none"))


func ref_id() -> String:
	return str(building.get("ref", {}).get("id", ""))


func _walk_map() -> TownMap:
	var m := TownMap.new()
	m.size = maxi(_w, _h)
	m.tile_m = 1.0
	m.walkable_chars = "."
	for y in m.size:
		var row := ""
		for x in m.size:
			var c := Vector2i(x, y)
			var inside := x > 0 and y > 0 and x < _w - 1 and y < _h - 1
			row += "." if (inside and not _solid.has(c)) or c == door else "#"
		m.tiles.append(row)
	m.player_spawn = spawn
	return m


# ---------------------------------------------------------------- scene

func build(low: bool) -> void:
	var mat := Prims.vertex_color_material(low)
	var glow := Prims.vertex_color_material(low)
	glow.emission_enabled = true
	glow.emission = Color("#ffd28a")
	glow.emission_energy_multiplier = 0.6
	var pal := VoxelTown.PALETTE.duplicate()
	pal.merge(EXTRA_PALETTE)
	var blocks := Node3D.new()
	blocks.name = "Blocks"
	blocks.scale = Vector3.ONE / float(R)
	add_child(blocks)
	faces = VoxelMesher.new(_grid, pal).build(blocks, mat, glow)
	# dark surroundings: the room is a small map of its own
	var floor_out := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	floor_out.mesh = pm
	floor_out.position = Vector3(_w * 0.5, -0.6, _h * 0.5)
	floor_out.material_override = Prims.flat(Color("#23262b"), true)
	floor_out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_out)
	_low = low
	_fp_shell(pal)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(_w * 0.5, 2.7, _h * 0.5)
	lamp.omni_range = maxf(_w, _h) * 0.9
	lamp.light_color = Color("#ffe1b0")
	lamp.light_energy = 1.1
	lamp.shadow_enabled = false
	add_child(lamp)
	_low = low
	_pf = Pathfinder.new(map)
	match ref_kind():
		"player":
			_shop_key = "player"
		"competitor":
			_shop_key = ref_id()
	if _shop_key != "" or str(building["kind"]) == "vendor":
		Game.minute_changed.connect(_on_minute)
		var sitting := mini(roundi(_hour_rate() * 0.6), seats.size() / 2)
		for i in sitting:
			_spawn_customer(true)
	if keeper.x >= 0:
		var look := CharacterBuilder.look_for("named", absi(hash(str(building["id"]))) % 97)
		var who := CharacterBuilder.make(look, low)
		who.position = Vector3(keeper.x + 0.5, 0.0, keeper.y + 0.5)
		who.rotation.y = 0.0  # faces the door (+z)
		add_child(who)


func cell_to_world(c: Vector2i) -> Vector3:
	return map.cell_to_world(c)


## What the player can use from position p: the owner (place window) or the door.
func find(p: Vector3) -> Dictionary:
	var c := map.world_to_cell(p)
	if host.x >= 0 and ref_kind() != "none" and c.distance_to(host) <= 1.0:
		return {"kind": ref_kind(), "id": ref_id(), "label": Locale.pick(building["name"])}
	if c.distance_to(door) <= 1.0:
		return {"kind": "exit", "id": "", "label": ""}
	return {}


# ---------------------------------------------------------------- shell and furniture (block coords)

func _wall_type() -> int:
	return VoxelTown.WALLS[absi(hash(str(building["id"]))) % VoxelTown.WALLS.size()]


func _shell() -> void:
	var floor_t: int = FLOOR_WOOD
	match str(building["kind"]):
		"player", "rival", "civic":
			floor_t = -1  # checker tiles
		"bank", "office", "school":
			floor_t = FLOOR_GREY
		"shed":
			floor_t = VoxelTown.PLANK
	for z in _h * R:
		for x in _w * R:
			var t: int = floor_t
			if floor_t == -1:
				t = TILE_A if ((x / 2) + (z / 2)) % 2 == 0 else TILE_B
			_grid.set_block(x, -1, z, t)
	var wall: int = _wall_type()
	for cz in _h:
		for cx in _w:
			var edge := cx == 0 or cz == 0 or cx == _w - 1 or cz == _h - 1
			if not edge:
				continue
			var front := cz == _h - 1
			if front and Vector2i(cx, cz) == door:
				continue
			var top := 0 if front else WALL_H - 1
			_box(Vector3i(cx * R, 0, cz * R), Vector3i(cx * R + 1, top, cz * R + 1), wall)
			# trim along the top and windows in the side and back walls
			if not front:
				_box(Vector3i(cx * R, top, cz * R), Vector3i(cx * R + 1, top, cz * R + 1), VoxelTown.TRIM)
				if cx % 3 == 1 and cz == 0 and cx > 0 and cx < _w - 1:
					_box(Vector3i(cx * R, 2, cz * R + 1), Vector3i(cx * R + 1, 3, cz * R + 1), VoxelTown.GLASS)
				elif cz % 3 == 1 and (cx == 0 or cx == _w - 1) and cz > 0 and cz < _h - 2:
					var ix := cx * R + (1 if cx == 0 else 0)
					_box(Vector3i(ix, 2, cz * R), Vector3i(ix, 3, cz * R + 1), VoxelTown.GLASS)
	# door posts
	for dx: int in [-1, 1]:
		var px := (door.x + dx) * R + (1 if dx < 0 else 0)
		_box(Vector3i(px, 0, door.y * R), Vector3i(px, 3, door.y * R + 1), VoxelTown.DOOR)


func _box(a: Vector3i, b: Vector3i, t: int) -> void:
	_grid.fill(a, b, t)


## Blocks for a footprint of cells [c0, c1] (both included), from block height y0 to y1.
func _cells_box(c0: Vector2i, c1: Vector2i, y0: int, y1: int, t: int, solid: bool = true) -> void:
	_box(Vector3i(c0.x * R, y0, c0.y * R), Vector3i(c1.x * R + 1, y1, c1.y * R + 1), t)
	if solid:
		for y in range(c0.y, c1.y + 1):
			for x in range(c0.x, c1.x + 1):
				_solid[Vector2i(x, y)] = true


func _table(c: Vector2i, size: Vector2i = Vector2i.ONE, top: int = WOOD_LIGHT) -> void:
	var c1 := c + size - Vector2i.ONE
	_cells_box(c, c1, 1, 1, top)
	for corner: Vector3i in [Vector3i(c.x * R, 0, c.y * R), Vector3i(c1.x * R + 1, 0, c.y * R),
			Vector3i(c.x * R, 0, c1.y * R + 1), Vector3i(c1.x * R + 1, 0, c1.y * R + 1)]:
		_grid.set_block(corner.x, corner.y, corner.z, WOOD_DARK)


func _stool(c: Vector2i, t: int = WOOD_DARK) -> void:
	if _solid.has(c) or not _free(c):
		return
	# a small stool: one 0.5 m block on the side nearest its table (or the wall for the bench)
	var bx := c.x * R + (0 if c.x == 1 or _solid.has(c + Vector2i(-1, 0)) else 1)
	_grid.set_block(bx, 0, c.y * R + (c.y % 2), t)
	seats.append(c)


func _plant(c: Vector2i) -> void:
	if not _free(c):
		return
	_grid.set_block(c.x * R, 0, c.y * R, POT)
	_grid.set_block(c.x * R, 1, c.y * R, VoxelTown.LEAF_0)
	_grid.set_block(c.x * R + 1, 1, c.y * R, VoxelTown.LEAF_1)
	_grid.set_block(c.x * R, 2, c.y * R, VoxelTown.LEAF_1)
	_grid.set_block(c.x * R, 1, c.y * R + 1, VoxelTown.LEAF_0)
	_solid[c] = true


## Shelf against the back wall with goods on it.
func _shelf(c0: Vector2i, c1: Vector2i, goods: bool = true) -> void:
	_cells_box(c0, c1, 0, 4, WOOD_DARK)
	if not goods:
		return
	for x in range(c0.x * R, c1.x * R + 2):
		for y: int in [1, 3]:
			_grid.set_block(x, y, c1.y * R + 1, [GOODS_1, GOODS_2, GOODS_3, GOODS_4][_rng.randi() % 4])


func _rug(c0: Vector2i, c1: Vector2i, t: int = RUG_1) -> void:
	for z in range(c0.y * R, c1.y * R + 2):
		for x in range(c0.x * R, c1.x * R + 2):
			var edge := x == c0.x * R or z == c0.y * R or x == c1.x * R + 1 or z == c1.y * R + 1
			_grid.set_block(x, -1, z, RUG_2 if edge else t)


## Picture / board on the back wall (z = 0 wall, inner face).
func _wall_board(x0: int, x1: int, y0: int, y1: int, t: int) -> void:
	_box(Vector3i(x0, y0, 1), Vector3i(x1, y1, 1), t)


func _free(c: Vector2i) -> bool:
	return c.x > 0 and c.y > 0 and c.x < _w - 1 and c.y < _h - 1 and not _solid.has(c) \
		and c != spawn and c != door and c != host


## Counter across the back with the owner behind it and the host spot in front.
func _counter(x0: int, x1: int, row: int) -> void:
	_cells_box(Vector2i(x0, row), Vector2i(x1, row), 0, 0, WOOD_DARK)
	_cells_box(Vector2i(x0, row), Vector2i(x1, row), 1, 1, COUNTER_TOP)
	keeper = Vector2i((x0 + x1) / 2, row - 1)
	_solid[keeper] = true
	host = Vector2i((x0 + x1) / 2, row + 1)


func _cafe(mine: bool) -> void:
	_counter(2, _w - 3, 2)
	_grid.set_block(2 * R + 1, 2, 2 * R, STEEL)  # coffee machine
	_grid.set_block(2 * R + 1, 3, 2 * R, STEEL)
	_grid.set_block((_w - 3) * R, 2, 2 * R + 1, GOODS_1)  # jars
	_grid.set_block((_w - 3) * R + 1, 2, 2 * R + 1, GOODS_3)
	_shelf(Vector2i(1, 1), Vector2i(1, 1), true)
	_shelf(Vector2i(_w - 2, 1), Vector2i(_w - 2, 1), true)
	_wall_board((_w - 5) * R, (_w - 3) * R + 1, 3, 4, BOARD_GREEN if mine else BOARD_DARK)  # menu board
	if mine:
		_wall_board(R * 2, R * 2 + 1, 3, 4, PAPER)  # grandma's photo
		_grid.set_block(R * 2, 5, 1, GOLD)
	var awning: int = VoxelTown.AWN_PLAYER if mine else VoxelTown.AWN_RIVAL
	# tables with a stool on each side, rows 3 m apart, an aisle kept free from the door
	for y in range(5, _h - 2, 3):
		for x in range(3, _w - 3, 4):
			var c := Vector2i(x, y)
			if absi(x - door.x) <= 1 or not _free(c):
				continue
			_table(c, Vector2i.ONE, awning)
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0)]:
				var sc := c + d
				_stool(sc, WOOD_DARK if mine else VoxelTown.STONE)
				seat_face[sc] = PI * 0.5 if d.x < 0 else -PI * 0.5
	# a long bench under the side window
	for y in range(5, _h - 3):
		if y % 3 != 2:
			_stool(Vector2i(1, y), VoxelTown.AWN_WHITE if mine else WOOD_LIGHT)
			seat_face[Vector2i(1, y)] = PI * 0.5
	_plant(Vector2i(1, _h - 2))
	_plant(Vector2i(_w - 2, _h - 2))
	for y in range(5, _h - 2, 3):
		_plant(Vector2i(_w - 2, y))
	_rug(Vector2i(door.x - 1, _h - 3), Vector2i(door.x + 1, _h - 2), RUG_1 if mine else CLOTH_BLUE)


func _shop() -> void:
	_counter(door.x - 1, door.x + 1, 3)
	for x in range(1, _w - 1):
		_shelf(Vector2i(x, 1), Vector2i(x, 1), true)
	for y in range(3, _h - 2):
		_shelf(Vector2i(1, y), Vector2i(1, y), true)
		if y % 2 == 1:
			_cells_box(Vector2i(_w - 2, y), Vector2i(_w - 2, y), 0, 0, CRATE)
			_grid.set_block((_w - 2) * R, 1, y * R, [GOODS_1, GOODS_2, GOODS_3][y % 3])
	_grid.set_block(door.x * R, 2, 3 * R, STEEL)  # scale on the counter
	_plant(Vector2i(_w - 2, _h - 2))


func _office() -> void:
	var bank := str(building["kind"]) == "bank"
	_counter(2, _w - 3, 3)
	_wall_board((_w - 5) * R, (_w - 3) * R + 1, 3, 4, BOARD_DARK if bank else PAPER)
	_shelf(Vector2i(1, 1), Vector2i(2, 1), false)
	_shelf(Vector2i(_w - 3, 1), Vector2i(_w - 2, 1), false)
	for x in range(2, _w - 3, 2):
		_grid.set_block(x * R, 2, 3 * R + 1, PAPER)
	# waiting sofa and plants
	_cells_box(Vector2i(1, _h - 4), Vector2i(1, _h - 3), 0, 0, SOFA)
	_box(Vector3i(R, 1, (_h - 4) * R), Vector3i(R, 2, (_h - 3) * R + 1), SOFA)
	_table(Vector2i(2, _h - 3))
	_plant(Vector2i(_w - 2, _h - 2))
	_plant(Vector2i(1, _h - 2))


func _hall() -> void:
	# long council table with chairs, podium at the back
	_counter(door.x - 1, door.x + 1, 2)
	var t0 := Vector2i(3, 5)
	var t1 := Vector2i(_w - 4, 5)
	_table(t0, t1 - t0 + Vector2i.ONE, WOOD_DARK)
	for x in range(t0.x, t1.x + 1):
		_stool(Vector2i(x, 4), CLOTH_RED)
		_stool(Vector2i(x, 6), CLOTH_RED)
	_wall_board(R * 2, R * 3 + 1, 3, 5, ALTAR_RED)  # banner
	_grid.set_block(R * 2 + 2, 4, 1, GOLD)
	_plant(Vector2i(1, 1))
	_plant(Vector2i(_w - 2, 1))


func _classroom() -> void:
	_wall_board(R * 2, (_w - 2) * R - 1, 2, 4, BOARD_GREEN)
	_table(Vector2i(2, 2), Vector2i(2, 1), WOOD_DARK)  # teacher's desk
	for y in range(4, _h - 2, 2):
		for x in range(2, _w - 2, 3):
			var c := Vector2i(x, y)
			if _free(c) and _free(c + Vector2i(1, 0)):
				_table(c, Vector2i(2, 1))
				_stool(c + Vector2i(0, 1))
				_stool(c + Vector2i(1, 1))
	_shelf(Vector2i(_w - 2, 1), Vector2i(_w - 2, 2), true)


func _house() -> void:
	# bed and wardrobe at the back, kitchen on one side, table and family altar
	_cells_box(Vector2i(1, 1), Vector2i(2, 2), 0, 0, WOOD_DARK)
	_cells_box(Vector2i(1, 1), Vector2i(2, 2), 1, 1, CLOTH_WHITE)
	_box(Vector3i(R, 2, R), Vector3i(R * 3 - 1, 2, R), CLOTH_BLUE)  # pillows
	_cells_box(Vector2i(_w - 2, 1), Vector2i(_w - 2, 2), 0, 4, WOOD_DARK)  # wardrobe
	_wall_board(R * 4, R * 5 + 1, 3, 3, ALTAR_RED)  # altar shelf
	_grid.set_block(R * 4 + 1, 4, 1, GOLD)
	_cells_box(Vector2i(_w - 2, 4), Vector2i(_w - 2, _h - 3), 0, 1, COUNTER_TOP)  # kitchen
	_grid.set_block((_w - 2) * R, 2, 4 * R, STEEL)
	_cells_box(Vector2i(_w - 2, _h - 2), Vector2i(_w - 2, _h - 2), 0, 3, CLOTH_WHITE)  # fridge
	_rug(Vector2i(2, 4), Vector2i(_w - 4, _h - 3), RUG_1 if _rng.randf() < 0.5 else CLOTH_BLUE)
	_table(Vector2i(3, 5), Vector2i(2, 1))
	_stool(Vector2i(3, 4))
	_stool(Vector2i(4, 6))
	_cells_box(Vector2i(1, 4), Vector2i(1, 6), 0, 0, SOFA)
	_box(Vector3i(R, 1, 4 * R), Vector3i(R, 2, 6 * R + 1), SOFA)
	_plant(Vector2i(1, _h - 2))


func _guesthouse() -> void:
	_counter(2, 4, 2)
	_wall_board(R * 2, R * 4, 3, 4, PAPER)
	for x in range(6, _w - 2, 3):
		_cells_box(Vector2i(x, 1), Vector2i(x + 1, 2), 0, 0, WOOD_DARK)
		_cells_box(Vector2i(x, 1), Vector2i(x + 1, 2), 1, 1, CLOTH_WHITE)
	_cells_box(Vector2i(1, _h - 4), Vector2i(1, _h - 2), 0, 0, SOFA)
	_box(Vector3i(R, 1, (_h - 4) * R), Vector3i(R, 2, (_h - 2) * R + 1), SOFA)
	_plant(Vector2i(_w - 2, _h - 2))


func _shed() -> void:
	for x in range(1, _w - 1, 2):
		var hgt := 1 + _rng.randi() % 3
		_cells_box(Vector2i(x, 1), Vector2i(x, 1), 0, hgt, CRATE)
	_cells_box(Vector2i(_w - 3, 4), Vector2i(_w - 2, 5), 0, 0, NET)
	_box(Vector3i((_w - 3) * R, 1, 4 * R + 1), Vector3i((_w - 2) * R, 1, 5 * R), NET)
	_cells_box(Vector2i(2, 4), Vector2i(4, 4), 0, 1, WOOD_LIGHT)  # boat hull on trestles
	_box(Vector3i(2 * R, 2, 4 * R), Vector3i(4 * R + 1, 2, 4 * R), CLOTH_BLUE)


# ---------------------------------------------------------------- customers inside

var _shop_key := ""        # key of this shop in today.visits ("player", a competitor id)
var _people: Array = []    # {node, path, state, t, seat}
var _taken: Dictionary = {}
var _pf: Pathfinder = null
var _low := false


## Customers shown per game hour: a scaled copy of what the choice model sent to this shop.
func _hour_rate() -> float:
	if Game.state == null:
		return 0.0
	if _shop_key == "":
		return 3.0 if Game.phase == "running" else 0.0
	var hour := 6 + Game.minute / 60
	var n := 0
	var vh: Dictionary = Game.state.today.get("visits", {}).get(str(hour), {})
	for d: Variant in vh.values():
		for g: Variant in (d as Dictionary).values():
			n += int((g as Dictionary).get(_shop_key, 0))
	return clampf(n / 2.0, 0.0, 14.0)


func _on_minute(_m: int) -> void:
	if Game.phase != "running" or _people.size() >= seats.size() + 4:
		return
	if _rng.randf() < _hour_rate() / 60.0:
		_spawn_customer(false)


func _free_seat() -> Vector2i:
	var free: Array[Vector2i] = []
	for c in seats:
		if not _taken.has(c):
			free.append(c)
	return free[_rng.randi() % free.size()] if not free.is_empty() else Vector2i(-1, -1)


func _spawn_customer(seated: bool) -> void:
	var segs := ["student", "office", "family", "tourist", "worker"]
	var node := CharacterBuilder.make(CharacterBuilder.look_for(segs[_rng.randi() % segs.size()], _rng.randi()), _low)
	add_child(node)
	var p := {"node": node, "path": [], "state": "in", "t": 0.0, "seat": Vector2i(-1, -1)}
	if seated:
		var seat := _free_seat()
		if seat.x < 0:
			node.queue_free()
			return
		_sit(p, seat)
		p["t"] = _rng.randf_range(2.0, 12.0)
	else:
		node.position = cell_to_world(door)
		var q := host if host.x >= 0 else spawn
		var side := q + Vector2i(1 if _rng.randf() < 0.5 else -1, 0)
		p["path"] = _route(door, side if map.is_walkable(side) else q)
	_people.append(p)


func _route(a: Vector2i, b: Vector2i) -> Array:
	var out: Array = []
	var cells := _pf.find_path(a, b)
	for i in range(1, cells.size()):
		out.append(cell_to_world(cells[i]))
	return out


func _sit(p: Dictionary, seat: Vector2i) -> void:
	_taken[seat] = true
	p["seat"] = seat
	p["state"] = "sit"
	var node: Node3D = p["node"]
	node.position = cell_to_world(seat) + Vector3(0, 0.45, 0)
	node.rotation.y = float(seat_face.get(seat, 0.0))


func _process(delta: float) -> void:
	if _people.is_empty() or Game.paused:
		return
	var dt := delta * float(Game.speed)
	for p: Dictionary in _people.duplicate():
		var node: Node3D = p["node"]
		var path: Array = p["path"]
		var moving := false
		if not path.is_empty():
			var to: Vector3 = (path[0] as Vector3) - node.position
			to.y = 0.0
			var d := to.length()
			if d < 0.08:
				path.remove_at(0)
			else:
				var step := minf(2.2 * dt, d)
				node.position += to / d * step
				node.rotation.y = lerp_angle(node.rotation.y, atan2(to.x, to.z), minf(1.0, dt * 10.0))
				moving = true
		CharacterBuilder.bob(node, Time.get_ticks_msec() / 1000.0, moving)
		if moving:
			continue
		match str(p["state"]):
			"in":
				p["state"] = "order"
				p["t"] = 1.5
				node.rotation.y = PI  # faces the counter
			"order":
				p["t"] = float(p["t"]) - dt
				if float(p["t"]) <= 0.0:
					var seat := _free_seat() if _rng.randf() < 0.75 else Vector2i(-1, -1)
					if seat.x >= 0:
						_taken[seat] = true
						p["seat"] = seat
						p["state"] = "to_seat"
						p["path"] = _route(map.world_to_cell(node.position), seat)
					else:
						p["state"] = "out"
						p["path"] = _route(map.world_to_cell(node.position), door)
			"to_seat":
				_sit(p, p["seat"])
				p["t"] = _rng.randf_range(6.0, 14.0)
			"sit":
				p["t"] = float(p["t"]) - dt
				if float(p["t"]) <= 0.0:
					_taken.erase(p["seat"])
					node.position.y = 0.0
					p["state"] = "out"
					p["path"] = _route(p["seat"], door)
			"out":
				node.queue_free()
				_people.erase(p)


## Ceiling and the inside of the front wall for the first-person view. Both are one-sided quads
## that face into the room, so the third-person camera (above, in front) sees straight through
## them into the cut-away room.
func _fp_shell(pal: Dictionary) -> void:
	var wall_c: Color = (pal[_wall_type()] as Dictionary)["color"]
	var hm := WALL_H / float(R)
	var ceil := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(_w, _h)
	ceil.mesh = q
	ceil.rotation.x = PI * 0.5   # faces down
	ceil.position = Vector3(_w * 0.5, hm, _h * 0.5)
	ceil.material_override = Prims.flat(Color("#f3e7d3"), _low)
	ceil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ceil)
	var zf := float(_h - 1) - 0.002
	var door_top := 2.0
	var mat := Prims.flat(wall_c, _low)
	# left of the door, right of the door, above the door
	var parts := [
		[0.0, float(door.x), 0.0, hm],
		[float(door.x + 1), float(_w), 0.0, hm],
		[float(door.x), float(door.x + 1), door_top, hm],
	]
	for r: Array in parts:
		var w := float(r[1]) - float(r[0])
		var h := float(r[3]) - float(r[2])
		if w <= 0.0 or h <= 0.0:
			continue
		var m := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(w, h)
		m.mesh = qm
		m.rotation.y = PI   # faces -z, into the room
		m.position = Vector3(float(r[0]) + w * 0.5, float(r[2]) + h * 0.5, zf)
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	# daylight seen through the doorway (outside the room is only a dark plane)
	var out := MeshInstance3D.new()
	var oq := QuadMesh.new()
	oq.size = Vector2(3.0, 3.0)
	out.mesh = oq
	out.rotation.y = PI
	out.position = Vector3(float(door.x) + 0.5, 1.2, float(_h) + 0.6)
	var om := StandardMaterial3D.new()
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.albedo_color = Color("#f4e9d2")
	out.material_override = om
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(out)
