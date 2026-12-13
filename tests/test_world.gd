extends GutTest
## Mốc 2: town map, pathfinding, crowd planning (copy of the choice model), clock, icons, camera.

var db: Dictionary
var map: TownMap
var pf: Pathfinder


func before_all() -> void:
	db = DataDB.load_all()
	map = TownMap.load_default()
	pf = Pathfinder.new(map)


func test_map_has_five_districts_and_special_buildings() -> void:
	assert_eq(map.size, 32)
	assert_eq(map.tiles.size(), 32)
	for row: String in map.tiles:
		assert_eq(row.length(), 32)
	var ids: Array = []
	for d: Dictionary in map.districts:
		ids.append(str(d["id"]))
	for d: Dictionary in db["districts"]["districts"]:
		assert_has(ids, str(d["id"]))
	assert_eq(ids.size(), 5)
	# GDD 4.1: player shop, 3 rivals, 9 vendors, town hall, bank, Hải Long, consultancy
	assert_false(map.find_building("player", "player").is_empty())
	for c: Dictionary in db["competitors"]["competitors"]:
		assert_false(map.find_building("competitor", str(c["id"])).is_empty(), str(c["id"]))
	for s: Dictionary in db["shops"]["shops"]:
		assert_false(map.find_building("shop", str(s["id"])).is_empty(), str(s["id"]))
	assert_false(map.find_building("service", "town_hall").is_empty())
	assert_false(map.find_building("npc", "anh_quang").is_empty())
	assert_false(map.find_building("npc", "ong_duc").is_empty())
	assert_false(map.find_building("service", "report").is_empty())
	assert_eq(map.lots.size(), 3)
	# 2 observation points per district
	var per := {}
	for o: Dictionary in map.observation_points:
		per[str(o["district"])] = int(per.get(str(o["district"]), 0)) + 1
		assert_true(map.is_walkable(Vector2i(int(o["x"]), int(o["y"]))))
	for d: String in ids:
		assert_eq(int(per.get(d, 0)), 2, d)


func test_buildings_and_water_are_solid_doors_walkable() -> void:
	for b: Dictionary in map.buildings:
		var inside := Vector2i(int(b["x"]), int(b["y"]))
		assert_false(map.is_walkable(inside), str(b["id"]))
		assert_true(map.is_walkable(map.door_cell(b)), "door " + str(b["id"]))
		assert_false(map.can_stand(map.cell_to_world(inside)))
	assert_false(map.is_walkable(Vector2i(0, 31)))  # sea
	assert_false(map.can_stand(map.cell_to_world(Vector2i(10, 30))))
	assert_false(map.is_walkable(Vector2i(-1, 5)))


func test_every_named_npc_has_a_walkable_spot() -> void:
	for n: Dictionary in db["npcs"]["npcs"]:
		var id := str(n["id"])
		if not map.npc_spots.has(id):
			continue
		var sp: Array = map.npc_spots[id]
		assert_true(map.is_walkable(Vector2i(int(sp[0]), int(sp[1]))), id)


func test_paths_reach_every_door_without_crossing_solids() -> void:
	for b: Dictionary in map.buildings:
		var path := pf.find_path(map.player_spawn, map.door_cell(b))
		assert_gt(path.size(), 0, str(b["id"]))
		assert_eq(path[path.size() - 1], map.door_cell(b))
		for c in path:
			assert_true(map.is_walkable(c))
		for i in range(1, path.size()):
			var d := path[i] - path[i - 1]
			assert_true(absi(d.x) <= 1 and absi(d.y) <= 1)


func test_path_to_building_ends_at_its_door() -> void:
	var b := map.find_building("competitor", "song")
	var path := pf.find_path(map.player_spawn, Vector2i(int(b["x"]), int(b["y"])))
	assert_eq(path[path.size() - 1], map.door_cell(b))


func test_crowd_orders_keep_choice_shares() -> void:
	var vh := {"old_market": {"worker": {"player": 30, "song": 10}, "family": {"player": 7}},
		"school": {"student": {"may": 40, "player": 3}}}
	var orders := CrowdPlanner.shop_orders(vh, 18)
	assert_eq(orders.size(), 18)
	var got := {}
	for o: Dictionary in orders:
		got[str(o["shop"])] = int(got.get(str(o["shop"]), 0)) + 1
	var totals := CrowdPlanner.shop_totals(vh)
	var total := 90.0
	for shop: String in totals.keys():
		var exact := float(totals[shop]) * 18.0 / total
		assert_almost_eq(float(got.get(shop, 0)), exact, 1.01, shop)
	# fewer people than the budget: everybody is shown
	assert_eq(CrowdPlanner.shop_orders({"school": {"student": {"may": 3}}}, 16).size(), 3)
	assert_eq(CrowdPlanner.shop_orders({}, 16).size(), 0)


func test_recorded_visits_match_sim_customers() -> void:
	var r := DayRunner.new(db)
	r.new_state(7)
	r.strategy = SimStrategy.new("default")
	for day in 3:
		r.start_day()
		r.run_open_hours()
		var per_shop := {}
		for h: String in (r.state.today["visits"] as Dictionary).keys():
			var t := CrowdPlanner.shop_totals(r.state.today["visits"][h])
			for shop: String in t.keys():
				per_shop[shop] = int(per_shop.get(shop, 0)) + int(t[shop])
		for cid: String in r.state.competitors.keys():
			assert_eq(int(per_shop.get(cid, 0)), int(r.state.competitors[cid]["customers_today"]), cid)
		assert_gt(int(per_shop.get("player", 0)), 0)
		r.end_day()


func test_wanderers_follow_population() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var pops := {"school": {"student": 90.0}, "harbor": {"tourist": 10.0}}
	var orders := CrowdPlanner.wander_orders(rng, pops, 1000)
	var school := 0
	for o: Dictionary in orders:
		if str(o["district"]) == "school":
			school += 1
	assert_almost_eq(float(school) / 1000.0, 0.9, 0.04)


func test_hour_populations_follow_segment_peaks() -> void:
	var r := DayRunner.new(db)
	r.new_state(5)
	r.start_day()
	var at_11 := NpcLayer.hour_populations(r, db, 11)  # student peak 10–12
	var at_14 := NpcLayer.hour_populations(r, db, 14)
	assert_gt(float(at_11["school"]["student"]), float(at_14["school"]["student"]))
	assert_gt(float(at_11["school"]["student"]), float(at_11["harbor"]["student"]))


func test_game_clock_phases() -> void:
	Game.new_game(11)
	assert_eq(Game.phase, "prep")
	assert_eq(Game.clock_text(), "06:00")
	Game._advance_to(30)
	assert_eq(Game.minute, 0, "clock stays stopped while preparing")
	Game.start_day()
	assert_eq(Game.phase, "running")
	Game._advance_to(int(DayRunner.OPEN_MIN))
	assert_eq(Game.clock_text(), "08:00")
	assert_false((Game.state.today["visits"] as Dictionary).is_empty())
	Game.skip_to_evening()
	assert_eq(Game.clock_text(), "21:00")
	var day := Game.state.day
	Game._advance_to(int(DayRunner.DAY_MINUTES))
	assert_eq(Game.state.day, day + 1)
	assert_eq(Game.phase, "prep")
	assert_eq(Game.minute, 0)


func test_emotion_icons_are_drawn_per_state() -> void:
	var centers := {}
	for st: String in EmotionIcons.STATES:
		var img := EmotionIcons.draw(st)
		assert_eq(img.get_width(), 64)
		assert_eq(img.get_pixel(0, 0).a, 0.0, "transparent corner")
		centers[st] = img.get_pixel(32, 12)
	assert_ne(centers["joy"], centers["sadness"])
	assert_ne(centers["anger"], centers["neutral"])
	assert_not_null(EmotionIcons.texture("unknown"))


func test_camera_pulls_in_when_a_house_blocks() -> void:
	var rig := CameraRig.new()
	rig.map = map
	var b := map.find_building("service", "town_hall")
	var door := map.cell_to_world(map.door_cell(b)) + Vector3(0, 1.4, 0)
	var center := map.cell_to_world(Vector2i(int(b["x"]) + 1, int(b["y"]) + 1))
	var dir := (center + Vector3(0, 2.0, 0) - door).normalized()
	assert_lt(rig.clear_distance(door, dir, 18.0), 18.0)
	assert_eq(rig.clear_distance(door, Vector3.UP, 18.0), 18.0)
	rig.camera.free()
	rig.free()
