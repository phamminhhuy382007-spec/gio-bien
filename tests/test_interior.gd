extends GutTest
## Building interiors: every building gets a room you can walk through, with the owner reachable.


func test_every_building_has_a_walkable_room() -> void:
	var town := TownMap.load_default()
	for b: Dictionary in town.buildings:
		var room := Interior.new()
		room.plan(b)
		var m := room.map
		assert_true(m.is_walkable(room.spawn), "%s spawn" % b["id"])
		assert_true(m.is_walkable(room.door), "%s door" % b["id"])
		var pf := Pathfinder.new(m)
		assert_gt(pf.find_path(room.door, room.spawn).size(), 1, "%s door to spawn" % b["id"])
		var ref := str(b.get("ref", {}).get("type", "none"))
		if ref != "none":
			assert_true(room.host.x >= 0, "%s has an owner spot" % b["id"])
			var path := pf.find_path(room.spawn, room.host)
			assert_eq(path[-1], room.host, "%s owner reachable" % b["id"])
			assert_eq(room.find(m.cell_to_world(room.host)).get("kind", ""), ref, "%s owner opens its place" % b["id"])
		assert_eq(room.find(m.cell_to_world(room.door)).get("kind", ""), "exit")
		room.free()


func test_room_stays_small() -> void:
	var town := TownMap.load_default()
	var room := Interior.new()
	room.plan(town.find_building("player", "player"))
	room.build(true)
	assert_lt(room.faces, 6000, "the café room is light enough for Low")
	room.free()
