class_name TownMap
extends RefCounted
## Grid map of the town (data/map.json, GDD 4.1). Pure data, no Node access, so it can be tested.
## Tile (x, y) covers world x in [x*tile_m, (x+1)*tile_m), world z in [y*tile_m, (y+1)*tile_m).

const PATH := "res://data/map.json"

var size: int = 32
var tile_m: float = 4.0
var tiles: PackedStringArray = []
var walkable_chars: String = ""
var districts: Array = []
var buildings: Array = []
var lots: Array = []
var observation_points: Array = []
var props: Dictionary = {}
var npc_spots: Dictionary = {}
var player_spawn := Vector2i(17, 20)
var _building_at: Dictionary = {}  # Vector2i -> building Dictionary


static func load_default() -> TownMap:
	return from_dict(DataDB.load_json(PATH))


static func from_dict(d: Dictionary) -> TownMap:
	var m := TownMap.new()
	m.size = int(d.get("size", 32))
	m.tile_m = float(d.get("tile_m", 4.0))
	for row: String in d.get("tiles", []):
		m.tiles.append(row)
	for ch: String in d.get("walkable", []):
		m.walkable_chars += ch
	m.districts = d.get("districts", [])
	m.buildings = d.get("buildings", [])
	m.lots = d.get("lots", [])
	m.observation_points = d.get("observation_points", [])
	m.props = d.get("props", {})
	m.npc_spots = d.get("npc_spots", {})
	var sp: Array = d.get("player_spawn", [17, 20])
	m.player_spawn = Vector2i(int(sp[0]), int(sp[1]))
	for b: Dictionary in m.buildings:
		for x in range(int(b["x"]), int(b["x"]) + int(b["w"])):
			for y in range(int(b["y"]), int(b["y"]) + int(b["h"])):
				m._building_at[Vector2i(x, y)] = b
	return m


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size and c.y < size


func tile(c: Vector2i) -> String:
	if not in_bounds(c):
		return "W"
	return tiles[c.y][c.x]


func is_walkable(c: Vector2i) -> bool:
	return in_bounds(c) and walkable_chars.contains(tile(c))


func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / tile_m), floori(p.z / tile_m))


func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3((c.x + 0.5) * tile_m, 0.0, (c.y + 0.5) * tile_m)


## Can a body of `radius` metres stand at world position p?
func can_stand(p: Vector3, radius: float = 0.35) -> bool:
	for off: Vector3 in [Vector3.ZERO, Vector3(radius, 0, 0), Vector3(-radius, 0, 0), Vector3(0, 0, radius), Vector3(0, 0, -radius)]:
		if not is_walkable(world_to_cell(p + off)):
			return false
	return true


func district_at(c: Vector2i) -> String:
	for d: Dictionary in districts:
		var r: Array = d["rect"]
		if c.x >= int(r[0]) and c.y >= int(r[1]) and c.x <= int(r[2]) and c.y <= int(r[3]):
			return str(d["id"])
	return ""


func building_at(c: Vector2i) -> Dictionary:
	return _building_at.get(c, {})


## Roof top height of the building on this cell (0 if none).
func height_at(c: Vector2i) -> float:
	var b := building_at(c)
	if b.is_empty():
		return 0.0
	return building_height(b) + 1.6


static func building_height(b: Dictionary) -> float:
	return 3.0 * int(b.get("floors", 1))


func door_cell(b: Dictionary) -> Vector2i:
	var d: Array = b["door"]
	return Vector2i(int(d[0]), int(d[1]))


func find_building(ref_type: String, ref_id: String) -> Dictionary:
	for b: Dictionary in buildings:
		var r: Dictionary = b.get("ref", {})
		if str(r.get("type", "")) == ref_type and str(r.get("id", "")) == ref_id:
			return b
	return {}


func walkable_cells_in(district: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in size:
		for x in size:
			var c := Vector2i(x, y)
			if is_walkable(c) and district_at(c) == district:
				out.append(c)
	return out


## Nearest walkable cell to c (c itself when walkable); for a building, its door.
func nearest_walkable(c: Vector2i) -> Vector2i:
	if is_walkable(c):
		return c
	var b := building_at(c)
	if not b.is_empty():
		return door_cell(b)
	for r in range(1, size):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if is_walkable(n):
					return n
	return player_spawn
